import 'package:flutter_starter/domain/entity/sign_in_method.dart';

sealed class ProfileEvent {
  const ProfileEvent();
}

/// Starts following the current user; added once by the constructor.
final class ProfileStarted extends ProfileEvent {
  const ProfileStarted();
}

/// An account action. They share one handler, so a second one is ignored
/// while one runs (PRF-9).
sealed class ProfileAction extends ProfileEvent {
  const ProfileAction();
}

final class ProfileSignOutRequested extends ProfileAction {
  const ProfileSignOutRequested();
}

final class ProfileDeleteRequested extends ProfileAction {
  const ProfileDeleteRequested({required this.offeredProviders, this.password});

  /// The providers the sign-in page offers on this device (AUTH-9); they
  /// decide how the user is checked again (PRF-5).
  final Set<SignInMethod> offeredProviders;

  /// Null when the check is a Google or Apple sign-in (PRF-5).
  final String? password;

  /// Without the password: events are logged outside prod (OBS-7).
  @override
  String toString() => 'ProfileDeleteRequested()';
}

/// **Send again** of the unverified email notice (PRF-12).
final class ProfileVerificationEmailRequested extends ProfileAction {
  const ProfileVerificationEmailRequested({required this.languageCode});

  /// The language the app shows; the email uses it (AUTH-14).
  final String languageCode;
}

/// **I have verified** of the unverified email notice (PRF-13).
final class ProfileVerificationCheckRequested extends ProfileAction {
  const ProfileVerificationCheckRequested();
}
