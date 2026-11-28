import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/analytics_event.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_starter/domain/use_case/auth/unlink_sign_in_method_use_case.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helper/auth_fixture.dart';
import '../../../helper/fake_analytics_repository.dart';
import '../../../helper/mock.dart';

void main() {
  late MockAuthRepository repository;
  late FakeAnalyticsRepository analytics;
  late UnlinkSignInMethodUseCase useCase;

  void signedInWith(Set<SignInMethod> methods) {
    final user = testUser.copyWith(signInMethods: methods);
    when(repository.authStateChanges)
        .thenAnswer((_) => Stream<User?>.value(user));
  }

  setUp(() {
    repository = MockAuthRepository();
    analytics = FakeAnalyticsRepository();
    useCase = UnlinkSignInMethodUseCase(repository, analytics);
    signedInWith(SignInMethod.values.toSet());
    when(() => repository.unlink(any()))
        .thenAnswer((_) async => const Ok(null));
  });

  setUpAll(() => registerFallbackValue(SignInMethod.password));

  test('PRF-18.1: the password is checked with the password', () async {
    when(
      () =>
          repository.reauthenticate(SignInMethod.password, password: 'secret1'),
    ).thenAnswer((_) async => const Ok(null));

    final result = await useCase((
      method: SignInMethod.password,
      password: 'secret1',
    ));

    expect(result, isA<Ok<void>>());
    verifyInOrder([
      () =>
          repository.reauthenticate(SignInMethod.password, password: 'secret1'),
      () => repository.unlink(SignInMethod.password),
    ]);
  });

  test('PRF-18.1: Google is checked with Google', () async {
    when(() => repository.reauthenticate(SignInMethod.google))
        .thenAnswer((_) async => const Ok(null));

    await useCase((method: SignInMethod.google, password: null));

    verifyInOrder([
      () => repository.reauthenticate(SignInMethod.google),
      () => repository.unlink(SignInMethod.google),
    ]);
  });

  test('PRF-18.4: Apple is checked with Apple and its token revoked', () async {
    when(
      () =>
          repository.reauthenticate(SignInMethod.apple, revokeAppleToken: true),
    ).thenAnswer((_) async => const Ok(null));

    await useCase((method: SignInMethod.apple, password: null));

    verifyInOrder([
      () =>
          repository.reauthenticate(SignInMethod.apple, revokeAppleToken: true),
      () => repository.unlink(SignInMethod.apple),
    ]);
  });

  test('PRF-18.3: a wrong password unlinks nothing', () async {
    const failure = Failure.auth(AuthFailureReason.invalidCredentials);
    when(
      () =>
          repository.reauthenticate(SignInMethod.password, password: 'wrong11'),
    ).thenAnswer((_) async => const Err(failure));

    final result = await useCase((
      method: SignInMethod.password,
      password: 'wrong11',
    ));

    expect(
      result,
      isA<Err<void>>().having((e) => e.failure, 'failure', failure),
    );
    verifyNever(() => repository.unlink(any()));
    expect(analytics.events, isEmpty);
  });

  test('AUTH-19.3, PRF-18.2: a cancelled check unlinks nothing and sends '
      'nothing', () async {
    when(() => repository.reauthenticate(SignInMethod.google)).thenAnswer(
      (_) async => const Err(Failure.auth(AuthFailureReason.cancelled)),
    );

    await useCase((method: SignInMethod.google, password: null));

    verifyNever(() => repository.unlink(any()));
    expect(analytics.events, isEmpty);
  });

  test(
    'AUTH-19.3: a failed unlink returns its failure and sends nothing',
    () async {
      when(() => repository.reauthenticate(SignInMethod.google))
          .thenAnswer((_) async => const Ok(null));
      when(() => repository.unlink(SignInMethod.google))
          .thenAnswer((_) async => const Err(Failure.network()));

      final result = await useCase((
        method: SignInMethod.google,
        password: null,
      ));

      expect(
        result,
        isA<Err<void>>().having(
          (e) => e.failure,
          'failure',
          const Failure.network(),
        ),
      );
      expect(analytics.events, isEmpty);
    },
  );

  test('a method that is not linked is not unlinked', () async {
    signedInWith({SignInMethod.password, SignInMethod.google});

    expect(
      await useCase((method: SignInMethod.apple, password: null)),
      isA<Err<void>>(),
    );
    verifyNever(() => repository.unlink(any()));
  });

  test('PRF-15.2: the last method is never unlinked', () async {
    signedInWith({SignInMethod.google});

    expect(
      await useCase((method: SignInMethod.google, password: null)),
      isA<Err<void>>(),
    );
    verifyNever(() => repository.reauthenticate(SignInMethod.google));
    verifyNever(() => repository.unlink(any()));
  });

  test('AUTH-19.2: an unlink sends account_unlinked with the method', () async {
    when(() => repository.reauthenticate(SignInMethod.google))
        .thenAnswer((_) async => const Ok(null));

    await useCase((method: SignInMethod.google, password: null));

    expect(analytics.events, [
      const AnalyticsEvent.accountUnlinked(method: SignInMethod.google),
    ]);
  });
}
