import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/analytics_event.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_starter/domain/use_case/auth/change_email_use_case.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helper/auth_fixture.dart';
import '../../../helper/fake_analytics_repository.dart';
import '../../../helper/mock.dart';

void main() {
  const params = (
    currentPassword: 'secret1',
    newEmail: 'new@example.com',
    languageCode: 'uk',
  );

  late MockAuthRepository repository;
  late FakeAnalyticsRepository analytics;
  late ChangeEmailUseCase useCase;

  void signedInWith(Set<SignInMethod> methods) {
    final user = testUser.copyWith(signInMethods: methods);
    when(repository.authStateChanges)
        .thenAnswer((_) => Stream<User?>.value(user));
  }

  void checkAnswers(Result<void> result) => when(
    () => repository.reauthenticate(SignInMethod.password, password: 'secret1'),
  ).thenAnswer((_) async => result);

  void linkAnswers(Result<void> result) => when(
    () => repository.sendEmailChangeLink(
      newEmail: 'new@example.com',
      languageCode: 'uk',
    ),
  ).thenAnswer((_) async => result);

  setUpAll(() => registerFallbackValue(SignInMethod.password));

  setUp(() {
    repository = MockAuthRepository();
    analytics = FakeAnalyticsRepository();
    useCase = ChangeEmailUseCase(repository, analytics);
    linkAnswers(const Ok(null));
  });

  test('PRF-22.1, AUTH-14.3: checks the password, then sends the link in the language', () async {
    signedInWith({SignInMethod.password, SignInMethod.google});
    checkAnswers(const Ok(null));

    final result = await useCase(params);

    expect(result, isA<Ok<void>>());
    verifyInOrder([
      () =>
          repository.reauthenticate(SignInMethod.password, password: 'secret1'),
      () => repository.sendEmailChangeLink(
        newEmail: 'new@example.com',
        languageCode: 'uk',
      ),
    ]);
  });

  test('PRF-24.1: a wrong password sends no link', () async {
    signedInWith({SignInMethod.password});
    checkAnswers(const Err(Failure.auth(AuthFailureReason.invalidCredentials)));

    final result = await useCase(params);

    expect(
      result,
      const Err<void>(Failure.auth(AuthFailureReason.invalidCredentials)),
    );
    verifyNever(
      () => repository.sendEmailChangeLink(
        newEmail: any(named: 'newEmail'),
        languageCode: any(named: 'languageCode'),
      ),
    );
  });

  test('an account without a password is refused', () async {
    signedInWith({SignInMethod.apple});

    final result = await useCase(params);

    expect(result, const Err<void>(Failure.auth(AuthFailureReason.unknown)));
    verifyNever(
      () => repository.reauthenticate(any(), password: any(named: 'password')),
    );
  });

  test(
    'AUTH-20.2, AUTH-20.3: email_change_requested only on success',
    () async {
      signedInWith({SignInMethod.password});
      checkAnswers(const Ok(null));

      await useCase(params);
      expect(analytics.events, [const AnalyticsEvent.emailChangeRequested()]);

      linkAnswers(const Err(Failure.network()));
      await useCase(params);
      expect(analytics.events, hasLength(1));
    },
  );
}
