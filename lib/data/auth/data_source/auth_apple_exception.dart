import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';

/// An error of the app's Apple credential channel, translated by
/// `AuthAppleDataSource` so that the repository imports no Flutter services
/// (doc/spec/architecture.md, Inside a data area).
class AuthAppleException implements Exception {
  const AuthAppleException(this.failure, {required this.code});

  final Failure failure;

  /// The channel's error code, kept for the log.
  final String code;

  @override
  String toString() => 'AuthAppleException($code)';
}
