import 'package:flutter_starter/domain/entity/sign_in_method.dart';

sealed class SignInMethodEvent {
  const SignInMethodEvent();
}

/// Starts following the current user; added once by the constructor.
final class SignInMethodStarted extends SignInMethodEvent {
  const SignInMethodStarted();
}

/// A change of the sign-in methods. They share one handler, so a second one
/// is ignored while one runs (PRF-19).
sealed class SignInMethodAction extends SignInMethodEvent {
  const SignInMethodAction();
}

/// A dialog of an action opens: the outcome of an earlier dialog is cleared,
/// so it never shows in the new one.
final class SignInMethodDialogOpened extends SignInMethodAction {
  const SignInMethodDialogOpened();
}

/// **Link** for Google or Apple (PRF-16).
final class SignInMethodLinkRequested extends SignInMethodAction {
  const SignInMethodLinkRequested({
    required this.method,
    required this.offeredProviders,
    this.password,
  });

  final SignInMethod method;

  /// The providers the sign-in page offers on this device (AUTH-9); they
  /// decide how the user is checked first.
  final Set<SignInMethod> offeredProviders;

  /// The account's password, when the check before linking is the password.
  final String? password;

  /// Without the password: events are logged outside prod (OBS-7).
  @override
  String toString() => 'SignInMethodLinkRequested(method: $method)';
}

/// **Add** for the password (PRF-17).
final class SignInMethodPasswordAddRequested extends SignInMethodAction {
  const SignInMethodPasswordAddRequested({
    required this.password,
    required this.confirmation,
    required this.offeredProviders,
  });

  final String password;
  final String confirmation;

  /// The providers the sign-in page offers on this device (AUTH-9); they
  /// decide how the user is checked first.
  final Set<SignInMethod> offeredProviders;

  /// Without the passwords: events are logged outside prod (OBS-7).
  @override
  String toString() => 'SignInMethodPasswordAddRequested()';
}

/// **Change password** (PRF-21).
final class SignInMethodPasswordChangeRequested extends SignInMethodAction {
  const SignInMethodPasswordChangeRequested({
    required this.currentPassword,
    required this.password,
    required this.confirmation,
  });

  final String currentPassword;
  final String password;
  final String confirmation;

  /// Without the passwords: events are logged outside prod (OBS-7).
  @override
  String toString() => 'SignInMethodPasswordChangeRequested()';
}

/// **Change email** (PRF-22).
final class SignInMethodEmailChangeRequested extends SignInMethodAction {
  const SignInMethodEmailChangeRequested({
    required this.currentPassword,
    required this.email,
    required this.languageCode,
  });

  final String currentPassword;

  /// The new address.
  final String email;

  /// The language of the link's email (AUTH-14).
  final String languageCode;

  /// Without the password: events are logged outside prod (OBS-7).
  @override
  String toString() =>
      'SignInMethodEmailChangeRequested(email: $email, '
      'languageCode: $languageCode)';
}

/// **Unlink** (PRF-18).
final class SignInMethodUnlinkRequested extends SignInMethodAction {
  const SignInMethodUnlinkRequested({required this.method, this.password});

  final SignInMethod method;

  /// The account's password, when the password is being unlinked.
  final String? password;

  /// Without the password: events are logged outside prod (OBS-7).
  @override
  String toString() => 'SignInMethodUnlinkRequested(method: $method)';
}
