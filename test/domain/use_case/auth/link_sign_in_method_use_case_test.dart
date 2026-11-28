import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/analytics_event.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_starter/domain/use_case/auth/link_sign_in_method_use_case.dart';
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
  late LinkSignInMethodUseCase useCase;

  void signedInWith(Set<SignInMethod> methods) {
    final user = testUser.copyWith(signInMethods: methods);
    when(repository.authStateChanges)
        .thenAnswer((_) => Stream<User?>.value(user));
  }

  setUp(() {
    repository = MockAuthRepository();
    analytics = FakeAnalyticsRepository();
    useCase = LinkSignInMethodUseCase(repository, analytics);
    when(repository.linkGoogle).thenAnswer((_) async => const Ok(null));
    when(repository.linkApple).thenAnswer((_) async => const Ok(null));
  });

  test('PRF-16.1: checks the password first, then links Google', () async {
    signedInWith({SignInMethod.password});
    when(
      () =>
          repository.reauthenticate(SignInMethod.password, password: 'secret1'),
    ).thenAnswer((_) async => const Ok(null));

    final result = await useCase((
      offeredProviders: offered,
      method: SignInMethod.google,
      password: 'secret1',
    ));

    expect(result, isA<Ok<void>>());
    verifyInOrder([
      () =>
          repository.reauthenticate(SignInMethod.password, password: 'secret1'),
      repository.linkGoogle,
    ]);
  });

  test('PRF-16.7: an account with Apple re-authenticates with Apple, keeping '
      'its token', () async {
    signedInWith({SignInMethod.password, SignInMethod.apple});
    when(() => repository.reauthenticate(SignInMethod.apple))
        .thenAnswer((_) async => const Ok(null));

    await useCase((
      offeredProviders: offered,
      method: SignInMethod.google,
      password: null,
    ));

    verifyInOrder([
      () => repository.reauthenticate(SignInMethod.apple),
      repository.linkGoogle,
    ]);
  });

  test('PRF-16.2: where Apple is not offered, an account with a password and '
      'Apple is checked with the password', () async {
    signedInWith({SignInMethod.password, SignInMethod.apple});
    when(
      () =>
          repository.reauthenticate(SignInMethod.password, password: 'secret1'),
    ).thenAnswer((_) async => const Ok(null));

    await useCase((
      offeredProviders: {SignInMethod.google},
      method: SignInMethod.google,
      password: 'secret1',
    ));

    verifyInOrder([
      () =>
          repository.reauthenticate(SignInMethod.password, password: 'secret1'),
      repository.linkGoogle,
    ]);
  });

  test('PRF-16.4, AUTH-19.3: a cancelled provider sign-in of the link returns '
      'cancelled and sends nothing', () async {
    const cancelled = Failure.auth(AuthFailureReason.cancelled);
    signedInWith({SignInMethod.google});
    when(() => repository.reauthenticate(SignInMethod.google))
        .thenAnswer((_) async => const Ok(null));
    when(repository.linkApple).thenAnswer((_) async => const Err(cancelled));

    final result = await useCase((
      offeredProviders: offered,
      method: SignInMethod.apple,
      password: null,
    ));

    expect(
      result,
      isA<Err<void>>().having((e) => e.failure, 'failure', cancelled),
    );
    expect(analytics.events, isEmpty);
  });

  test('PRF-16.3: a Google account links Apple after a Google check', () async {
    signedInWith({SignInMethod.google});
    when(() => repository.reauthenticate(SignInMethod.google))
        .thenAnswer((_) async => const Ok(null));

    await useCase((
      offeredProviders: offered,
      method: SignInMethod.apple,
      password: null,
    ));

    verifyInOrder([
      () => repository.reauthenticate(SignInMethod.google),
      repository.linkApple,
    ]);
  });

  test('the password or a missing user is never linked here', () async {
    signedInWith({SignInMethod.google});
    expect(
      await useCase((
        offeredProviders: offered,
        method: SignInMethod.password,
        password: null,
      )),
      isA<Err<void>>(),
    );

    when(repository.authStateChanges)
        .thenAnswer((_) => Stream<User?>.value(null));
    expect(
      await useCase((
        offeredProviders: offered,
        method: SignInMethod.google,
        password: null,
      )),
      isA<Err<void>>(),
    );

    verifyNever(repository.linkGoogle);
    verifyNever(() => repository.reauthenticate(SignInMethod.google));
  });

  test(
    'PRF-16.4, PRF-16.5: a failed or cancelled check links nothing',
    () async {
      signedInWith({SignInMethod.google});
      for (final reason in [
        AuthFailureReason.cancelled,
        AuthFailureReason.userMismatch,
      ]) {
        when(() => repository.reauthenticate(SignInMethod.google))
            .thenAnswer((_) async => Err(Failure.auth(reason)));

        final result = await useCase((
          offeredProviders: offered,
          method: SignInMethod.apple,
          password: null,
        ));

        expect(
          result,
          isA<Err<void>>().having(
            (e) => e.failure,
            'failure',
            Failure.auth(reason),
          ),
        );
      }
      verifyNever(repository.linkApple);
      expect(analytics.events, isEmpty);
    },
  );

  test('AUTH-19.1: a link sends account_linked with the method', () async {
    signedInWith({SignInMethod.google});
    when(() => repository.reauthenticate(SignInMethod.google))
        .thenAnswer((_) async => const Ok(null));

    await useCase((
      offeredProviders: offered,
      method: SignInMethod.apple,
      password: null,
    ));

    expect(analytics.events, [
      const AnalyticsEvent.accountLinked(method: SignInMethod.apple),
    ]);
  });

  test(
    'AUTH-19.3: a failed link returns its failure and sends nothing',
    () async {
      const failure = Failure.auth(AuthFailureReason.credentialAlreadyInUse);
      signedInWith({SignInMethod.google});
      when(() => repository.reauthenticate(SignInMethod.google))
          .thenAnswer((_) async => const Ok(null));
      when(repository.linkApple).thenAnswer((_) async => const Err(failure));

      final result = await useCase((
        offeredProviders: offered,
        method: SignInMethod.apple,
        password: null,
      ));

      expect(
        result,
        isA<Err<void>>().having((e) => e.failure, 'failure', failure),
      );
      expect(analytics.events, isEmpty);
    },
  );
}
