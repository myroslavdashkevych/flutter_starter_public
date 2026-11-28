import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_starter/domain/use_case/auth/add_password_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/change_email_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/change_password_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/link_sign_in_method_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/unlink_sign_in_method_use_case.dart';
import 'package:flutter_starter/domain/use_case/auth/watch_auth_state_use_case.dart';
import 'package:flutter_starter/presentation/auth/bloc/auth_field_error.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_in_method_bloc.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_in_method_event.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_in_method_outcome.dart';
import 'package:flutter_starter/presentation/auth/bloc/sign_in_method_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helper/auth_fixture.dart';
import '../../../helper/fake_analytics_repository.dart';
import '../../../helper/mock.dart';

void main() {
  const passwordUser = testUser;
  const googleUser = User(
    id: 'user-1',
    email: 'user@example.com',
    signInMethods: {SignInMethod.google},
  );
  const linked = SignInMethodState(user: passwordUser, isAuthKnown: true);

  /// Both providers, as on iOS with Apple on (AUTH-9).
  const offered = {SignInMethod.apple, SignInMethod.google};

  late MockAuthRepository repository;

  SignInMethodBloc build() {
    final analytics = FakeAnalyticsRepository();
    return SignInMethodBloc(
      WatchAuthStateUseCase(repository),
      LinkSignInMethodUseCase(repository, analytics),
      AddPasswordUseCase(repository, analytics),
      UnlinkSignInMethodUseCase(repository, analytics),
      ChangePasswordUseCase(repository, analytics),
      ChangeEmailUseCase(repository, analytics),
    );
  }

  void signedInAs(User user) =>
      when(repository.authStateChanges)
          .thenAnswer((_) => Stream<User?>.value(user));

  setUpAll(() => registerFallbackValue(SignInMethod.password));

  setUp(() {
    repository = MockAuthRepository();
    signedInAs(passwordUser);
  });

  blocTest<SignInMethodBloc, SignInMethodState>(
    'PRF-15.1: follows the current user',
    build: build,
    expect: () => [linked],
  );

  blocTest<SignInMethodBloc, SignInMethodState>(
    'PRF-16.1: linking Google checks the password first, then links',
    setUp: () {
      when(
        () => repository.reauthenticate(
          SignInMethod.password,
          password: 'secret1',
        ),
      ).thenAnswer((_) async => const Ok(null));
      when(repository.linkGoogle).thenAnswer((_) async => const Ok(null));
    },
    build: build,
    act: (bloc) async {
      await pumpEventQueue();
      bloc.add(
        const SignInMethodLinkRequested(
          offeredProviders: offered,
          method: SignInMethod.google,
          password: 'secret1',
        ),
      );
    },
    skip: 1,
    expect: () => [linked.copyWith(isBusy: true), linked],
    verify: (_) => verifyInOrder([
      () =>
          repository.reauthenticate(SignInMethod.password, password: 'secret1'),
      repository.linkGoogle,
    ]),
  );

  blocTest<SignInMethodBloc, SignInMethodState>(
    'PRF-16.4: a cancelled provider sign-in shows nothing',
    setUp: () {
      signedInAs(googleUser);
      when(() => repository.reauthenticate(SignInMethod.google)).thenAnswer(
        (_) async => const Err(Failure.auth(AuthFailureReason.cancelled)),
      );
    },
    build: build,
    act: (bloc) async {
      await pumpEventQueue();
      bloc.add(
        const SignInMethodLinkRequested(
          offeredProviders: offered,
          method: SignInMethod.apple,
        ),
      );
    },
    skip: 1,
    expect: () => [
      const SignInMethodState(
        user: googleUser,
        isAuthKnown: true,
        isBusy: true,
      ),
      const SignInMethodState(user: googleUser, isAuthKnown: true),
    ],
    verify: (_) => verifyNever(repository.linkApple),
  );

  blocTest<SignInMethodBloc, SignInMethodState>(
    'PRF-16.6: a provider account of another user shows its message',
    setUp: () {
      when(
        () => repository.reauthenticate(
          SignInMethod.password,
          password: 'secret1',
        ),
      ).thenAnswer((_) async => const Ok(null));
      when(repository.linkGoogle).thenAnswer(
        (_) async =>
            const Err(Failure.auth(AuthFailureReason.credentialAlreadyInUse)),
      );
    },
    build: build,
    act: (bloc) async {
      await pumpEventQueue();
      bloc.add(
        const SignInMethodLinkRequested(
          offeredProviders: offered,
          method: SignInMethod.google,
          password: 'secret1',
        ),
      );
    },
    skip: 2,
    expect: () => [
      linked.copyWith(
        failure: const Failure.auth(AuthFailureReason.credentialAlreadyInUse),
      ),
    ],
  );

  blocTest<SignInMethodBloc, SignInMethodState>(
    'PRF-16.5: a wrong password shows its message and links nothing',
    setUp: () {
      when(
        () => repository.reauthenticate(
          SignInMethod.password,
          password: 'wrong11',
        ),
      ).thenAnswer(
        (_) async =>
            const Err(Failure.auth(AuthFailureReason.invalidCredentials)),
      );
    },
    build: build,
    act: (bloc) async {
      await pumpEventQueue();
      bloc.add(
        const SignInMethodLinkRequested(
          offeredProviders: offered,
          method: SignInMethod.google,
          password: 'wrong11',
        ),
      );
    },
    skip: 2,
    expect: () => [
      linked.copyWith(
        failure: const Failure.auth(AuthFailureReason.invalidCredentials),
      ),
    ],
    verify: (_) => verifyNever(repository.linkGoogle),
  );

  group('add password', () {
    setUp(() => signedInAs(googleUser));
    const google = SignInMethodState(user: googleUser, isAuthKnown: true);

    blocTest<SignInMethodBloc, SignInMethodState>(
      'PRF-17.3: a short password or a different confirmation sends nothing',
      build: build,
      act: (bloc) async {
        await pumpEventQueue();
        bloc.add(
          const SignInMethodPasswordAddRequested(
            offeredProviders: offered,
            password: '12345',
            confirmation: '54321',
          ),
        );
      },
      skip: 1,
      expect: () => [
        google.copyWith(
          passwordError: AuthFieldError.passwordTooShort,
          confirmationError: AuthFieldError.passwordsDoNotMatch,
        ),
      ],
      verify: (_) {
        verifyNever(() => repository.reauthenticate(SignInMethod.google));
        verifyNever(
          () => repository.addPassword(password: any(named: 'password')),
        );
      },
    );

    blocTest<SignInMethodBloc, SignInMethodState>(
      'PRF-17.1: a valid password is added after a Google check',
      setUp: () {
        when(() => repository.reauthenticate(SignInMethod.google))
            .thenAnswer((_) async => const Ok(null));
        when(() => repository.addPassword(password: 'secret1'))
            .thenAnswer((_) async => const Ok(null));
      },
      build: build,
      act: (bloc) async {
        await pumpEventQueue();
        bloc.add(
          const SignInMethodPasswordAddRequested(
            offeredProviders: offered,
            password: 'secret1',
            confirmation: 'secret1',
          ),
        );
      },
      skip: 1,
      expect: () => [google.copyWith(isBusy: true), google],
      verify: (_) => verifyInOrder([
        () => repository.reauthenticate(SignInMethod.google),
        () => repository.addPassword(password: 'secret1'),
      ]),
    );
  });

  blocTest<SignInMethodBloc, SignInMethodState>(
    'PRF-18.1: unlinking checks the method being removed, then ends without a '
    'failure',
    setUp: () {
      signedInAs(
        passwordUser.copyWith(
          signInMethods: {SignInMethod.password, SignInMethod.google},
        ),
      );
      when(() => repository.reauthenticate(SignInMethod.google))
          .thenAnswer((_) async => const Ok(null));
      when(() => repository.unlink(SignInMethod.google))
          .thenAnswer((_) async => const Ok(null));
    },
    build: build,
    act: (bloc) async {
      await pumpEventQueue();
      bloc.add(const SignInMethodUnlinkRequested(method: SignInMethod.google));
    },
    skip: 1,
    expect: () {
      final state = SignInMethodState(
        user: passwordUser.copyWith(
          signInMethods: {SignInMethod.password, SignInMethod.google},
        ),
        isAuthKnown: true,
      );
      return [state.copyWith(isBusy: true), state];
    },
    verify: (_) => verifyInOrder([
      () => repository.reauthenticate(SignInMethod.google),
      () => repository.unlink(SignInMethod.google),
    ]),
  );

  blocTest<SignInMethodBloc, SignInMethodState>(
    'PRF-26.1: opening a dialog clears the failure of the last one',
    setUp: () {
      when(
        () => repository.reauthenticate(
          SignInMethod.password,
          password: 'wrong11',
        ),
      ).thenAnswer(
        (_) async =>
            const Err(Failure.auth(AuthFailureReason.invalidCredentials)),
      );
    },
    build: build,
    act: (bloc) async {
      await pumpEventQueue();
      bloc.add(
        const SignInMethodLinkRequested(
          offeredProviders: offered,
          method: SignInMethod.google,
          password: 'wrong11',
        ),
      );
      await pumpEventQueue();
      bloc.add(const SignInMethodDialogOpened());
    },
    skip: 3,
    expect: () => [linked],
  );

  blocTest<SignInMethodBloc, SignInMethodState>(
    'PRF-26.2: opening a dialog clears the field errors of the last one',
    build: build,
    act: (bloc) async {
      await pumpEventQueue();
      bloc.add(
        const SignInMethodPasswordChangeRequested(
          currentPassword: '',
          password: '12345',
          confirmation: '54321',
        ),
      );
      await pumpEventQueue();
      bloc.add(const SignInMethodDialogOpened());
    },
    skip: 1,
    expect: () => [
      linked.copyWith(
        currentPasswordError: AuthFieldError.passwordEmpty,
        passwordError: AuthFieldError.passwordTooShort,
        confirmationError: AuthFieldError.passwordsDoNotMatch,
      ),
      linked,
    ],
  );

  group('change password', () {
    blocTest<SignInMethodBloc, SignInMethodState>(
      'PRF-21.3: validation errors send no request',
      build: build,
      act: (bloc) async {
        await pumpEventQueue();
        bloc.add(
          const SignInMethodPasswordChangeRequested(
            currentPassword: '',
            password: '12345',
            confirmation: '54321',
          ),
        );
      },
      skip: 1,
      expect: () => [
        linked.copyWith(
          currentPasswordError: AuthFieldError.passwordEmpty,
          passwordError: AuthFieldError.passwordTooShort,
          confirmationError: AuthFieldError.passwordsDoNotMatch,
        ),
      ],
      verify: (_) => verifyNever(
        () =>
            repository.reauthenticate(any(), password: any(named: 'password')),
      ),
    );

    blocTest<SignInMethodBloc, SignInMethodState>(
      'PRF-21.1: success sets the passwordChanged outcome',
      setUp: () {
        when(
          () => repository.reauthenticate(
            SignInMethod.password,
            password: 'old111',
          ),
        ).thenAnswer((_) async => const Ok(null));
        when(() => repository.changePassword(password: 'new111'))
            .thenAnswer((_) async => const Ok(null));
      },
      build: build,
      act: (bloc) async {
        await pumpEventQueue();
        bloc.add(
          const SignInMethodPasswordChangeRequested(
            currentPassword: 'old111',
            password: 'new111',
            confirmation: 'new111',
          ),
        );
      },
      skip: 1,
      expect: () => [
        linked.copyWith(isBusy: true),
        linked.copyWith(outcome: SignInMethodOutcome.passwordChanged),
      ],
    );

    blocTest<SignInMethodBloc, SignInMethodState>(
      'PRF-24.1: a wrong current password keeps the failure and no outcome',
      setUp: () {
        when(
          () => repository.reauthenticate(
            SignInMethod.password,
            password: 'wrong11',
          ),
        ).thenAnswer(
          (_) async =>
              const Err(Failure.auth(AuthFailureReason.invalidCredentials)),
        );
      },
      build: build,
      act: (bloc) async {
        await pumpEventQueue();
        bloc.add(
          const SignInMethodPasswordChangeRequested(
            currentPassword: 'wrong11',
            password: 'new111',
            confirmation: 'new111',
          ),
        );
      },
      skip: 1,
      expect: () => [
        linked.copyWith(isBusy: true),
        linked.copyWith(
          failure: const Failure.auth(AuthFailureReason.invalidCredentials),
        ),
      ],
      verify: (_) => verifyNever(
        () => repository.changePassword(password: any(named: 'password')),
      ),
    );
  });

  group('change email', () {
    blocTest<SignInMethodBloc, SignInMethodState>(
      'PRF-22.3, PRF-22.4: the same address or an invalid email sends no request',
      build: build,
      act: (bloc) async {
        await pumpEventQueue();
        bloc
          ..add(
            const SignInMethodEmailChangeRequested(
              currentPassword: 'secret1',
              email: 'USER@example.com',
              languageCode: 'en',
            ),
          )
          ..add(
            const SignInMethodEmailChangeRequested(
              currentPassword: '',
              email: 'not-an-email',
              languageCode: 'en',
            ),
          );
      },
      skip: 1,
      expect: () => [
        linked.copyWith(emailError: AuthFieldError.emailUnchanged),
        linked.copyWith(
          currentPasswordError: AuthFieldError.passwordEmpty,
          emailError: AuthFieldError.emailInvalid,
        ),
      ],
      verify: (_) => verifyNever(
        () =>
            repository.reauthenticate(any(), password: any(named: 'password')),
      ),
    );

    blocTest<SignInMethodBloc, SignInMethodState>(
      'PRF-22.1: success sets the emailChangeRequested outcome',
      setUp: () {
        when(
          () => repository.reauthenticate(
            SignInMethod.password,
            password: 'secret1',
          ),
        ).thenAnswer((_) async => const Ok(null));
        when(
          () => repository.sendEmailChangeLink(
            newEmail: 'new@example.com',
            languageCode: 'uk',
          ),
        ).thenAnswer((_) async => const Ok(null));
      },
      build: build,
      act: (bloc) async {
        await pumpEventQueue();
        bloc.add(
          const SignInMethodEmailChangeRequested(
            currentPassword: 'secret1',
            email: 'new@example.com',
            languageCode: 'uk',
          ),
        );
      },
      skip: 1,
      expect: () => [
        linked.copyWith(isBusy: true),
        linked.copyWith(outcome: SignInMethodOutcome.emailChangeRequested),
      ],
    );
  });

  group('actions do not overlap', () {
    late Completer<Result<void>> response;

    setUp(() {
      response = Completer<Result<void>>();
      when(
        () => repository.reauthenticate(
          SignInMethod.password,
          password: 'secret1',
        ),
      ).thenAnswer((_) => response.future);
      when(repository.linkGoogle).thenAnswer((_) async => const Ok(null));
    });

    blocTest<SignInMethodBloc, SignInMethodState>(
      'PRF-19.1: a request while one runs starts nothing',
      build: build,
      act: (bloc) async {
        await pumpEventQueue();
        bloc
          ..add(
            const SignInMethodLinkRequested(
              offeredProviders: offered,
              method: SignInMethod.google,
              password: 'secret1',
            ),
          )
          ..add(
            const SignInMethodUnlinkRequested(
              method: SignInMethod.password,
              password: 'secret1',
            ),
          )
          ..add(
            const SignInMethodLinkRequested(
              offeredProviders: offered,
              method: SignInMethod.apple,
              password: 'secret1',
            ),
          );
        await pumpEventQueue();
        response.complete(const Ok(null));
      },
      verify: (_) {
        verify(
          () => repository.reauthenticate(
            SignInMethod.password,
            password: 'secret1',
          ),
        ).called(1);
        verifyNever(() => repository.unlink(any()));
        verifyNever(repository.linkApple);
      },
    );

    blocTest<SignInMethodBloc, SignInMethodState>(
      'PRF-19.1: a change request while one runs starts nothing',
      build: build,
      act: (bloc) async {
        await pumpEventQueue();
        bloc
          ..add(
            const SignInMethodPasswordChangeRequested(
              currentPassword: 'secret1',
              password: 'new111',
              confirmation: 'new111',
            ),
          )
          ..add(
            const SignInMethodEmailChangeRequested(
              currentPassword: 'secret1',
              email: 'new@example.com',
              languageCode: 'en',
            ),
          );
        await pumpEventQueue();
        response.complete(
          const Err(Failure.auth(AuthFailureReason.invalidCredentials)),
        );
      },
      verify: (_) {
        verify(
          () => repository.reauthenticate(
            SignInMethod.password,
            password: 'secret1',
          ),
        ).called(1);
        verifyNever(
          () => repository.sendEmailChangeLink(
            newEmail: any(named: 'newEmail'),
            languageCode: any(named: 'languageCode'),
          ),
        );
      },
    );
  });

  test('OBS-7.1: the events do not show a password', () {
    for (final event in <Object>[
      const SignInMethodLinkRequested(
        offeredProviders: offered,
        method: SignInMethod.google,
        password: 'secret1',
      ),
      const SignInMethodPasswordAddRequested(
        offeredProviders: offered,
        password: 'secret1',
        confirmation: 'secret1',
      ),
      const SignInMethodUnlinkRequested(
        method: SignInMethod.password,
        password: 'secret1',
      ),
      const SignInMethodPasswordChangeRequested(
        currentPassword: 'secret1',
        password: 'secret1',
        confirmation: 'secret1',
      ),
      const SignInMethodEmailChangeRequested(
        currentPassword: 'secret1',
        email: 'new@example.com',
        languageCode: 'en',
      ),
    ]) {
      expect(event.toString(), isNot(contains('secret1')));
    }
  });
}
