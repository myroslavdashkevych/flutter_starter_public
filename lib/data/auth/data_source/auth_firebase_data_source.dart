import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_starter/data/_shared/data_source/network/token_provider.dart';
import 'package:flutter_starter/data/auth/data_source/auth_firebase_exception.dart';
import 'package:flutter_starter/data/auth/mapper/auth_failure_mapper.dart';
import 'package:injectable/injectable.dart';

/// The only class that calls `FirebaseAuth`. A `FirebaseAuthException` leaves it
/// as an [AuthFirebaseException] with the original stack trace; other errors
/// pass through.
///
/// Also the [TokenProvider] of `backendDio`, registered as such in
/// `auth_firebase_module.dart`.
@lazySingleton
class AuthFirebaseDataSource implements TokenProvider {
  AuthFirebaseDataSource(this._auth);

  final FirebaseAuth _auth;

  /// The Google or Apple sign-in that failed because its email has an
  /// account with another method, waiting to be linked (AUTH-17). In memory
  /// only, never logged: the credential holds a token (doc/spec/security.md,
  /// Tokens).
  ({AuthCredential credential, String email})? _pending;

  /// Set right before the app revokes its own Apple token (account deletion,
  /// unlinking Apple), so the credential check does not sign the user out in
  /// the middle of that action (AUTH-21). Cleared by the next Apple sign-in.
  var _isAppleRevokedByApp = false;

  static const _appleProviderId = 'apple.com';

  /// The signed-in user. The use cases call the members that read it only
  /// while a user is signed in; without one, [_translate] turns the error into
  /// an unknown auth failure.
  User get _signedInUser =>
      _auth.currentUser ??
      (throw FirebaseAuthException(code: 'no-current-user'));

  /// The email of the signed-in user, which a password sign-in needs.
  String get _signedInEmail =>
      _signedInUser.email ?? (throw FirebaseAuthException(code: 'no-email'));

  /// `userChanges`, not `authStateChanges`: it also emits when a method is
  /// linked or unlinked (PRF-15).
  Stream<User?> authStateChanges() => _auth.userChanges();

  User? currentUser() => _auth.currentUser;

  Future<User> signIn({required String email, required String password}) =>
      _translate(() async {
        final credential = await _auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
        return credential.user!;
      });

  Future<User> signUp({required String email, required String password}) =>
      _translate(() async {
        final credential = await _auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        return credential.user!;
      });

  /// Firebase writes its auth emails in the language set last (AUTH-14).
  Future<void> sendEmailVerification({required String languageCode}) =>
      _translate(() async {
        await _auth.setLanguageCode(languageCode);
        await _signedInUser.sendEmailVerification();
      });

  /// No Firebase docs say that the user stream emits after a reload, so the
  /// caller gets the reloaded user here (PRF-13).
  Future<User> reloadUser() => _translate(() async {
    await _signedInUser.reload();
    return _signedInUser;
  });

  /// Signs in with the ID token of a Google account.
  Future<UserCredential> signInWithGoogleIdToken(String idToken) {
    final credential = GoogleAuthProvider.credential(idToken: idToken);
    return _translate(
      () => _keepPendingOnCollision(
        () => _auth.signInWithCredential(credential),
        fallback: credential,
      ),
    );
  }

  /// Signs in with Apple natively, on iOS, the only platform that offers it
  /// (AUTH-9).
  Future<UserCredential> signInWithApple() => _translate(() async {
    final credential = await _keepPendingOnCollision(
      () => _auth.signInWithProvider(AppleAuthProvider()),
    );
    _isAppleRevokedByApp = false;
    return credential;
  });

  /// Links the pending sign-in to the current user when the user's email is
  /// the pending one, so on a shared device it never reaches another
  /// person's account (AUTH-18); returns its provider id, or null when
  /// nothing was linked. The pending sign-in is cleared first, so a failed
  /// link is not tried again.
  Future<String?> linkPending() => _translate(() async {
    final pending = _pending;
    _pending = null;
    final user = _auth.currentUser;
    if (pending == null || user == null) return null;
    if (user.email?.toLowerCase() != pending.email.toLowerCase()) return null;
    await user.linkWithCredential(pending.credential);
    return pending.credential.providerId;
  });

  void dropPending() => _pending = null;

  Future<void> linkWithGoogleIdToken(String idToken) => _translate(() async {
    await _signedInUser.linkWithCredential(
      GoogleAuthProvider.credential(idToken: idToken),
    );
  });

