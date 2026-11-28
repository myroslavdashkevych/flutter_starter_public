import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';

/// A Google Sign-In error, translated by `AuthGoogleDataSource` so that the
/// repository imports no SDK (doc/spec/architecture.md, Inside a data area).
class AuthGoogleException implements Exception {
  const AuthGoogleException(this.failure, {required this.code});

  final Failure failure;

  /// The Google Sign-In error code, kept for the log.
  final String code;

  @override
  String toString() => 'AuthGoogleException($code)';
}
