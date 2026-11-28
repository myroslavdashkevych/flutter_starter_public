import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/analytics_event.dart';
import 'package:flutter_starter/domain/entity/provider_sign_in.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_starter/domain/use_case/auth/sign_in_with_google_use_case.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helper/auth_fixture.dart';
import '../../../helper/fake_analytics_repository.dart';
import '../../../helper/mock.dart';

void main() {
  const method = SignInMethod.google;

  late MockAuthRepository repository;
  late FakeAnalyticsRepository analytics;
  late SignInWithGoogleUseCase useCase;

  setUp(() {
    repository = MockAuthRepository();
    analytics = FakeAnalyticsRepository();
    useCase = SignInWithGoogleUseCase(repository, analytics);
  });

  test('AUTH-10.1: returns the signed-in user', () async {
    when(repository.signInWithGoogle).thenAnswer(
      (_) async => const Ok(ProviderSignIn(user: testUser, isNewUser: false)),
    );

    final result = await useCase(());

    expect(result, isA<Ok<User>>().having((ok) => ok.value, 'value', testUser));
  });

  test('AUTH-8.4: a new account sends sign_up with the method', () async {
    when(repository.signInWithGoogle).thenAnswer(
      (_) async => const Ok(ProviderSignIn(user: testUser, isNewUser: true)),
    );

    await useCase(());

    expect(analytics.events, [const AnalyticsEvent.signedUp(method: method)]);
  });

  test('AUTH-8.3: an existing account sends login with the method', () async {
    when(repository.signInWithGoogle).thenAnswer(
      (_) async => const Ok(ProviderSignIn(user: testUser, isNewUser: false)),
    );

    await useCase(());

    expect(analytics.events, [const AnalyticsEvent.signedIn(method: method)]);
  });

  test('AUTH-8.6: a failure or cancel sends nothing', () async {
    for (final reason in [
      AuthFailureReason.cancelled,
      AuthFailureReason.accountExistsWithDifferentCredential,
    ]) {
      when(repository.signInWithGoogle)
          .thenAnswer((_) async => Err(Failure.auth(reason)));

      final result = await useCase(());

      expect(
        result,
        isA<Err<User>>().having(
          (err) => err.failure,
          'failure',
          Failure.auth(reason),
        ),
      );
    }
    expect(analytics.events, isEmpty);
  });
}