  /// Links Apple: natively on iOS.
  Future<void> linkWithApple() => _translate(() async {
    await _signedInUser.linkWithProvider(AppleAuthProvider());
  });

  /// Adds a password for the current user's email (PRF-17).
  Future<void> addPassword(String password) => _translate(() async {
    await _signedInUser.linkWithCredential(
      EmailAuthProvider.credential(email: _signedInEmail, password: password),
    );
  });

  /// Replaces the password; the SDK keeps this device signed in with the new
  /// tokens (PRF-21).
  Future<void> updatePassword(String password) => _translate(() async {
    await _signedInUser.updatePassword(password);
  });

  /// Sends the link that changes the email to [newEmail]; `updateEmail` no
  /// longer works with email enumeration protection (PRF-22, AUTH-14).
  Future<void> verifyBeforeUpdateEmail({
    required String newEmail,
    required String languageCode,
  }) => _translate(() async {
    await _auth.setLanguageCode(languageCode);
    await _signedInUser.verifyBeforeUpdateEmail(newEmail);
  });

  Future<void> unlink(String providerId) => _translate(() async {
    await _signedInUser.unlink(providerId);
  });

  Future<void> sendPasswordReset({
    required String email,
    required String languageCode,
  }) => _translate(() async {
    await _auth.setLanguageCode(languageCode);
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (error) {
      // The page must not reveal whether the address exists (AUTH-7).
      if (error.code != 'user-not-found') rethrow;
    }
  });

  Future<void> signOut() => _translate(_auth.signOut);

  /// Apple's user identifier when the current session was started with
  /// Apple: the `uid` of the `apple.com` entry, which Firebase sets from the
  /// provider's user id. Null without a session, for a session started with
  /// another method, and after the app revoked its own Apple token (AUTH-21).
  Future<String?> appleSessionUserId() => _translate(() async {
    final user = _auth.currentUser;
    if (user == null || _isAppleRevokedByApp) return null;
    final token = await user.getIdTokenResult();
    if (token.signInProvider != _appleProviderId) return null;
    return user.providerData
        .where((info) => info.providerId == _appleProviderId)
        .firstOrNull
        ?.uid;
  });

  Future<void> reauthenticate({required String password}) => _translate(
    () async {
      await _signedInUser.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: _signedInEmail, password: password),
      );
    },
  );

  Future<void> reauthenticateWithGoogleIdToken(String idToken) =>
      _translate(() async {
        await _signedInUser.reauthenticateWithCredential(
          GoogleAuthProvider.credential(idToken: idToken),
        );
      });

  /// Checks the user again with Apple. With [revoke], then revokes the app's
  /// Apple token with the authorization code of that sign-in, as Apple
  /// requires when the user stops using Apple sign-in (PRF-10, PRF-18); the
  /// code exists only in this credential.
  Future<void> reauthenticateWithApple({required bool revoke}) =>
      _translate(() async {
        final credential = await _signedInUser.reauthenticateWithProvider(
          AppleAuthProvider(),
        );
        if (!revoke) return;
        final code = credential.additionalUserInfo?.authorizationCode;
        if (code == null) {
          throw FirebaseAuthException(code: 'missing-authorization-code');
        }
        _isAppleRevokedByApp = true;
        await _auth.revokeTokenWithAuthorizationCode(code);
      });

  Future<void> deleteAccount() => _translate(() => _signedInUser.delete());

  @override
  Future<String?> getToken({bool forceRefresh = false}) async =>
      _auth.currentUser?.getIdToken(forceRefresh);

  @override
  Future<void> endSession() => _auth.signOut();

  /// Keeps the credential of a sign-in whose email has an account with
  /// another method, with that email, then rethrows (AUTH-17). The native SDKs
  /// usually send the credential back; [fallback] covers Google when they do
  /// not. Without an email nothing is kept, since AUTH-18 links only to the
  /// account with that email.
  Future<T> _keepPendingOnCollision<T>(
    Future<T> Function() call, {
    AuthCredential? fallback,
  }) async {
    try {
      return await call();
    } on FirebaseAuthException catch (error) {
      if (error.code == 'account-exists-with-different-credential') {
        final credential = error.credential ?? fallback;
        final email = error.email;
        _pending = credential != null && email != null
            ? (credential: credential, email: email)
            : null;
      }
      rethrow;
    }
  }

  Future<T> _translate<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on FirebaseAuthException catch (error, stackTrace) {
      Error.throwWithStackTrace(
        AuthFirebaseException(
          authFailureFromCode(error.code),
          code: error.code,
        ),
        stackTrace,
      );
    }
  }
}
