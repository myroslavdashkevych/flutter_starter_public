import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/analytics_event.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_starter/domain/use_case/auth/delete_account_use_case.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helper/auth_fixture.dart';
import '../../../helper/fake_analytics_repository.dart';
import '../../../helper/mock.dart';

void main() {
  /// Both providers, as on iOS with Apple on (AUTH-9).
  const offered = {SignInMethod.apple, SignInMethod.google};

  late MockAuthRepository repository;
  late MockFavoriteRepository favoriteRepository;
  late FakeAnalyticsRepository analytics;
  late DeleteAccountUseCase useCase;

  setUp(() {
    repository = signedInAuthRepository();
    favoriteRepository = MockFavoriteRepository();
    when(() => favoriteRepository.clearForUser(testUser.id))
        .thenAnswer((_) async => const Ok(null));
    analytics = FakeAnalyticsRepository();
    useCase = DeleteAccountUseCase(repository, favoriteRepository, analytics);
  });

  test('PRF-5.2, PRF-6.1: re-authenticates first, then deletes the account and favorites', () async {
    when(
      () =>
          repository.reauthenticate(SignInMethod.password, password: 'secret1'),
    ).thenAnswer((_) async => const Ok(null));
    when(repository.deleteAccount).thenAnswer((_) async => const Ok(null));

    final result = await useCase((
      offeredProviders: offered,
      password: 'secret1',
    ));

    expect(result, isA<Ok<void>>());
    verifyInOrder([
      repository.authStateChanges,
      () =>
          repository.reauthenticate(SignInMethod.password, password: 'secret1'),
      repository.deleteAccount,
      () => favoriteRepository.clearForUser(testUser.id),
    ]);
  });

  /// A repository whose signed-in user has [methods].
  MockAuthRepository signedInWith(Set<SignInMethod> methods) {
    final user = testUser.copyWith(signInMethods: methods);
    when(repository.authStateChanges)
        .thenAnswer((_) => Stream<User?>.value(user));
    return repository;
  }

  test(
    'PRF-5.5: an account with only Google re-authenticates with Google',
    () async {
      signedInWith({SignInMethod.google});
      when(() => repository.reauthenticate(SignInMethod.google))
          .thenAnswer((_) async => const Ok(null));
      when(repository.deleteAccount).thenAnswer((_) async => const Ok(null));

      final result = await useCase((offeredProviders: offered, password: null));

      expect(result, isA<Ok<void>>());
      verifyInOrder([
        () => repository.reauthenticate(SignInMethod.google),
        repository.deleteAccount,
        () => favoriteRepository.clearForUser(testUser.id),
      ]);
      verifyNever(
        () => repository.reauthenticate(
          SignInMethod.password,
          password: any(named: 'password'),
        ),
      );
    },
  );

  test(
    'PRF-5.4, PRF-10.3: where Apple is not offered, an account with a password '
    'and Apple is checked with the password and its Apple token stays',
    () async {
      signedInWith({SignInMethod.password, SignInMethod.apple});
      when(
        () => repository.reauthenticate(
          SignInMethod.password,
          password: 'secret1',
        ),
      ).thenAnswer((_) async => const Ok(null));
      when(repository.deleteAccount).thenAnswer((_) async => const Ok(null));

      final result = await useCase((
        offeredProviders: {SignInMethod.google},
        password: 'secret1',
      ));

      expect(result, isA<Ok<void>>());
      verifyInOrder([
        () => repository.reauthenticate(
          SignInMethod.password,
          password: 'secret1',
        ),
        repository.deleteAccount,
      ]);
      verifyNever(
        () => repository.reauthenticate(
          SignInMethod.apple,
          revokeAppleToken: any(named: 'revokeAppleToken'),
        ),
      );
    },
  );

  test(
    'PRF-5.3, PRF-10.2: an account with a password and Apple re-authenticates '
    'with Apple and revokes its token',
    () async {
      signedInWith({SignInMethod.password, SignInMethod.apple});
      when(
        () => repository.reauthenticate(
          SignInMethod.apple,
          revokeAppleToken: true,
        ),
      ).thenAnswer((_) async => const Ok(null));
      when(repository.deleteAccount).thenAnswer((_) async => const Ok(null));

      final result = await useCase((offeredProviders: offered, password: null));

      expect(result, isA<Ok<void>>());
      verifyInOrder([
        () => repository.reauthenticate(
          SignInMethod.apple,
          revokeAppleToken: true,
        ),
        repository.deleteAccount,
      ]);
      verifyNever(
        () => repository.reauthenticate(
          SignInMethod.password,
          password: any(named: 'password'),
        ),
      );
    },
  );

  test('PRF-5.6: a cancelled provider sign-in deletes nothing', () async {
    const failure = Failure.auth(AuthFailureReason.cancelled);
    signedInWith({SignInMethod.google});
    when(() => repository.reauthenticate(SignInMethod.google))
        .thenAnswer((_) async => const Err(failure));

    final result = await useCase((offeredProviders: offered, password: null));

    expect(
      result,
      isA<Err<void>>().having((e) => e.failure, 'failure', failure),
    );
    verifyNever(repository.deleteAccount);
    verifyNever(() => favoriteRepository.clearForUser(any()));
  });

  test(
    'PRF-6.2: a failure to clear the favorites does not fail the deletion',
    () async {
      when(
        () => repository.reauthenticate(
          SignInMethod.password,
          password: 'secret1',
        ),
      ).thenAnswer((_) async => const Ok(null));
      when(repository.deleteAccount).thenAnswer((_) async => const Ok(null));
      when(() => favoriteRepository.clearForUser(testUser.id))
          .thenAnswer((_) async => const Err(Failure.cache()));

      final result = await useCase((
        offeredProviders: offered,
        password: 'secret1',
      ));

      expect(result, isA<Ok<void>>());
      verify(() => favoriteRepository.clearForUser(testUser.id)).called(1);
    },
  );

  test('PRF-7.1: a wrong password stops before deletion', () async {
    const failure = Failure.auth(AuthFailureReason.invalidCredentials);
    when(
      () =>
          repository.reauthenticate(SignInMethod.password, password: 'wrong11'),
    ).thenAnswer((_) async => const Err(failure));

    final result = await useCase((
      offeredProviders: offered,
      password: 'wrong11',
    ));

    expect(
      result,
      isA<Err<void>>().having((e) => e.failure, 'failure', failure),
    );
    verifyNever(repository.deleteAccount);
    verifyNever(() => favoriteRepository.clearForUser(any()));
  });

  test(
    'PRF-7.3: returns the failure of the deletion and keeps the favorites',
    () async {
      const failure = Failure.network();
      when(
        () => repository.reauthenticate(
          SignInMethod.password,
          password: 'secret1',
        ),
      ).thenAnswer((_) async => const Ok(null));
      when(repository.deleteAccount)
          .thenAnswer((_) async => const Err(failure));

      final result = await useCase((
        offeredProviders: offered,
        password: 'secret1',
      ));

      expect(
        result,
        isA<Err<void>>().having((e) => e.failure, 'failure', failure),
      );
      verifyNever(() => favoriteRepository.clearForUser(any()));
    },
  );

  test('PRF-8.1: a deletion logs account_deleted', () async {
    when(
      () =>
          repository.reauthenticate(SignInMethod.password, password: 'secret1'),
    ).thenAnswer((_) async => const Ok(null));
    when(repository.deleteAccount).thenAnswer((_) async => const Ok(null));

    await useCase((offeredProviders: offered, password: 'secret1'));

    expect(analytics.events, [const AnalyticsEvent.accountDeleted()]);
  });

  test('without a signed-in user nothing is checked or deleted', () async {
    when(repository.authStateChanges)
        .thenAnswer((_) => Stream<User?>.value(null));

    final result = await useCase((
      offeredProviders: offered,
      password: 'secret1',
    ));

    expect(
      result,
      isA<Err<void>>().having(
        (e) => e.failure,
        'failure',
        const Failure.auth(AuthFailureReason.unknown),
      ),
    );
    verifyNever(repository.deleteAccount);
    verifyNever(() => favoriteRepository.clearForUser(any()));
  });

  test('PRF-8.2: a failed deletion logs nothing', () async {
    when(
      () =>
          repository.reauthenticate(SignInMethod.password, password: 'secret1'),
    ).thenAnswer((_) async => const Ok(null));
    when(repository.deleteAccount)
        .thenAnswer((_) async => const Err(Failure.network()));

    await useCase((offeredProviders: offered, password: 'secret1'));

    expect(analytics.events, isEmpty);
  });
}
