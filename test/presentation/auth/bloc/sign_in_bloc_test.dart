import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/analytics_event.dart';
import 'package:flutter_starter/domain/entity/provider_sign_in.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_starter/presentation/auth/bloc/auth_field_error.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_in_bloc.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_in_event.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_in_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helper/auth_fixture.dart';
import '../../../helper/fake_analytics_repository.dart';
import '../../../helper/mock.dart';

void main() {
  const email = 'user@example.com';
  const password = 'secret1';
  const submitted = SignInSubmitted(email: email, password: password);
  const failure = Failure.auth(AuthFailureReason.invalidCredentials);
  const policyFailure = Failure.auth(
    AuthFailureReason.passwordDoesNotMeetRequirements,
  );

  late MockAuthRepository repository;

  setUp(() => repository = MockAuthRepository());

  blocTest<SignInBloc, SignInState>(
    'AUTH-1.1, AUTH-2.3: an empty form shows errors and sends nothing',
    build: () => signInBloc(repository),
    act: (bloc) => bloc.add(const SignInSubmitted(email: '', password: '')),
    expect: () => [
      const SignInState(
        emailError: AuthFieldError.emailEmpty,
        passwordError: AuthFieldError.passwordEmpty,
      ),
    ],
    verify: (_) => verifyNever(
      () => repository.signIn(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ),
  );

  blocTest<SignInBloc, SignInState>(
    'AUTH-1.1: a malformed email is rejected',
    build: () => signInBloc(repository),
    act: (bloc) => bloc.add(
      const SignInSubmitted(email: 'user@example', password: password),
    ),
    expect: () => [const SignInState(emailError: AuthFieldError.emailInvalid)],
    verify: (_) => verifyNever(
      () => repository.signIn(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ),
  );

  blocTest<SignInBloc, SignInState>(
    'AUTH-2.4: a short password is sent on sign-in',
    setUp: () {
      when(() => repository.signIn(email: email, password: '12345'))
          .thenAnswer((_) async => const Ok(testUser));
    },
    build: () => signInBloc(repository),
    act: (bloc) =>
        bloc.add(const SignInSubmitted(email: email, password: '12345')),
    expect: () => [
      const SignInState(isSubmitting: true),
      const SignInState(signedInWith: SignInMethod.password),
    ],
    verify: (_) =>
        verify(() => repository.signIn(email: email, password: '12345'))
            .called(1),
  );

  blocTest<SignInBloc, SignInState>(
    'AUTH-5.3: a password policy failure is shown',
    setUp: () {
      when(() => repository.signIn(email: email, password: password))
          .thenAnswer((_) async => const Err(policyFailure));
    },
    build: () => signInBloc(repository),
    act: (bloc) => bloc.add(submitted),
    expect: () => [
      const SignInState(isSubmitting: true),
      const SignInState(failure: policyFailure),
    ],
  );

  blocTest<SignInBloc, SignInState>(
    'AUTH-4.3: success goes through submitting',
    setUp: () {
      when(() => repository.signIn(email: email, password: password))
          .thenAnswer((_) async => const Ok(testUser));
    },
    build: () => signInBloc(repository),
    act: (bloc) => bloc.add(submitted),
    expect: () => [
      const SignInState(isSubmitting: true),
      const SignInState(signedInWith: SignInMethod.password),
    ],
  );

  final response = Completer<Result<User>>();
  blocTest<SignInBloc, SignInState>(
    'AUTH-4.5: a repeated submit while one runs starts no second request',
    setUp: () {
      when(() => repository.signIn(email: email, password: password))
          .thenAnswer((_) => response.future);
    },
    build: () => signInBloc(repository),
    act: (bloc) async {
      bloc.add(submitted);
      await pumpEventQueue();
      bloc.add(submitted);
      await pumpEventQueue();
      response.complete(const Ok(testUser));
    },
    expect: () => [
      const SignInState(isSubmitting: true),
      const SignInState(signedInWith: SignInMethod.password),
    ],
    verify: (_) =>
        verify(() => repository.signIn(email: email, password: password))
            .called(1),
  );

  blocTest<SignInBloc, SignInState>(
    'AUTH-5.1: a failure is shown, and a new submit clears it',
    setUp: () {
      when(() => repository.signIn(email: email, password: password))
          .thenAnswer((_) async => const Err(failure));
    },
    build: () => signInBloc(repository),
    act: (bloc) async {
      bloc.add(submitted);
      await pumpEventQueue();
      bloc.add(submitted);
    },
    expect: () => [
      const SignInState(isSubmitting: true),
      const SignInState(failure: failure),
      const SignInState(isSubmitting: true),
      const SignInState(failure: failure),
    ],
  );

  group('Google and Apple', () {
    const signIn = ProviderSignIn(user: testUser, isNewUser: false);

    blocTest<SignInBloc, SignInState>(
      'AUTH-10.1: success after a provider sign-in',
      setUp: () {
        when(repository.signInWithGoogle)
            .thenAnswer((_) async => const Ok(signIn));
        when(repository.signInWithApple)
            .thenAnswer((_) async => const Ok(signIn));
      },
      build: () => signInBloc(repository),
      act: (bloc) async {
        bloc.add(const SignInWithGoogleRequested());
        await pumpEventQueue();
        bloc.add(const SignInWithAppleRequested());
      },
      expect: () => [
        const SignInState(isSubmitting: true),
        const SignInState(signedInWith: SignInMethod.google),
        const SignInState(isSubmitting: true),
        const SignInState(signedInWith: SignInMethod.apple),
      ],
    );

    blocTest<SignInBloc, SignInState>(
      'AUTH-11.1: a cancel shows no failure',
      setUp: () {
        when(() => repository.signIn(email: email, password: password))
            .thenAnswer((_) async => const Err(failure));
        when(repository.signInWithGoogle).thenAnswer(
          (_) async => const Err(Failure.auth(AuthFailureReason.cancelled)),
        );
      },
      build: () => signInBloc(repository),
      act: (bloc) async {
        bloc.add(submitted);
        await pumpEventQueue();
        bloc.add(const SignInWithGoogleRequested());
      },
      expect: () => [
        const SignInState(isSubmitting: true),
        const SignInState(failure: failure),
        const SignInState(isSubmitting: true),
        // The page as it was before the tap.
        const SignInState(failure: failure),
      ],
    );

    blocTest<SignInBloc, SignInState>(
      'AUTH-5.1: a provider failure is shown',
      setUp: () {
        when(repository.signInWithApple).thenAnswer(
          (_) async => const Err(Failure.auth(AuthFailureReason.userDisabled)),
        );
      },
      build: () => signInBloc(repository),
      act: (bloc) => bloc.add(const SignInWithAppleRequested()),
      expect: () => [
        const SignInState(isSubmitting: true),
        const SignInState(
          failure: Failure.auth(AuthFailureReason.userDisabled),
        ),
      ],
    );

    group('pending link', () {
      const collision = Err<ProviderSignIn>(
        Failure.auth(AuthFailureReason.accountExistsWithDifferentCredential),
      );

      setUp(() {
        when(repository.signInWithGoogle).thenAnswer((_) async => collision);
        when(repository.signInWithApple).thenAnswer((_) async => collision);
        when(() => repository.signIn(email: email, password: password))
            .thenAnswer((_) async => const Ok(testUser));
      });

      blocTest<SignInBloc, SignInState>(
        'AUTH-5.2, AUTH-17.1: an email with another method asks for that method '
        'and keeps the sign-in pending',
        build: () => signInBloc(repository),
        act: (bloc) => bloc.add(const SignInWithAppleRequested()),
        expect: () => [
          const SignInState(isSubmitting: true),
          const SignInState(pendingLink: SignInMethod.apple),
        ],
      );

      blocTest<SignInBloc, SignInState>(
        'AUTH-17.2: the next sign-in links the pending one and says so',
        setUp: () {
          when(repository.linkPendingSignIn)
              .thenAnswer((_) async => const Ok(SignInMethod.google));
        },
        build: () => signInBloc(repository),
        act: (bloc) async {
          bloc.add(const SignInWithGoogleRequested());
          await pumpEventQueue();
          bloc.add(submitted);
        },
        expect: () => [
          const SignInState(isSubmitting: true),
          const SignInState(pendingLink: SignInMethod.google),
          const SignInState(
            isSubmitting: true,
            pendingLink: SignInMethod.google,
          ),
          const SignInState(
            signedInWith: SignInMethod.password,
            pendingLink: SignInMethod.google,
            linkOutcome: SignInLinkOutcome.linked,
          ),
        ],
        verify: (_) => verifyInOrder([
          () => repository.signIn(email: email, password: password),
          repository.linkPendingSignIn,
        ]),
      );

      blocTest<SignInBloc, SignInState>(
        'AUTH-17.3: the same provider again fails again with the same '
        'explanation',
        build: () => signInBloc(repository),
        act: (bloc) async {
          bloc.add(const SignInWithGoogleRequested());
          await pumpEventQueue();
          bloc.add(const SignInWithGoogleRequested());
        },
        expect: () => [
          const SignInState(isSubmitting: true),
          const SignInState(pendingLink: SignInMethod.google),
          const SignInState(
            isSubmitting: true,
            pendingLink: SignInMethod.google,
          ),
          const SignInState(pendingLink: SignInMethod.google),
        ],
        verify: (_) => verifyNever(repository.linkPendingSignIn),
      );

      blocTest<SignInBloc, SignInState>(
        'a failed sign-in keeps the sign-in pending',
        setUp: () {
          when(() => repository.signIn(email: email, password: password))
              .thenAnswer((_) async => const Err(failure));
        },
        build: () => signInBloc(repository),
        act: (bloc) async {
          bloc.add(const SignInWithGoogleRequested());
          await pumpEventQueue();
          bloc.add(submitted);
        },
        skip: 2,
        expect: () => [
          const SignInState(
            isSubmitting: true,
            pendingLink: SignInMethod.google,
          ),
          const SignInState(failure: failure, pendingLink: SignInMethod.google),
        ],
      );

      blocTest<SignInBloc, SignInState>(
        'AUTH-18.3: a failed link still signs in, as not linked',
        setUp: () {
          when(repository.linkPendingSignIn)
              .thenAnswer((_) async => const Err(Failure.network()));
        },
        build: () => signInBloc(repository),
        act: (bloc) async {
          bloc.add(const SignInWithGoogleRequested());
          await pumpEventQueue();
          bloc.add(submitted);
        },
        skip: 3,
        expect: () => [
          const SignInState(
            signedInWith: SignInMethod.password,
            pendingLink: SignInMethod.google,
            linkOutcome: SignInLinkOutcome.notLinked,
          ),
        ],
      );

      blocTest<SignInBloc, SignInState>(
        'AUTH-18.2: another email links nothing and says it was not linked',
        setUp: () {
          when(repository.linkPendingSignIn)
              .thenAnswer((_) async => const Ok(null));
        },
        build: () => signInBloc(repository),
        act: (bloc) async {
          bloc.add(const SignInWithGoogleRequested());
          await pumpEventQueue();
          bloc.add(submitted);
        },
        skip: 3,
        expect: () => [
          const SignInState(
            signedInWith: SignInMethod.password,
            pendingLink: SignInMethod.google,
            linkOutcome: SignInLinkOutcome.notLinked,
          ),
        ],
      );

      blocTest<SignInBloc, SignInState>(
        'AUTH-18.1: closing the page drops the pending sign-in',
        build: () => signInBloc(repository),
        act: (bloc) => bloc.add(const SignInWithGoogleRequested()),
        verify: (_) => verify(repository.dropPendingSignIn).called(1),
      );

      blocTest<SignInBloc, SignInState>(
        'a sign-in without a pending one links nothing',
        setUp: () {
          when(() => repository.signIn(email: email, password: password))
              .thenAnswer((_) async => const Ok(testUser));
        },
        build: () => signInBloc(repository),
        act: (bloc) => bloc.add(submitted),
        expect: () => [
          const SignInState(isSubmitting: true),
          const SignInState(signedInWith: SignInMethod.password),
        ],
        verify: (_) => verifyNever(repository.linkPendingSignIn),
      );
    });

    final providerResponse = Completer<Result<ProviderSignIn>>();
    blocTest<SignInBloc, SignInState>(
      'AUTH-4.5: a provider tap while a request runs starts nothing',
      setUp: () {
        when(repository.signInWithGoogle)
            .thenAnswer((_) => providerResponse.future);
      },
      build: () => signInBloc(repository),
      act: (bloc) async {
        bloc.add(const SignInWithGoogleRequested());
        await pumpEventQueue();
        bloc
          ..add(const SignInWithGoogleRequested())
          ..add(const SignInWithAppleRequested())
          ..add(submitted);
        await pumpEventQueue();
        providerResponse.complete(const Ok(signIn));
      },
      expect: () => [
        const SignInState(isSubmitting: true),
        const SignInState(signedInWith: SignInMethod.google),
      ],
      verify: (_) {
        verify(repository.signInWithGoogle).called(1);
        verifyNever(repository.signInWithApple);
        verifyNever(
          () => repository.signIn(
            email: any(named: 'email'),
            password: any(named: 'password'),
          ),
        );
      },
    );
  });

  test('OBS-7.1: the submit event does not show the password', () {
    expect(submitted.toString(), isNot(contains(password)));
    expect(submitted.toString(), contains(email));
  });

  group('analytics', () {
    late FakeAnalyticsRepository analytics;

    setUp(() => analytics = FakeAnalyticsRepository());

    test('AUTH-8.1: a success logs the event with the method', () async {
      when(() => repository.signIn(email: email, password: password))
          .thenAnswer((_) async => const Ok(testUser));
      final bloc = signInBloc(repository, analytics: analytics);
      addTearDown(bloc.close);

      bloc.add(submitted);
      await pumpEventQueue();

      expect(analytics.events, [
        const AnalyticsEvent.signedIn(method: SignInMethod.password),
      ]);
    });

    test('AUTH-8.6: a failure logs nothing', () async {
      when(() => repository.signIn(email: email, password: password))
          .thenAnswer((_) async => const Err(failure));
      final bloc = signInBloc(repository, analytics: analytics);
      addTearDown(bloc.close);

      bloc.add(submitted);
      await pumpEventQueue();

      expect(analytics.events, isEmpty);
    });
  });
}
