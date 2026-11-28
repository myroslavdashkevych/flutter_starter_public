import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/analytics_event.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_starter/domain/use_case/auth/sign_up_use_case.dart';
import 'package:flutter_starter/presentation/auth/bloc/auth_field_error.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_up_bloc.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_up_event.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_up_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helper/auth_fixture.dart';
import '../../../helper/fake_analytics_repository.dart';
import '../../../helper/mock.dart';

void main() {
  const email = 'user@example.com';
  const password = 'secret1';
  const submitted = SignUpSubmitted(
    email: email,
    password: password,
    confirmation: password,
    languageCode: 'uk',
  );
  const failure = Failure.auth(AuthFailureReason.emailAlreadyInUse);

  late MockAuthRepository repository;

  setUp(() => repository = MockAuthRepository());

  blocTest<SignUpBloc, SignUpState>(
    'AUTH-3.1: a different confirmation is rejected',
    build: () =>
        SignUpBloc(SignUpUseCase(repository, FakeAnalyticsRepository())),
    act: (bloc) => bloc.add(
      const SignUpSubmitted(
        email: email,
        password: password,
        confirmation: 'secret2',
        languageCode: 'en',
      ),
    ),
    expect: () => [
      const SignUpState(confirmationError: AuthFieldError.passwordsDoNotMatch),
    ],
    verify: (_) => verifyNever(
      () => repository.signUp(
        email: any(named: 'email'),
        password: any(named: 'password'),
        languageCode: any(named: 'languageCode'),
      ),
    ),
  );

  blocTest<SignUpBloc, SignUpState>(
    'AUTH-1.1, AUTH-2.1: an empty email and a short password are rejected',
    build: () =>
        SignUpBloc(SignUpUseCase(repository, FakeAnalyticsRepository())),
    act: (bloc) => bloc.add(
      const SignUpSubmitted(
        email: '',
        password: '123',
        confirmation: '123',
        languageCode: 'en',
      ),
    ),
    expect: () => [
      const SignUpState(
        emailError: AuthFieldError.emailEmpty,
        passwordError: AuthFieldError.passwordTooShort,
      ),
    ],
    verify: (_) => verifyNever(
      () => repository.signUp(
        email: any(named: 'email'),
        password: any(named: 'password'),
        languageCode: any(named: 'languageCode'),
      ),
    ),
  );

  blocTest<SignUpBloc, SignUpState>(
    'AUTH-4.3: success goes through submitting',
    setUp: () {
      when(
        () => repository.signUp(
          email: email,
          password: password,
          languageCode: 'uk',
        ),
      ).thenAnswer((_) async => const Ok(testUser));
    },
    build: () =>
        SignUpBloc(SignUpUseCase(repository, FakeAnalyticsRepository())),
    act: (bloc) => bloc.add(submitted),
    expect: () => [
      const SignUpState(isSubmitting: true),
      const SignUpState(isSuccess: true),
    ],
  );

  final response = Completer<Result<User>>();
  blocTest<SignUpBloc, SignUpState>(
    'AUTH-4.5: a repeated submit while one runs starts no second request',
    setUp: () {
      when(
        () => repository.signUp(
          email: email,
          password: password,
          languageCode: 'uk',
        ),
      ).thenAnswer((_) => response.future);
    },
    build: () =>
        SignUpBloc(SignUpUseCase(repository, FakeAnalyticsRepository())),
    act: (bloc) async {
      bloc.add(submitted);
      await pumpEventQueue();
      bloc.add(submitted);
      await pumpEventQueue();
      response.complete(const Ok(testUser));
    },
    expect: () => [
      const SignUpState(isSubmitting: true),
      const SignUpState(isSuccess: true),
    ],
    verify: (_) => verify(
      () => repository.signUp(
        email: email,
        password: password,
        languageCode: 'uk',
      ),
    ).called(1),
  );

  blocTest<SignUpBloc, SignUpState>(
    'AUTH-6.3: an email that has an account shows email already in use',
    setUp: () {
      when(
        () => repository.signUp(
          email: email,
          password: password,
          languageCode: 'uk',
        ),
      ).thenAnswer((_) async => const Err(failure));
    },
    build: () =>
        SignUpBloc(SignUpUseCase(repository, FakeAnalyticsRepository())),
    act: (bloc) => bloc.add(submitted),
    expect: () => [
      const SignUpState(isSubmitting: true),
      const SignUpState(failure: failure),
    ],
  );

  const policyFailure = Failure.auth(
    AuthFailureReason.passwordDoesNotMeetRequirements,
  );
  blocTest<SignUpBloc, SignUpState>(
    'AUTH-5.3: a password policy failure is shown',
    setUp: () {
      when(
        () => repository.signUp(
          email: email,
          password: password,
          languageCode: 'uk',
        ),
      ).thenAnswer((_) async => const Err(policyFailure));
    },
    build: () =>
        SignUpBloc(SignUpUseCase(repository, FakeAnalyticsRepository())),
    act: (bloc) => bloc.add(submitted),
    expect: () => [
      const SignUpState(isSubmitting: true),
      const SignUpState(failure: policyFailure),
    ],
  );

  test('OBS-7.1: the submit event shows neither password', () {
    const event = SignUpSubmitted(
      email: email,
      password: password,
      confirmation: 'other-secret',
      languageCode: 'en',
    );

    expect(event.toString(), isNot(contains(password)));
    expect(event.toString(), isNot(contains('other-secret')));
  });

  group('analytics', () {
    late FakeAnalyticsRepository analytics;

    setUp(() => analytics = FakeAnalyticsRepository());

    test('AUTH-8.2: a success logs the event with the method', () async {
      when(
        () => repository.signUp(
          email: email,
          password: password,
          languageCode: 'uk',
        ),
      ).thenAnswer((_) async => const Ok(testUser));
      final bloc = SignUpBloc(SignUpUseCase(repository, analytics));
      addTearDown(bloc.close);

      bloc.add(submitted);
      await pumpEventQueue();

      expect(analytics.events, [
        const AnalyticsEvent.signedUp(method: SignInMethod.password),
      ]);
    });

    test('AUTH-8.6: a failure logs nothing', () async {
      when(
        () => repository.signUp(
          email: email,
          password: password,
          languageCode: 'uk',
        ),
      ).thenAnswer((_) async => const Err(failure));
      final bloc = SignUpBloc(SignUpUseCase(repository, analytics));
      addTearDown(bloc.close);

      bloc.add(submitted);
      await pumpEventQueue();

      expect(analytics.events, isEmpty);
    });
  });
}
