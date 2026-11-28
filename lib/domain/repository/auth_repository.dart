import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/apple_credential_state.dart';
import 'package:flutter_starter/domain/entity/provider_sign_in.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_starter/domain/entity/user.dart';

abstract interface class AuthRepository {
  /// Emits the current user on listen, then every sign-in and sign-out and
  /// every change of the user's sign-in methods.
  Stream<User?> authStateChanges();

  Future<Result<User>> signIn({
    required String email,
    required String password,
  });

  /// Creates the account, then sends a verification email in [languageCode];
  /// a failed send is logged, not returned (AUTH-13, AUTH-14).
  Future<Result<User>> signUp({
    required String email,
    required String password,
    required String languageCode,
  });

  /// Signs in with Google; creates the account on the first sign-in. When the
  /// email has an account with another method, the sign-in stays pending for
  /// [linkPendingSignIn] (AUTH-17).
  Future<Result<ProviderSignIn>> signInWithGoogle();

  /// Signs in with Apple; creates the account on the first sign-in. Keeps a
  /// pending sign-in like [signInWithGoogle].
  Future<Result<ProviderSignIn>> signInWithApple();

  /// Links the pending Google or Apple sign-in to the signed-in user when the
  /// user's email is the pending one, and returns its method; returns null
  /// when nothing was linked. The pending sign-in is gone afterwards
  /// (AUTH-17, AUTH-18).
  Future<Result<SignInMethod?>> linkPendingSignIn();

  /// Forgets the pending sign-in (AUTH-18).
  Future<Result<void>> dropPendingSignIn();

  /// Sends the email in [languageCode] (AUTH-14).
  Future<Result<void>> sendPasswordReset({
    required String email,
    required String languageCode,
  });

  /// Sends a verification email to the current user in [languageCode]
  /// (PRF-12, AUTH-14).
  Future<Result<void>> sendEmailVerification({required String languageCode});

  /// Reads the current user again from Firebase, so [User.isEmailVerified]
  /// is up to date (PRF-13).
  Future<Result<User>> reloadUser();

  /// Also makes the app forget the Google account of a Google user (AUTH-12).
  Future<Result<void>> signOut();

  /// Asks Apple for the state of the Apple credential of the current
  /// session; null when there is no session, when it was not started with
  /// Apple, and after [reauthenticate] with `revokeAppleToken` until the next
  /// Apple sign-in, so a check cannot sign the user out in the middle of a
  /// deletion or an unlinking (AUTH-21). A transferred credential is logged
  /// (AUTH-23).
  Future<Result<AppleCredentialState?>> appleCredentialState();

  /// Emits each time iOS reports a revoked Apple credential (AUTH-21);
  /// errors are logged, not emitted.
  Stream<void> appleCredentialRevocations();

  /// Checks the user again with [method] (PRF-5, PRF-16 to PRF-18):
  /// [password] is used for [SignInMethod.password], which fails without it.
  /// With [revokeAppleToken], an Apple check also revokes the app's Apple
  /// token with the code of that sign-in, as Apple requires when the user
  /// stops using Apple sign-in (PRF-10, PRF-18).
  Future<Result<void>> reauthenticate(
    SignInMethod method, {
    String? password,
    bool revokeAppleToken = false,
  });

  /// Runs Google sign-in and links that Google account to the user (PRF-16).
  Future<Result<void>> linkGoogle();

  /// Runs Apple sign-in and links that Apple account to the user (PRF-16).
  Future<Result<void>> linkApple();

  /// Adds [password] for the user's email (PRF-17).
  Future<Result<void>> addPassword({required String password});

  /// Replaces the password of an account that has one (PRF-21).
  Future<Result<void>> changePassword({required String password});

  /// Sends a link to [newEmail] in [languageCode]; the email changes only when
  /// the link is opened (PRF-22, AUTH-14). With email enumeration protection
  /// an address that has another account gets no link and no error (PRF-23).
  Future<Result<void>> sendEmailChangeLink({
    required String newEmail,
    required String languageCode,
  });

  /// Removes [method] from the account; for Google it then disconnects the
  /// app from the Google account, and a failed disconnect is logged, not
  /// returned (PRF-18).
  Future<Result<void>> unlink(SignInMethod method);

  /// Deletes the account, then disconnects the app from the Google account
  /// when it had one; a failed disconnect is logged, not returned (PRF-10).
  Future<Result<void>> deleteAccount();
}
