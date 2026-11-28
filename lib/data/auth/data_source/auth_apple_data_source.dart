import 'package:flutter/services.dart';
import 'package:flutter_starter/data/auth/data_source/auth_apple_exception.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:injectable/injectable.dart';

/// The only class that calls Apple's AuthenticationServices, through the
/// channels that `ios/Runner/AppDelegate.swift` registers (iOS only). A
/// `PlatformException` leaves it as an [AuthAppleException] with the
/// original stack trace.
@lazySingleton
class AuthAppleDataSource {
  static const _methods = MethodChannel('flutter_starter/apple_credential');
  static const _revocations = EventChannel(
    'flutter_starter/apple_credential_revoked',
  );

  /// The state of the Apple credential of [userId], Apple's user
  /// identifier: `authorized`, `revoked`, `notFound`, `transferred` or
  /// `unknown` (AUTH-21).
  Future<String> credentialState(String userId) async {
    try {
      final state = await _methods.invokeMethod<String>('getCredentialState', {
        'userId': userId,
      });
      return state ?? 'unknown';
    } on PlatformException catch (error, stackTrace) {
      Error.throwWithStackTrace(
        AuthAppleException(
          const Failure.auth(AuthFailureReason.unknown),
          code: error.code,
        ),
        stackTrace,
      );
    }
  }

  /// Emits each time iOS posts `credentialRevokedNotification` (AUTH-21).
  Stream<void> revocations() =>
      _revocations.receiveBroadcastStream().map((_) {});
}
