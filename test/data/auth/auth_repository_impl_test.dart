import 'package:firebase_auth/firebase_auth.dart' hide User;
import 'package:flutter/services.dart';
import 'package:flutter_starter/data/auth/auth_repository_impl.dart';
import 'package:flutter_starter/data/auth/data_source/auth_apple_data_source.dart';
import 'package:flutter_starter/data/auth/data_source/auth_firebase_data_source.dart';
import 'package:flutter_starter/data/auth/data_source/auth_google_data_source.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/apple_credential_state.dart';
import 'package:flutter_starter/domain/entity/provider_sign_in.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:mocktail/mocktail.dart';
import 'package:talker/talker.dart';

import '../../helper/mock.dart';

void main() {
  const email = 'user@example.com';
  const password = 'secret1';
  const expectedUser = User(id: 'user-1', email: email);

  late MockFirebaseAuth auth;
  late MockFirebaseUser user;
  late MockGoogleSignIn google;
  late Talker talker;
  late AuthRepositoryImpl repository;

  /// Signs [user] in, with the Firebase provider ids [providerIds].
  void signedInWith(List<String> providerIds) {
    final infos = <UserInfo>[];
    for (final id in providerIds) {
      final info = MockUserInfo();
      when(() => info.providerId).thenReturn(id);
      infos.add(info);
    }
    when(() => user.providerData).thenReturn(infos);
    when(() => auth.currentUser).thenReturn(user);
  }

  /// A Google account chooser that returns [idToken].
  void googleReturns(String? idToken) {
    final account = MockGoogleSignInAccount();
    when(() => account.authentication)
        .thenReturn(GoogleSignInAuthentication(idToken: idToken));
    when(google.authenticate).thenAnswer((_) async => account);
  }

  MockUserCredential credentialFor({required bool isNewUser}) {
    final credential = MockUserCredential();
    final info = MockAdditionalUserInfo();
    when(() => info.isNewUser).thenReturn(isNewUser);
    when(() => credential.user).thenReturn(user);
    when(() => credential.additionalUserInfo).thenReturn(info);
    return credential;
  }

  Matcher failsWith(AuthFailureReason reason) => isA<Err<dynamic>>().having(
    (error) => error.failure,
    'failure',
    Failure.auth(reason),
  );

  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(registerFallbackValues);

  setUp(() {
    auth = MockFirebaseAuth();
    user = MockFirebaseUser();
    when(() => user.uid).thenReturn(expectedUser.id);
    when(() => user.email).thenReturn(email);
    when(() => user.providerData).thenReturn([]);
    when(() => user.emailVerified).thenReturn(false);
    when(() => auth.setLanguageCode(any())).thenAnswer((_) async {});
    google = MockGoogleSignIn();
    when(() => google.initialize()).thenAnswer((_) async {});
    talker = Talker(settings: TalkerSettings(useConsoleLogs: false));
    // The real data sources over mocked SDKs: these tests cover the
    // translation of SDK errors into failures end to end.
    repository = AuthRepositoryImpl(
      AuthFirebaseDataSource(auth),
      AuthGoogleDataSource(google),
      AuthAppleDataSource(),
      talker,
    );
  });

  group('appleCredentialState', () {
    const channel = MethodChannel('flutter_starter/apple_credential');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    String? askedUserId;

    /// A session started with [signInProvider] whose `apple.com` entry has
    /// the uid `apple-1`.
    void sessionStartedWith(String signInProvider) {
      final apple = MockUserInfo();
      when(() => apple.providerId).thenReturn('apple.com');
      when(() => apple.uid).thenReturn('apple-1');
      final password = MockUserInfo();
      when(() => password.providerId).thenReturn('password');
      when(() => user.providerData).thenReturn([password, apple]);
      final token = MockIdTokenResult();
      when(() => token.signInProvider).thenReturn(signInProvider);
      when(user.getIdTokenResult).thenAnswer((_) async => token);
      when(() => auth.currentUser).thenReturn(user);
    }

    void channelAnswers(Object? Function() answer) {
      messenger.setMockMethodCallHandler(channel, (call) async {
        askedUserId = (call.arguments as Map)['userId'] as String?;
        return answer();
      });
    }

    setUp(() => askedUserId = null);

    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    test('AUTH-21.1: asks Apple with the uid of the apple.com entry', () async {
      sessionStartedWith('apple.com');
      channelAnswers(() => 'revoked');

      final result = await repository.appleCredentialState();

      expect(askedUserId, 'apple-1');
      expect(
        result,
        isA<Ok<AppleCredentialState?>>().having(
          (ok) => ok.value,
          'value',
          AppleCredentialState.revoked,
        ),
      );
    });

    test('AUTH-21.4: a guest is not checked', () async {
      when(() => auth.currentUser).thenReturn(null);
      channelAnswers(() => 'revoked');

      final result = await repository.appleCredentialState();

      expect(askedUserId, isNull);
      expect(
        result,
        isA<Ok<AppleCredentialState?>>().having(
          (ok) => ok.value,
          'value',
          null,
        ),
      );
    });

    test('AUTH-21.4: a session started with another method is not checked even '
        'when the account has Apple', () async {
      sessionStartedWith('password');
      channelAnswers(() => 'notFound');

      final result = await repository.appleCredentialState();

      expect(askedUserId, isNull);
      expect(
        result,
        isA<Ok<AppleCredentialState?>>().having(
          (ok) => ok.value,
          'value',
          null,
        ),
      );
    });

    test('AUTH-23.2: transferred is logged', () async {
      sessionStartedWith('apple.com');
      channelAnswers(() => 'transferred');

      final result = await repository.appleCredentialState();

      expect(
        result,
        isA<Ok<AppleCredentialState?>>().having(
          (ok) => ok.value,
          'value',
          AppleCredentialState.transferred,
        ),
      );
      expect(
        talker.history.map((entry) => entry.message),
        contains(contains('transferred')),
      );
    });

    test('AUTH-23.3: a channel error fails as unknown and is logged', () async {
      sessionStartedWith('apple.com');
      channelAnswers(
        () => throw PlatformException(code: 'AKAuthenticationError -7003'),
      );

      final result = await repository.appleCredentialState();

      expect(result, failsWith(AuthFailureReason.unknown));
      expect(talker.history, isNotEmpty);
    });

    test('AUTH-23.3: an unknown state fails as unknown', () async {
      sessionStartedWith('apple.com');
      channelAnswers(() => 'unknown');

      final result = await repository.appleCredentialState();

      expect(result, failsWith(AuthFailureReason.unknown));
    });

    test('AUTH-21.1: no check after the app revokes its own Apple token, until '
        'the next Apple sign-in', () async {
      sessionStartedWith('apple.com');
      channelAnswers(() => 'revoked');
      final reauthentication = MockUserCredential();
      final info = MockAdditionalUserInfo();
      when(() => info.authorizationCode).thenReturn('apple-code');
      when(() => reauthentication.additionalUserInfo).thenReturn(info);
      when(() => user.reauthenticateWithProvider(any()))
          .thenAnswer((_) async => reauthentication);
      when(() => auth.revokeTokenWithAuthorizationCode('apple-code'))
          .thenAnswer((_) async {});
      final signIn = credentialFor(isNewUser: false);
      when(() => auth.signInWithProvider(any()))
          .thenAnswer((_) async => signIn);

      await repository.reauthenticate(
        SignInMethod.apple,
        revokeAppleToken: true,
      );
      final duringDeletion = await repository.appleCredentialState();

      expect(askedUserId, isNull);
      expect(
        duringDeletion,
        isA<Ok<AppleCredentialState?>>().having(
          (ok) => ok.value,
          'value',
          null,
        ),
      );

      await repository.signInWithApple();
      final afterSignIn = await repository.appleCredentialState();

      expect(askedUserId, 'apple-1');
      expect(
        afterSignIn,
        isA<Ok<AppleCredentialState?>>().having(
          (ok) => ok.value,
          'value',
          AppleCredentialState.revoked,
        ),
      );
    });

    test('a check whose answer arrives after the app revoked '
        'its own Apple token keeps the session', () async {
      sessionStartedWith('apple.com');
      final reauthentication = MockUserCredential();
      final info = MockAdditionalUserInfo();
      when(() => info.authorizationCode).thenReturn('apple-code');
      when(() => reauthentication.additionalUserInfo).thenReturn(info);
      when(() => user.reauthenticateWithProvider(any()))
          .thenAnswer((_) async => reauthentication);
      when(() => auth.revokeTokenWithAuthorizationCode('apple-code'))
          .thenAnswer((_) async {});
      // The deletion revokes the token while Apple answers the check.
      channelAnswers(() async {
        await repository.reauthenticate(
          SignInMethod.apple,
          revokeAppleToken: true,
        );
        return 'revoked';
      });

      final result = await repository.appleCredentialState();

      expect(askedUserId, 'apple-1');
      expect(
        result,
        isA<Ok<AppleCredentialState?>>().having(
          (ok) => ok.value,
          'value',
          null,
        ),
      );
    });

    test('an answer for an Apple user whose session ended while Apple '
        'answered does not count for the next session', () async {
      sessionStartedWith('apple.com');
      // Another Apple user signs in while Apple answers about apple-1.
      channelAnswers(() {
        final other = MockUserInfo();
        when(() => other.providerId).thenReturn('apple.com');
        when(() => other.uid).thenReturn('apple-2');
        when(() => user.providerData).thenReturn([other]);
        return 'revoked';
      });

      final result = await repository.appleCredentialState();

      expect(askedUserId, 'apple-1');
      expect(
        result,
        isA<Ok<AppleCredentialState?>>().having(
          (ok) => ok.value,
          'value',
          null,
        ),
      );
    });

    test('a revocation stream error is logged, not emitted', () async {
      const revocations = EventChannel(
        'flutter_starter/apple_credential_revoked',
      );
      messenger.setMockStreamHandler(
        revocations,
        MockStreamHandler.inline(
          onListen: (_, events) {
            events
              ..error(code: 'boom')
              ..success(true)
              ..endOfStream();
          },
        ),
      );
      addTearDown(() => messenger.setMockStreamHandler(revocations, null));

      expect(await repository.appleCredentialRevocations().length, 1);
      expect(talker.history, isNotEmpty);
    });
  });

  test('PRF-16.3, PRF-18.1: authStateChanges follows userChanges, which also emits on a '
      'link or unlink', () {
    when(auth.userChanges).thenAnswer((_) => Stream.fromIterable([user, null]));

    expect(repository.authStateChanges(), emitsInOrder([expectedUser, null]));
  });

  group('signIn', () {
    test('returns the signed-in user', () async {
      final credential = MockUserCredential();
      when(() => credential.user).thenReturn(user);
      when(
        () => auth.signInWithEmailAndPassword(email: email, password: password),
      ).thenAnswer((_) async => credential);

      final result = await repository.signIn(email: email, password: password);

      expect(
        result,
        isA<Ok<User>>().having((ok) => ok.value, 'value', expectedUser),
      );
    });

    test('AUTH-5.1: maps the Firebase error code', () async {
      when(
        () => auth.signInWithEmailAndPassword(email: email, password: password),
      ).thenThrow(FirebaseAuthException(code: 'invalid-credential'));

      expect(
        await repository.signIn(email: email, password: password),
        failsWith(AuthFailureReason.invalidCredentials),
      );
      expect(talker.history, isEmpty);
    });

    test(
      'AUTH-5.3: a password policy failure is returned and not logged',
      () async {
        when(
          () =>
              auth.signInWithEmailAndPassword(email: email, password: password),
        ).thenThrow(
          FirebaseAuthException(code: 'password-does-not-meet-requirements'),
        );

        expect(
          await repository.signIn(email: email, password: password),
          failsWith(AuthFailureReason.passwordDoesNotMeetRequirements),
        );
        expect(talker.history, isEmpty);
      },
    );

    test('logs an unknown Firebase error code', () async {
      when(
        () => auth.signInWithEmailAndPassword(email: email, password: password),
      ).thenThrow(FirebaseAuthException(code: 'something-new'));

      expect(
        await repository.signIn(email: email, password: password),
        failsWith(AuthFailureReason.unknown),
      );
      expect(talker.history, hasLength(1));
    });

    test('never throws on other exceptions', () async {
      when(
        () => auth.signInWithEmailAndPassword(email: email, password: password),
      ).thenThrow(StateError('boom'));

      expect(
        await repository.signIn(email: email, password: password),
        failsWith(AuthFailureReason.unknown),
      );
      expect(talker.history, hasLength(1));
    });
  });

  group('signUp', () {
    setUp(() {
      final credential = MockUserCredential();
      when(() => credential.user).thenReturn(user);
      when(
        () => auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        ),
      ).thenAnswer((_) async => credential);
      when(() => auth.currentUser).thenReturn(user);
      when(user.sendEmailVerification).thenAnswer((_) async {});
    });

    test('returns the created user', () async {
      final result = await repository.signUp(
        email: email,
        password: password,
        languageCode: 'en',
      );

      expect(
        result,
        isA<Ok<User>>().having((ok) => ok.value, 'value', expectedUser),
      );
    });

    test('AUTH-13.1: sign-up sends the verification email in the '
        'given language', () async {
      await repository.signUp(
        email: email,
        password: password,
        languageCode: 'uk',
      );

      verifyInOrder([
        () => auth.setLanguageCode('uk'),
        user.sendEmailVerification,
      ]);
    });

    test('AUTH-13.2: a failed send still signs up and is logged', () async {
      when(user.sendEmailVerification)
          .thenThrow(FirebaseAuthException(code: 'network-request-failed'));

      final result = await repository.signUp(
        email: email,
        password: password,
        languageCode: 'en',
      );

      expect(
        result,
        isA<Ok<User>>().having((ok) => ok.value, 'value', expectedUser),
      );
      expect(talker.history, hasLength(1));
    });

    test('maps an email already in use and sends no email', () async {
      when(
        () => auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        ),
      ).thenThrow(FirebaseAuthException(code: 'email-already-in-use'));

      expect(
        await repository.signUp(
          email: email,
          password: password,
          languageCode: 'en',
        ),
        failsWith(AuthFailureReason.emailAlreadyInUse),
      );
      verifyNever(user.sendEmailVerification);
    });
  });

  group('sendEmailVerification', () {
    setUp(() => when(() => auth.currentUser).thenReturn(user));

    test('AUTH-14.2: sets the language, then sends the email', () async {
      when(user.sendEmailVerification).thenAnswer((_) async {});

      expect(
        await repository.sendEmailVerification(languageCode: 'en'),
        isA<Ok<void>>(),
      );
      verifyInOrder([
        () => auth.setLanguageCode('en'),
        user.sendEmailVerification,
      ]);
    });

    test('PRF-12.2: maps too many requests', () async {
      when(user.sendEmailVerification)
          .thenThrow(FirebaseAuthException(code: 'too-many-requests'));

      expect(
        await repository.sendEmailVerification(languageCode: 'en'),
        failsWith(AuthFailureReason.tooManyRequests),
      );
    });
  });

  group('reloadUser', () {
    setUp(() => when(() => auth.currentUser).thenReturn(user));

    test('PRF-13.1: returns the user read again from Firebase', () async {
      when(user.reload).thenAnswer((_) async {
        when(() => user.emailVerified).thenReturn(true);
      });

      expect(
        await repository.reloadUser(),
        isA<Ok<User>>().having(
          (ok) => ok.value,
          'value',
          expectedUser.copyWith(isEmailVerified: true),
        ),
      );
    });

    test('maps a network error', () async {
      when(user.reload)
          .thenThrow(FirebaseAuthException(code: 'network-request-failed'));

      expect(
        await repository.reloadUser(),
        isA<Err<User>>().having(
          (error) => error.failure,
          'failure',
          const Failure.network(),
        ),
      );
    });
  });

  group('sendPasswordReset', () {
    test('AUTH-14.1: sets the language, then sends the email', () async {
      when(() => auth.sendPasswordResetEmail(email: email))
          .thenAnswer((_) async {});

      expect(
        await repository.sendPasswordReset(email: email, languageCode: 'uk'),
        isA<Ok<void>>(),
      );
      verifyInOrder([
        () => auth.setLanguageCode('uk'),
        () => auth.sendPasswordResetEmail(email: email),
      ]);
    });

    test('AUTH-7.1: does not reveal that the address is unknown', () async {
      when(() => auth.sendPasswordResetEmail(email: email))
          .thenThrow(FirebaseAuthException(code: 'user-not-found'));

      expect(
        await repository.sendPasswordReset(email: email, languageCode: 'en'),
        isA<Ok<void>>(),
      );
    });

    test('maps other errors', () async {
      when(() => auth.sendPasswordResetEmail(email: email))
          .thenThrow(FirebaseAuthException(code: 'too-many-requests'));

      expect(
        await repository.sendPasswordReset(email: email, languageCode: 'en'),
        failsWith(AuthFailureReason.tooManyRequests),
      );
    });

    test(
      'AUTH-5.1: a network error is a NetworkFailure and is not logged',
      () async {
        when(() => auth.sendPasswordResetEmail(email: email))
            .thenThrow(FirebaseAuthException(code: 'network-request-failed'));

        expect(
          await repository.sendPasswordReset(email: email, languageCode: 'en'),
          isA<Err<void>>().having(
            (error) => error.failure,
            'failure',
            const Failure.network(),
          ),
        );
        expect(talker.history, isEmpty);
      },
    );
  });

  test('authStateChanges maps the sign-in methods', () {
    signedInWith(['password', 'google.com', 'apple.com', 'phone']);
    when(auth.userChanges).thenAnswer((_) => Stream.value(user));

    expect(
      repository.authStateChanges(),
      emits(
        expectedUser.copyWith(
          signInMethods: {
            SignInMethod.password,
            SignInMethod.google,
            SignInMethod.apple,
          },
        ),
      ),
    );
  });

  group('signInWithGoogle', () {
    test('AUTH-10.1: Google sign-in exchanges the ID token', () async {
      googleReturns('google-id-token');
      when(() => auth.signInWithCredential(any()))
          .thenAnswer((_) async => credentialFor(isNewUser: true));

      final result = await repository.signInWithGoogle();

      expect(
        result,
        isA<Ok<ProviderSignIn>>().having(
          (ok) => ok.value,
          'value',
          const ProviderSignIn(user: expectedUser, isNewUser: true),
        ),
      );
      final credential =
          verify(() => auth.signInWithCredential(captureAny())).captured.single
              as OAuthCredential;
      expect(credential.providerId, 'google.com');
      expect(credential.idToken, 'google-id-token');
    });

    test('AUTH-10.3: a first Google sign-in returns the account Firebase '
        'created for it', () async {
      googleReturns('google-id-token');
      when(() => auth.signInWithCredential(any()))
          .thenAnswer((_) async => credentialFor(isNewUser: true));

      final result = await repository.signInWithGoogle();

      expect(
        result,
        isA<Ok<ProviderSignIn>>().having(
          (ok) => ok.value,
          'value',
          const ProviderSignIn(user: expectedUser, isNewUser: true),
        ),
      );
    });

    test('AUTH-11.1: canceled maps to cancelled and is not logged', () async {
      when(google.authenticate).thenThrow(
        const GoogleSignInException(code: GoogleSignInExceptionCode.canceled),
      );

      expect(
        await repository.signInWithGoogle(),
        failsWith(AuthFailureReason.cancelled),
      );
      verifyNever(() => auth.signInWithCredential(any()));
      expect(talker.history, isEmpty);
    });

    test('logs other Google errors as unknown', () async {
      when(google.authenticate).thenThrow(
        const GoogleSignInException(
          code: GoogleSignInExceptionCode.clientConfigurationError,
        ),
      );

      expect(
        await repository.signInWithGoogle(),
        failsWith(AuthFailureReason.unknown),
      );
      expect(talker.history, hasLength(1));
    });

    test('AUTH-5.1: an email with another method maps to its reason', () async {
      googleReturns('google-id-token');
      when(() => auth.signInWithCredential(any())).thenThrow(
        FirebaseAuthException(code: 'account-exists-with-different-credential'),
      );

      expect(
        await repository.signInWithGoogle(),
        failsWith(AuthFailureReason.accountExistsWithDifferentCredential),
      );
    });

    test('initializes GoogleSignIn once, on the first use', () async {
      googleReturns('google-id-token');
      when(() => auth.signInWithCredential(any()))
          .thenAnswer((_) async => credentialFor(isNewUser: false));
      verifyNever(() => google.initialize());

      await repository.signInWithGoogle();
      await repository.signInWithGoogle();

      verify(() => google.initialize()).called(1);
    });

    test(
      'an account without an ID token fails as unknown and is logged',
      () async {
        googleReturns(null);

        expect(
          await repository.signInWithGoogle(),
          failsWith(AuthFailureReason.unknown),
        );
        verifyNever(() => auth.signInWithCredential(any()));
        expect(talker.history, hasLength(1));
      },
    );

    test('a failed initialization is tried again on the next use', () async {
      googleReturns('google-id-token');
      when(() => auth.signInWithCredential(any()))
          .thenAnswer((_) async => credentialFor(isNewUser: false));
      // Asynchronous, as GoogleSignIn.initialize fails.
      when(() => google.initialize()).thenAnswer(
        (_) async => throw const GoogleSignInException(
          code: GoogleSignInExceptionCode.unknownError,
        ),
      );

      expect(
        await repository.signInWithGoogle(),
        failsWith(AuthFailureReason.unknown),
      );

      when(() => google.initialize()).thenAnswer((_) async {});
      expect(await repository.signInWithGoogle(), isA<Ok<ProviderSignIn>>());
      verify(() => google.initialize()).called(2);
    });
  });

  test('AUTH-10.2: Apple sign-in uses AppleAuthProvider', () async {
    when(() => auth.signInWithProvider(any()))
        .thenAnswer((_) async => credentialFor(isNewUser: false));

    final result = await repository.signInWithApple();

    expect(
      result,
      isA<Ok<ProviderSignIn>>().having(
        (ok) => ok.value,
        'value',
        const ProviderSignIn(user: expectedUser, isNewUser: false),
      ),
    );
    verify(() => auth.signInWithProvider(any(that: isA<AppleAuthProvider>())))
        .called(1);
  });

  test('AUTH-10.3: a first Apple sign-in returns the account Firebase '
      'created for it', () async {
    when(() => auth.signInWithProvider(any()))
        .thenAnswer((_) async => credentialFor(isNewUser: true));

    final result = await repository.signInWithApple();

    expect(
      result,
      isA<Ok<ProviderSignIn>>().having(
        (ok) => ok.value,
        'value',
        const ProviderSignIn(user: expectedUser, isNewUser: true),
      ),
    );
  });

  test('AUTH-11.1: a closed Apple dialog maps to cancelled', () async {
    when(() => auth.signInWithProvider(any()))
        .thenThrow(FirebaseAuthException(code: 'canceled'));

    expect(
      await repository.signInWithApple(),
      failsWith(AuthFailureReason.cancelled),
    );
  });

  group('signOut', () {
    setUp(() => when(auth.signOut).thenAnswer((_) async {}));

    test('signs out of Firebase', () async {
      expect(await repository.signOut(), isA<Ok<void>>());
      verify(auth.signOut).called(1);
    });

    test('AUTH-12.1: sign-out of a Google user signs out of Google', () async {
      signedInWith(['google.com']);
      when(google.signOut).thenAnswer((_) async {});

      expect(await repository.signOut(), isA<Ok<void>>());
      verifyInOrder([auth.signOut, google.signOut]);
    });

    test('sign-out without Google leaves GoogleSignIn alone', () async {
      signedInWith(['password']);

      expect(await repository.signOut(), isA<Ok<void>>());
      verifyNever(() => google.initialize());
      verifyNever(google.signOut);
    });

    test('a failed Google sign-out is logged, not returned', () async {
      signedInWith(['google.com']);
      when(google.signOut).thenThrow(
        const GoogleSignInException(
          code: GoogleSignInExceptionCode.unknownError,
        ),
      );

      expect(await repository.signOut(), isA<Ok<void>>());
      expect(talker.history, hasLength(1));
    });
  });

  group('reauthenticate with Google', () {
    test('re-authenticates with a new ID token', () async {
      signedInWith(['google.com']);
      googleReturns('google-id-token');
      when(() => user.reauthenticateWithCredential(any()))
          .thenAnswer((_) async => MockUserCredential());

      expect(
        await repository.reauthenticate(SignInMethod.google),
        isA<Ok<void>>(),
      );
      final credential =
          verify(() => user.reauthenticateWithCredential(captureAny()))
                  .captured
                  .single
              as OAuthCredential;
      expect(credential.idToken, 'google-id-token');
    });

    test('PRF-7.2: another Google account maps to userMismatch', () async {
      signedInWith(['google.com']);
      googleReturns('google-id-token');
      when(() => user.reauthenticateWithCredential(any()))
          .thenThrow(FirebaseAuthException(code: 'user-mismatch'));

      expect(
        await repository.reauthenticate(SignInMethod.google),
        failsWith(AuthFailureReason.userMismatch),
      );
    });
  });

  group('reauthenticate with Apple', () {
    void appleReturnsCode() {
      final credential = MockUserCredential();
      final info = MockAdditionalUserInfo();
      when(() => info.authorizationCode).thenReturn('apple-code');
      when(() => credential.additionalUserInfo).thenReturn(info);
      when(() => user.reauthenticateWithProvider(any()))
          .thenAnswer((_) async => credential);
      when(() => auth.revokeTokenWithAuthorizationCode('apple-code'))
          .thenAnswer((_) async {});
    }

    test(
      'PRF-10.1, PRF-18.4: re-authenticates, then revokes the Apple token',
      () async {
        signedInWith(['password', 'apple.com']);
        appleReturnsCode();

        expect(
          await repository.reauthenticate(
            SignInMethod.apple,
            revokeAppleToken: true,
          ),
          isA<Ok<void>>(),
        );
        verifyInOrder([
          () => user.reauthenticateWithProvider(
            any(that: isA<AppleAuthProvider>()),
          ),
          () => auth.revokeTokenWithAuthorizationCode('apple-code'),
        ]);
        verifyNever(google.authenticate);
      },
    );

    test('without revokeAppleToken the Apple token stays', () async {
      signedInWith(['apple.com']);
      appleReturnsCode();

      expect(
        await repository.reauthenticate(SignInMethod.apple),
        isA<Ok<void>>(),
      );
      verifyNever(() => auth.revokeTokenWithAuthorizationCode(any()));
    });
  });

  group('pending sign-in', () {
    FirebaseAuthException collision({String? email = email}) =>
        FirebaseAuthException(
          code: 'account-exists-with-different-credential',
          email: email,
        );

    setUp(() {
      googleReturns('google-id-token');
      when(() => user.linkWithCredential(any()))
          .thenAnswer((_) async => MockUserCredential());
    });

    test('AUTH-17.2: a Google collision is linked after the next sign-in, '
        'with the Google ID token', () async {
      when(() => auth.signInWithCredential(any())).thenThrow(collision());
      await repository.signInWithGoogle();
      signedInWith(['password']);

      final result = await repository.linkPendingSignIn();

      expect(
        result,
        isA<Ok<SignInMethod?>>().having(
          (ok) => ok.value,
          'value',
          SignInMethod.google,
        ),
      );
      final credential =
          verify(() => user.linkWithCredential(captureAny())).captured.single
              as OAuthCredential;
      expect(credential.idToken, 'google-id-token');
    });

    test('AUTH-17.2: an Apple collision links the credential Firebase sent '
        'back', () async {
      final appleCredential = OAuthProvider('apple.com')
          .credential(idToken: 'apple-id-token');
      when(() => auth.signInWithProvider(any())).thenThrow(
        FirebaseAuthException(
          code: 'account-exists-with-different-credential',
          email: email,
          credential: appleCredential,
        ),
      );
      await repository.signInWithApple();
      signedInWith(['password']);

      final result = await repository.linkPendingSignIn();

      expect(
        result,
        isA<Ok<SignInMethod?>>().having(
          (ok) => ok.value,
          'value',
          SignInMethod.apple,
        ),
      );
      verify(() => user.linkWithCredential(appleCredential)).called(1);
    });

    test('AUTH-17.2: the pending sign-in is linked once', () async {
      when(() => auth.signInWithCredential(any())).thenThrow(collision());
      await repository.signInWithGoogle();
      signedInWith(['password']);
      await repository.linkPendingSignIn();

      final second = await repository.linkPendingSignIn();

      expect(
        second,
        isA<Ok<SignInMethod?>>().having((ok) => ok.value, 'value', isNull),
      );
      verify(() => user.linkWithCredential(any())).called(1);
    });

    test('AUTH-18.1: a dropped pending sign-in is not linked', () async {
      when(() => auth.signInWithCredential(any())).thenThrow(collision());
      await repository.signInWithGoogle();
      await repository.dropPendingSignIn();
      signedInWith(['password']);

      final result = await repository.linkPendingSignIn();

      expect(
        result,
        isA<Ok<SignInMethod?>>().having((ok) => ok.value, 'value', isNull),
      );
      verifyNever(() => user.linkWithCredential(any()));
    });

    test(
      'AUTH-18.2: an account with another email gets nothing linked',
      () async {
        when(() => auth.signInWithCredential(any()))
            .thenThrow(collision(email: 'other@example.com'));
        await repository.signInWithGoogle();
        signedInWith(['password']);

        final result = await repository.linkPendingSignIn();

        expect(
          result,
          isA<Ok<SignInMethod?>>().having((ok) => ok.value, 'value', isNull),
        );
        verifyNever(() => user.linkWithCredential(any()));
      },
    );

    test('AUTH-17.2: the email is compared without case', () async {
      when(() => auth.signInWithCredential(any()))
          .thenThrow(collision(email: 'User@Example.com'));
      await repository.signInWithGoogle();
      signedInWith(['password']);

      await repository.linkPendingSignIn();

      verify(() => user.linkWithCredential(any())).called(1);
    });

    test('AUTH-18.2: a collision without an email keeps nothing', () async {
      when(() => auth.signInWithCredential(any()))
          .thenThrow(collision(email: null));
      await repository.signInWithGoogle();
      signedInWith(['password']);

      await repository.linkPendingSignIn();

      verifyNever(() => user.linkWithCredential(any()));
    });

    test('AUTH-18.3: a failed link returns its failure', () async {
      when(() => auth.signInWithCredential(any())).thenThrow(collision());
      await repository.signInWithGoogle();
      signedInWith(['password']);
      when(() => user.linkWithCredential(any()))
          .thenThrow(FirebaseAuthException(code: 'network-request-failed'));

      expect(
        await repository.linkPendingSignIn(),
        isA<Err<SignInMethod?>>().having(
          (e) => e.failure,
          'failure',
          const Failure.network(),
        ),
      );
    });
  });

  group('linking', () {
    setUp(() => signedInWith(['password']));

    test('PRF-16.3: links Google with a new ID token', () async {
      googleReturns('google-id-token');
      when(() => user.linkWithCredential(any()))
          .thenAnswer((_) async => MockUserCredential());

      expect(await repository.linkGoogle(), isA<Ok<void>>());
      final credential =
          verify(() => user.linkWithCredential(captureAny())).captured.single
              as OAuthCredential;
      expect(credential.idToken, 'google-id-token');
    });

    test('PRF-16.3: links Apple with AppleAuthProvider', () async {
      when(() => user.linkWithProvider(any()))
          .thenAnswer((_) async => MockUserCredential());

      expect(await repository.linkApple(), isA<Ok<void>>());
      verify(() => user.linkWithProvider(any(that: isA<AppleAuthProvider>())))
          .called(1);
    });

    test(
      'AUTH-5.4: a provider account of another user maps to its reason',
      () async {
        googleReturns('google-id-token');
        when(
          () => user.linkWithCredential(any()),
        ).thenThrow(FirebaseAuthException(code: 'credential-already-in-use'));

        expect(
          await repository.linkGoogle(),
          failsWith(AuthFailureReason.credentialAlreadyInUse),
        );
      },
    );

    test('PRF-17.1: adds the password for the user email', () async {
      when(() => user.linkWithCredential(any()))
          .thenAnswer((_) async => MockUserCredential());

      expect(await repository.addPassword(password: password), isA<Ok<void>>());
      final credential =
          verify(() => user.linkWithCredential(captureAny())).captured.single
              as EmailAuthCredential;
      expect(credential.email, email);
      expect(credential.password, password);
    });
  });

  group('unlink', () {
    setUp(() {
      signedInWith(['password', 'google.com', 'apple.com']);
      when(() => user.unlink(any())).thenAnswer((_) async => user);
    });

    test('PRF-18.1: removes the Firebase provider of the method', () async {
      expect(await repository.unlink(SignInMethod.apple), isA<Ok<void>>());
      verify(() => user.unlink('apple.com')).called(1);
      verifyNever(google.disconnect);
    });

    test('PRF-18.5: unlinking Google disconnects Google', () async {
      when(google.disconnect).thenAnswer((_) async {});

      expect(await repository.unlink(SignInMethod.google), isA<Ok<void>>());
      verifyInOrder([() => user.unlink('google.com'), google.disconnect]);
    });

    test('PRF-18.1: a failed disconnect still unlinks', () async {
      when(google.disconnect).thenThrow(
        const GoogleSignInException(
          code: GoogleSignInExceptionCode.unknownError,
        ),
      );

      expect(await repository.unlink(SignInMethod.google), isA<Ok<void>>());
      expect(talker.history, hasLength(1));
    });

    test(
      'PRF-18.1: unlinking the password removes the password provider',
      () async {
        expect(await repository.unlink(SignInMethod.password), isA<Ok<void>>());
        verify(() => user.unlink('password')).called(1);
      },
    );
  });

  group('reauthenticate with the password', () {
    test('uses the email of the current user', () async {
      when(() => auth.currentUser).thenReturn(user);
      when(() => user.reauthenticateWithCredential(any()))
          .thenAnswer((_) async => MockUserCredential());

      expect(
        await repository.reauthenticate(
          SignInMethod.password,
          password: password,
        ),
        isA<Ok<void>>(),
      );
      final credential =
          verify(() => user.reauthenticateWithCredential(captureAny()))
                  .captured
                  .single
              as EmailAuthCredential;
      expect(credential.email, email);
      expect(credential.password, password);
    });

    test('maps a wrong password', () async {
      when(() => auth.currentUser).thenReturn(user);
      when(() => user.reauthenticateWithCredential(any()))
          .thenThrow(FirebaseAuthException(code: 'invalid-credential'));

      expect(
        await repository.reauthenticate(
          SignInMethod.password,
          password: password,
        ),
        failsWith(AuthFailureReason.invalidCredentials),
      );
    });

    test('fails without a signed-in user', () async {
      when(() => auth.currentUser).thenReturn(null);

      expect(
        await repository.reauthenticate(
          SignInMethod.password,
          password: password,
        ),
        failsWith(AuthFailureReason.unknown),
      );
    });

    test(
      'the password method without a password fails and is logged',
      () async {
        expect(
          await repository.reauthenticate(SignInMethod.password),
          failsWith(AuthFailureReason.unknown),
        );
        verifyNever(() => user.reauthenticateWithCredential(any()));
        expect(talker.history, hasLength(1));
      },
    );
  });

  group('deleteAccount', () {
    test('deletes the current user', () async {
      when(() => auth.currentUser).thenReturn(user);
      when(user.delete).thenAnswer((_) async {});

      expect(await repository.deleteAccount(), isA<Ok<void>>());
      verify(user.delete).called(1);
    });

    test('maps a required recent login', () async {
      when(() => auth.currentUser).thenReturn(user);
      when(user.delete)
          .thenThrow(FirebaseAuthException(code: 'requires-recent-login'));

      expect(
        await repository.deleteAccount(),
        failsWith(AuthFailureReason.requiresRecentLogin),
      );
    });

    test('PRF-10.4: deleting a Google account disconnects Google', () async {
      signedInWith(['google.com']);
      when(user.delete).thenAnswer((_) async {});
      when(google.disconnect).thenAnswer((_) async {});

      expect(await repository.deleteAccount(), isA<Ok<void>>());
      verifyInOrder([user.delete, google.disconnect]);
    });

    test('PRF-10.5: a failed disconnect still succeeds', () async {
      signedInWith(['google.com']);
      when(user.delete).thenAnswer((_) async {});
      when(google.disconnect).thenThrow(
        const GoogleSignInException(
          code: GoogleSignInExceptionCode.unknownError,
        ),
      );

      expect(await repository.deleteAccount(), isA<Ok<void>>());
      expect(talker.history, hasLength(1));
    });

    test('an account without Google does not touch GoogleSignIn', () async {
      signedInWith(['password']);
      when(user.delete).thenAnswer((_) async {});

      expect(await repository.deleteAccount(), isA<Ok<void>>());
      verifyNever(() => google.initialize());
    });
  });

  group('changePassword', () {
    setUp(() => when(() => auth.currentUser).thenReturn(user));

    test('PRF-21.1: sets the new password', () async {
      when(() => user.updatePassword('new111')).thenAnswer((_) async {});

      expect(
        await repository.changePassword(password: 'new111'),
        isA<Ok<void>>(),
      );
      verify(() => user.updatePassword('new111')).called(1);
    });

    test('PRF-24.3: maps the password policy', () async {
      when(() => user.updatePassword('new111')).thenThrow(
        FirebaseAuthException(code: 'password-does-not-meet-requirements'),
      );

      expect(
        await repository.changePassword(password: 'new111'),
        failsWith(AuthFailureReason.passwordDoesNotMeetRequirements),
      );
    });
  });

  group('sendEmailChangeLink', () {
    setUp(() => when(() => auth.currentUser).thenReturn(user));

    test(
      'PRF-22.1, AUTH-14.3: sets the language, then sends the link',
      () async {
        when(() => user.verifyBeforeUpdateEmail('new@example.com'))
            .thenAnswer((_) async {});

        expect(
          await repository.sendEmailChangeLink(
            newEmail: 'new@example.com',
            languageCode: 'uk',
          ),
          isA<Ok<void>>(),
        );
        verifyInOrder([
          () => auth.setLanguageCode('uk'),
          () => user.verifyBeforeUpdateEmail('new@example.com'),
        ]);
      },
    );

    test('PRF-24.2: maps too many requests', () async {
      when(() => user.verifyBeforeUpdateEmail('new@example.com'))
          .thenThrow(FirebaseAuthException(code: 'too-many-requests'));

      expect(
        await repository.sendEmailChangeLink(
          newEmail: 'new@example.com',
          languageCode: 'en',
        ),
        failsWith(AuthFailureReason.tooManyRequests),
      );
    });
  });
}
