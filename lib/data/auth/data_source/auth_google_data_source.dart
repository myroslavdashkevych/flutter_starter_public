import 'package:flutter_starter/data/auth/data_source/auth_google_exception.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:injectable/injectable.dart';

/// The only class that calls `GoogleSignIn`. It gives the Google ID token that
/// Firebase Auth signs in with. A `GoogleSignInException` leaves it as an
/// [AuthGoogleException] with the original stack trace; other errors pass
/// through.
///
/// `GoogleSignIn` is initialized on the first call, so a flavor with Google
/// sign-in off never initializes it.
@lazySingleton
class AuthGoogleDataSource {
  AuthGoogleDataSource(this._googleSignIn);

  final GoogleSignIn _googleSignIn;

  Future<void>? _initialization;

  static AuthFailureReason _reasonFromCode(GoogleSignInExceptionCode code) =>
      switch (code) {
        GoogleSignInExceptionCode.canceled => AuthFailureReason.cancelled,
        GoogleSignInExceptionCode.userMismatch =>
          AuthFailureReason.userMismatch,
        _ => AuthFailureReason.unknown,
      };

  /// Shows the Google account chooser and returns the ID token of the chosen
  /// account. The token is never logged: it is a credential.
  Future<String> idToken() => _translate(() async {
    await _initialize();
    final account = await _googleSignIn.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null) {
      throw const AuthGoogleException(
        Failure.auth(AuthFailureReason.unknown),
        code: 'no-id-token',
      );
    }
    return idToken;
  });

  /// Forgets the chosen account, so the next sign-in asks again (AUTH-12).
  Future<void> signOut() => _translate(() async {
    await _initialize();
    await _googleSignIn.signOut();
  });

  /// Revokes the app's access to the Google account (PRF-10).
  Future<void> disconnect() => _translate(() async {
    await _initialize();
    await _googleSignIn.disconnect();
  });

  Future<void> _initialize() => _initialization ??= () async {
    try {
      await _googleSignIn.initialize();
    } on Object {
      // A failed initialization is tried again on the next call.
      _initialization = null;
      rethrow;
    }
  }();

  Future<T> _translate<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on GoogleSignInException catch (error, stackTrace) {
      Error.throwWithStackTrace(
        AuthGoogleException(
          Failure.auth(_reasonFromCode(error.code)),
          code: error.code.name,
        ),
        stackTrace,
      );
    }
  }
}
