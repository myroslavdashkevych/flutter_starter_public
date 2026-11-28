import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_starter/domain/use_case/auth/delete_account_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/reload_user_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/send_email_verification_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/sign_out_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/watch_auth_state_use_case.dart';
import 'package:flutter_starter/presentation/profile/bloc/profile_bloc.dart';
import 'package:flutter_starter/presentation/profile/bloc/profile_event.dart';
import 'package:flutter_starter/presentation/profile/bloc/profile_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helper/auth_fixture.dart';
import '../../../helper/fake_analytics_repository.dart';
import '../../../helper/fake_favorite_repository.dart';
import '../../../helper/mock.dart';

void main() {
  const password = 'secret1';

  /// Both providers, as on iOS with Apple on (AUTH-9).
  const offered = {SignInMethod.apple, SignInMethod.google};

  late MockAuthRepository repository;

  ProfileBloc build() => ProfileBloc(
    WatchAuthStateUseCase(repository),
    SignOutUseCase(repository),
    DeleteAccountUseCase(
      repository,
      FakeFavoriteRepository(),
      FakeAnalyticsRepository(),
    ),
    SendEmailVerificationUseCase(repository),
    ReloadUserUseCase(repository),
  );

  /// After the bloc has subscribed, so that its state stays out of the test,
  /// gives the deletion's own read of the user [user] (PRF-5 picks the
  /// re-authentication by the user's methods).
  Future<void> deletionSeesUser(User user) async {
    await pumpEventQueue();
    when(repository.authStateChanges)
        .thenAnswer((_) => Stream<User?>.value(user));
  }

  const googleUser = User(
    id: 'user-1',
    email: 'user@example.com',
    signInMethods: {SignInMethod.google},
  );

  setUp(() {
    repository = MockAuthRepository();
    when(repository.authStateChanges)
        .thenAnswer((_) => const Stream<User?>.empty());
  });

  blocTest<ProfileBloc, ProfileState>(
    'PRF-1.1: the auth state is unknown until the first event',
    build: build,
    verify: (bloc) => expect(bloc.state.isAuthKnown, isFalse),
  );

  blocTest<ProfileBloc, ProfileState>(
    'PRF-3.1: shows the current user and follows changes',
    setUp: () {
      when(repository.authStateChanges)
          .thenAnswer((_) => Stream.fromIterable([testUser, null]));
    },
    build: build,
    expect: () => [
      const ProfileState(user: testUser, isAuthKnown: true),
      const ProfileState(isAuthKnown: true),
    ],
  );

  blocTest<ProfileBloc, ProfileState>(
    'PRF-2.1: a guest is known without a user',
    setUp: () {
      when(repository.authStateChanges)
          .thenAnswer((_) => Stream<User?>.value(null));
    },
    build: build,
    expect: () => [const ProfileState(isAuthKnown: true)],
  );

  test('stops following the user when closed', () async {
    final users = StreamController<User?>();
    addTearDown(users.close);
    when(repository.authStateChanges).thenAnswer((_) => users.stream);
    final bloc = build();
    await pumpEventQueue();
    expect(users.hasListener, isTrue);

    await bloc.close();

    expect(users.hasListener, isFalse);
  });

  blocTest<ProfileBloc, ProfileState>(
    'PRF-4.1: a successful sign-out leaves no failure',
    setUp: () {
      when(repository.signOut).thenAnswer((_) async => const Ok(null));
    },
    build: build,
    act: (bloc) => bloc.add(const ProfileSignOutRequested()),
    expect: () => [const ProfileState()],
    verify: (_) => verify(repository.signOut).called(1),
  );

  blocTest<ProfileBloc, ProfileState>(
    'PRF-4.3: a failed sign-out reports the failure',
    setUp: () {
      when(repository.signOut)
          .thenAnswer((_) async => const Err(Failure.network()));
    },
    build: build,
    act: (bloc) => bloc.add(const ProfileSignOutRequested()),
    expect: () => [
      const ProfileState(),
      const ProfileState(signOutFailure: Failure.network()),
    ],
  );

  blocTest<ProfileBloc, ProfileState>(
    'PRF-5.2: a successful deletion goes through deleting',
    setUp: () {
      when(
        () => repository.reauthenticate(
          SignInMethod.password,
          password: password,
        ),
      ).thenAnswer((_) async => const Ok(null));
      when(repository.deleteAccount).thenAnswer((_) async => const Ok(null));
    },
    build: build,
    act: (bloc) async {
      await deletionSeesUser(testUser);
      bloc.add(
        const ProfileDeleteRequested(
          offeredProviders: offered,
          password: password,
        ),
      );
    },
    expect: () => [const ProfileState(isDeleting: true), const ProfileState()],
  );

  blocTest<ProfileBloc, ProfileState>(
    'PRF-7.1: a wrong password keeps the account, and a retry clears the failure',
    setUp: () {
      when(
        () => repository.reauthenticate(
          SignInMethod.password,
          password: password,
        ),
      ).thenAnswer(
        (_) async =>
            const Err(Failure.auth(AuthFailureReason.invalidCredentials)),
      );
    },
    build: build,
    act: (bloc) async {
      await deletionSeesUser(testUser);
      bloc.add(
        const ProfileDeleteRequested(
          offeredProviders: offered,
          password: password,
        ),
      );
      await pumpEventQueue();
      bloc.add(
        const ProfileDeleteRequested(
          offeredProviders: offered,
          password: password,
        ),
      );
    },
    expect: () => [
      const ProfileState(isDeleting: true),
      const ProfileState(
        deleteFailure: Failure.auth(AuthFailureReason.invalidCredentials),
      ),
      const ProfileState(isDeleting: true),
      const ProfileState(
        deleteFailure: Failure.auth(AuthFailureReason.invalidCredentials),
      ),
    ],
    verify: (_) => verifyNever(repository.deleteAccount),
  );

  blocTest<ProfileBloc, ProfileState>(
    'PRF-7.2: a different provider account shows its message',
    setUp: () {
      when(() => repository.reauthenticate(SignInMethod.google)).thenAnswer(
        (_) async => const Err(Failure.auth(AuthFailureReason.userMismatch)),
      );
    },
    build: build,
    act: (bloc) async {
      await deletionSeesUser(googleUser);
      bloc.add(const ProfileDeleteRequested(offeredProviders: offered));
    },
    expect: () => [
      const ProfileState(isDeleting: true),
      const ProfileState(
        deleteFailure: Failure.auth(AuthFailureReason.userMismatch),
      ),
    ],
    verify: (_) => verifyNever(repository.deleteAccount),
  );

  blocTest<ProfileBloc, ProfileState>(
    'PRF-5.6: a cancelled provider sign-in shows no failure and deletes nothing',
    setUp: () {
      when(() => repository.reauthenticate(SignInMethod.google)).thenAnswer(
        (_) async => const Err(Failure.auth(AuthFailureReason.cancelled)),
      );
    },
    build: build,
    act: (bloc) async {
      await deletionSeesUser(googleUser);
      bloc.add(const ProfileDeleteRequested(offeredProviders: offered));
    },
    expect: () => [const ProfileState(isDeleting: true), const ProfileState()],
    verify: (_) => verifyNever(repository.deleteAccount),
  );

  group('account actions do not overlap', () {
    late Completer<Result<void>> response;

    setUp(() => response = Completer<Result<void>>());

    blocTest<ProfileBloc, ProfileState>(
      'PRF-9.1: a repeated deletion while one runs starts no second request',
      setUp: () {
        when(
          () => repository.reauthenticate(
            SignInMethod.password,
            password: password,
          ),
        ).thenAnswer((_) => response.future);
      },
      build: build,
      act: (bloc) async {
        await deletionSeesUser(testUser);
        bloc.add(
          const ProfileDeleteRequested(
            offeredProviders: offered,
            password: password,
          ),
        );
        await pumpEventQueue();
        bloc.add(
          const ProfileDeleteRequested(
            offeredProviders: offered,
            password: password,
          ),
        );
        await pumpEventQueue();
        response.complete(
          const Err(Failure.auth(AuthFailureReason.invalidCredentials)),
        );
      },
      expect: () => [
        const ProfileState(isDeleting: true),
        const ProfileState(
          deleteFailure: Failure.auth(AuthFailureReason.invalidCredentials),
        ),
      ],
      verify: (_) => verify(
        () => repository.reauthenticate(
          SignInMethod.password,
          password: password,
        ),
      ).called(1),
    );

    blocTest<ProfileBloc, ProfileState>(
      'PRF-9.2: a repeated sign-out while one runs starts no second request',
      setUp: () {
        when(repository.signOut).thenAnswer((_) => response.future);
      },
      build: build,
      act: (bloc) async {
        bloc.add(const ProfileSignOutRequested());
        await pumpEventQueue();
        bloc.add(const ProfileSignOutRequested());
        await pumpEventQueue();
        response.complete(const Ok(null));
      },
      verify: (_) => verify(repository.signOut).called(1),
    );

    blocTest<ProfileBloc, ProfileState>(
      'a sign-out while the deletion runs starts nothing',
      setUp: () {
        when(
          () => repository.reauthenticate(
            SignInMethod.password,
            password: password,
          ),
        ).thenAnswer((_) => response.future);
      },
      build: build,
      act: (bloc) async {
        await deletionSeesUser(testUser);
        bloc.add(
          const ProfileDeleteRequested(
            offeredProviders: offered,
            password: password,
          ),
        );
        await pumpEventQueue();
        bloc.add(const ProfileSignOutRequested());
        await pumpEventQueue();
        response.complete(
          const Err(Failure.auth(AuthFailureReason.invalidCredentials)),
        );
      },
      verify: (_) => verifyNever(repository.signOut),
    );
  });

  group('send again', () {
    const send = ProfileVerificationEmailRequested(languageCode: 'uk');
    const failure = Failure.auth(AuthFailureReason.tooManyRequests);

    blocTest<ProfileBloc, ProfileState>(
      'PRF-12.1: a sent email is confirmed',
      setUp: () {
        when(() => repository.sendEmailVerification(languageCode: 'uk'))
            .thenAnswer((_) async => const Ok(null));
      },
      build: build,
      act: (bloc) => bloc.add(send),
      expect: () => [
        const ProfileState(
          verificationMessage: ProfileVerificationMessage.sent,
        ),
      ],
    );

    blocTest<ProfileBloc, ProfileState>(
      'PRF-12.2: a failure is shown, and a new tap clears it first',
      setUp: () {
        when(() => repository.sendEmailVerification(languageCode: 'uk'))
            .thenAnswer((_) async => const Err(failure));
      },
      build: build,
      act: (bloc) async {
        bloc.add(send);
        await pumpEventQueue();
        bloc.add(send);
      },
      expect: () => [
        const ProfileState(verificationFailure: failure),
        const ProfileState(),
        const ProfileState(verificationFailure: failure),
      ],
    );

    final response = Completer<Result<void>>();
    blocTest<ProfileBloc, ProfileState>(
      'PRF-12.3: a repeated tap while one runs starts no second request',
      setUp: () {
        when(() => repository.sendEmailVerification(languageCode: 'uk'))
            .thenAnswer((_) => response.future);
      },
      build: build,
      act: (bloc) async {
        bloc.add(send);
        await pumpEventQueue();
        bloc.add(send);
        await pumpEventQueue();
        response.complete(const Ok(null));
      },
      verify: (_) =>
          verify(() => repository.sendEmailVerification(languageCode: 'uk'))
              .called(1),
    );
  });

  group('I have verified', () {
    const check = ProfileVerificationCheckRequested();

    blocTest<ProfileBloc, ProfileState>(
      'PRF-13.1: a verified email updates the user without a message',
      setUp: () {
        when(
          repository.reloadUser,
        ).thenAnswer((_) async => Ok(testUser.copyWith(isEmailVerified: true)));
      },
      build: build,
      act: (bloc) => bloc.add(check),
      expect: () => [
        ProfileState(user: testUser.copyWith(isEmailVerified: true)),
      ],
    );

    blocTest<ProfileBloc, ProfileState>(
      'PRF-13.2: an unverified email says it is not verified yet',
      setUp: () {
        when(repository.reloadUser).thenAnswer((_) async => const Ok(testUser));
      },
      build: build,
      act: (bloc) => bloc.add(check),
      expect: () => [
        const ProfileState(
          user: testUser,
          verificationMessage: ProfileVerificationMessage.notVerifiedYet,
        ),
      ],
    );

    final response = Completer<Result<User>>();
    blocTest<ProfileBloc, ProfileState>(
      'PRF-13.3: a repeated tap while one runs starts no second request',
      setUp: () {
        when(repository.reloadUser).thenAnswer((_) => response.future);
      },
      build: build,
      act: (bloc) async {
        bloc.add(check);
        await pumpEventQueue();
        bloc.add(check);
        await pumpEventQueue();
        response.complete(const Ok(testUser));
      },
      verify: (_) => verify(repository.reloadUser).called(1),
    );
  });

  test('OBS-7.1: the delete event does not show the password', () {
    expect(
      const ProfileDeleteRequested(
        offeredProviders: offered,
        password: password,
      ).toString(),
      isNot(contains(password)),
    );
  });
}
