import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/analytics_event.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_starter/domain/use_case/auth/add_password_use_case.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helper/auth_fixture.dart';
import '../../../helper/fake_analytics_repository.dart';
import '../../../helper/mock.dart';

void main() {
  /// Both providers, as on iOS with Apple on (AUTH-9).
  const offered = {SignInMethod.apple, SignInMethod.google};

  late MockAuthRepository repository;
  late FakeAnalyticsRepository analytics;
  late AddPasswordUseCase useCase;

  void signedInWith(Set<SignInMethod> methods) {
    final user = testUser.copyWith(signInMethods: methods);
    when(repository.authStateChanges)
        .thenAnswer((_) => Stream<User?>.value(user));
  }

  setUp(() {
    repository = MockAuthRepository();
    analytics = FakeAnalyticsRepository();
    useCase = AddPasswordUseCase(repository, analytics);
    when(() => repository.addPassword(password: 'secret1'))
        .thenAnswer((_) async => const Ok(null));
  });

  test('PRF-17.1: a Google account re-authenticates with Google, then adds the '
      'password', () async {
    signedInWith({SignInMethod.google});
    when(() => repository.reauthenticate(SignInMethod.google))
        .thenAnswer((_) async => const Ok(null));

    final result = await useCase((
      offeredProviders: offered,
      password: 'secret1',
    ));

    expect(result, isA<Ok<void>>());
    verifyInOrder([
      () => repository.reauthenticate(SignInMethod.google),
      () => repository.addPassword(password: 'secret1'),
    ]);
  });

  test('PRF-17.1: an account with Apple re-authenticates with Apple', () async {
    signedInWith({SignInMethod.google, SignInMethod.apple});
    when(() => repository.reauthenticate(SignInMethod.apple))
        .thenAnswer((_) async => const Ok(null));

    await useCase((offeredProviders: offered, password: 'secret1'));

    verifyInOrder([
      () => repository.reauthenticate(SignInMethod.apple),
      () => repository.addPassword(password: 'secret1'),
    ]);
  });

  test('PRF-17.1: where Apple is not offered, an account with Google and Apple '
      'is checked with Google', () async {
    signedInWith({SignInMethod.google, SignInMethod.apple});
    when(() => repository.reauthenticate(SignInMethod.google))
        .thenAnswer((_) async => const Ok(null));

    await useCase((
      offeredProviders: {SignInMethod.google},
      password: 'secret1',
    ));

    verifyInOrder([
      () => repository.reauthenticate(SignInMethod.google),
      () => repository.addPassword(password: 'secret1'),
    ]);
  });

  test('PRF-17.2: a cancelled check adds nothing', () async {
    const failure = Failure.auth(AuthFailureReason.cancelled);
    signedInWith({SignInMethod.google});
    when(() => repository.reauthenticate(SignInMethod.google))
        .thenAnswer((_) async => const Err(failure));

    final result = await useCase((
      offeredProviders: offered,
      password: 'secret1',
    ));

    expect(
      result,
      isA<Err<void>>().having((e) => e.failure, 'failure', failure),
    );
    verifyNever(() => repository.addPassword(password: any(named: 'password')));
  });

  test('an account without an email gets no password', () async {
    when(repository.authStateChanges).thenAnswer(
      (_) => Stream<User?>.value(
        const User(id: 'user-1', signInMethods: {SignInMethod.apple}),
      ),
    );

    expect(
      await useCase((offeredProviders: offered, password: 'secret1')),
      isA<Err<void>>(),
    );
    verifyNever(() => repository.addPassword(password: any(named: 'password')));
  });

  test('an account that has a password gets no second one', () async {
    signedInWith({SignInMethod.password});

    expect(
      await useCase((offeredProviders: offered, password: 'secret1')),
      isA<Err<void>>(),
    );
    verifyNever(() => repository.addPassword(password: any(named: 'password')));
  });

  test(
    'AUTH-19.3: a failed add returns its failure and sends nothing',
    () async {
      const failure = Failure.auth(AuthFailureReason.weakPassword);
      signedInWith({SignInMethod.google});
      when(() => repository.reauthenticate(SignInMethod.google))
          .thenAnswer((_) async => const Ok(null));
      when(() => repository.addPassword(password: 'secret1'))
          .thenAnswer((_) async => const Err(failure));

      final result = await useCase((
        offeredProviders: offered,
        password: 'secret1',
      ));

      expect(
        result,
        isA<Err<void>>().having((e) => e.failure, 'failure', failure),
      );
      expect(analytics.events, isEmpty);
    },
  );

  test('AUTH-19.1: an added password sends account_linked password', () async {
    signedInWith({SignInMethod.google});
    when(() => repository.reauthenticate(SignInMethod.google))
        .thenAnswer((_) async => const Ok(null));

    await useCase((offeredProviders: offered, password: 'secret1'));

    expect(analytics.events, [
      const AnalyticsEvent.accountLinked(method: SignInMethod.password),
    ]);
  });
}
