import 'package:freezed_annotation/freezed_annotation.dart';

part 'failure.freezed.dart';

enum AuthFailureReason {
  invalidCredentials,
  emailAlreadyInUse,
  weakPassword,

  /// The password breaks the Firebase project's password policy (AUTH-5).
  passwordDoesNotMeetRequirements,
  invalidEmail,
  userDisabled,
  tooManyRequests,
  requiresRecentLogin,

  /// The user closed the Google or Apple dialog; nothing is shown (AUTH-11).
  cancelled,

  /// The email has an account with another sign-in method (AUTH-5).
  accountExistsWithDifferentCredential,

  /// A re-authentication used another account than the signed-in one (PRF-7).
  userMismatch,

  /// The Google or Apple account being linked belongs to another account
  /// (AUTH-5).
  credentialAlreadyInUse,
  unknown,
}

@freezed
sealed class Failure with _$Failure {
  const factory Failure.network() = NetworkFailure;

  const factory Failure.server(int? statusCode) = ServerFailure;

  const factory Failure.notFound() = NotFoundFailure;

  const factory Failure.cache() = CacheFailure;

  const factory Failure.auth(AuthFailureReason reason) = AuthFailure;

  const factory Failure.unexpected() = UnexpectedFailure;
}
