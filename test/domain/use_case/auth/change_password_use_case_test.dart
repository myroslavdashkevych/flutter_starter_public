import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/analytics_event.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_starter/domain/use_case/auth/change_password_use_case.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helper/auth_fixture.dart';
import '../../../helper/fake_analytics_repository.dart';
import '../../../helper/mock.dart';

void main() {
  late MockAuthRepository repository;
  late FakeAnalyticsRepository analytics;
  late ChangePasswordUseCase useCase;

  void signedInWith(Set<SignInMethod> methods) {
    final user = testUser.copyWith(signInMethods: methods);
    when(repository.authStateChanges)
        .thenAnswer((_) => Stream<User?>.value(user));
  }

  void checkAnswers(Result<void> result) => when(
    () => repository.reauthenticate(SignInMethod.password, password: 'old111'),
  ).thenAnswer((_) async => result);

  setUpAll(() => registerFallbackValue(SignInMethod.password));

  setUp(() {
    repository = MockAuthRepository();
    analytics = FakeAnalyticsRepository();
    useCase = ChangePasswordUseCase(repository, analytics);
    when(() => repository.changePassword(password: 'new111'))
        .thenAnswer((_) async => const Ok(null));
  });

  test('PRF-21.1: checks the current password, then changes it', () async {
    signedInWith({SignInMethod.password});
    checkAnswers(const Ok(null));

    final result = await useCase((
      currentPassword: 'old111',
      newPassword: 'new111',
    ));

    expect(result, isA<Ok<void>>());
    verifyInOrder([
      () =>
          repository.reauthenticate(SignInMethod.password, password: 'old111'),
      () => repository.changePassword(password: 'new111'),
    ]);
  });

  test(
    'PRF-21.1: an account with Apple is still checked with the password',
    () async {
      signedInWith({SignInMethod.password, SignInMethod.apple});
      checkAnswers(const Ok(null));

      await useCase((currentPassword: 'old111', newPassword: 'new111'));

      verify(
        () => repository.reauthenticate(
          SignInMethod.password,
          password: 'old111',
        ),
      ).called(1);
      verifyNever(() => repository.reauthenticate(SignInMethod.apple));
    },
  );

  test('PRF-24.1: a wrong current password changes nothing', () async {
    signedInWith({SignInMethod.password});
    checkAnswers(const Err(Failure.auth(AuthFailureReason.invalidCredentials)));

    final result = await useCase((
      currentPassword: 'old111',
      newPassword: 'new111',
    ));

    expect(
      result,
      const Err<void>(Failure.auth(AuthFailureReason.invalidCredentials)),
    );
    verifyNever(
      () => repository.changePassword(password: any(named: 'password')),
    );
  });

  test('an account without a password is refused', () async {
    signedInWith({SignInMethod.google});

    final result = await useCase((
      currentPassword: 'old111',
      newPassword: 'new111',
    ));

    expect(result, const Err<void>(Failure.auth(AuthFailureReason.unknown)));
    verifyNever(
      () => repository.reauthenticate(any(), password: any(named: 'password')),
    );
  });

  test('AUTH-20.1, AUTH-20.3: password_changed only on success', () async {
    signedInWith({SignInMethod.password});
    checkAnswers(const Ok(null));

    await useCase((currentPassword: 'old111', newPassword: 'new111'));
    expect(analytics.events, [const AnalyticsEvent.passwordChanged()]);

    when(() => repository.changePassword(password: 'new111')).thenAnswer(
      (_) async => const Err(Failure.auth(AuthFailureReason.weakPassword)),
    );
    await useCase((currentPassword: 'old111', newPassword: 'new111'));
    expect(analytics.events, hasLength(1));
  });
}
