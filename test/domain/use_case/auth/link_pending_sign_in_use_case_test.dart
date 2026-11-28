import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/analytics_event.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/use_case/auth/drop_pending_sign_in_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/link_pending_sign_in_use_case.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helper/fake_analytics_repository.dart';
import '../../../helper/mock.dart';

void main() {
  late MockAuthRepository repository;
  late FakeAnalyticsRepository analytics;
  late LinkPendingSignInUseCase useCase;

  setUp(() {
    repository = MockAuthRepository();
    analytics = FakeAnalyticsRepository();
    useCase = LinkPendingSignInUseCase(repository, analytics);
  });

  test('AUTH-17.2, AUTH-19.1: a linked pending sign-in returns its method and '
      'sends account_linked', () async {
    when(repository.linkPendingSignIn)
        .thenAnswer((_) async => const Ok(SignInMethod.google));

    final result = await useCase(());

    expect(
      result,
      isA<Ok<SignInMethod?>>().having(
        (ok) => ok.value,
        'value',
        SignInMethod.google,
      ),
    );
    expect(analytics.events, [
      const AnalyticsEvent.accountLinked(method: SignInMethod.google),
    ]);
  });

  test('nothing linked sends nothing', () async {
    when(repository.linkPendingSignIn).thenAnswer((_) async => const Ok(null));

    await useCase(());

    expect(analytics.events, isEmpty);
  });

  test('AUTH-19.3: a failed link sends nothing', () async {
    when(repository.linkPendingSignIn)
        .thenAnswer((_) async => const Err(Failure.network()));

    expect(await useCase(()), isA<Err<SignInMethod?>>());
    expect(analytics.events, isEmpty);
  });

  test('AUTH-18.1: dropping forgets the pending sign-in', () async {
    when(repository.dropPendingSignIn).thenAnswer((_) async => const Ok(null));

    await DropPendingSignInUseCase(repository)(());

    verify(repository.dropPendingSignIn).called(1);
  });
}
