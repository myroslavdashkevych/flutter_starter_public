import 'package:flutter_starter/presentation/auth/bloc/auth_field_error.dart';

final _emailFormat = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// The upper limit of an address in RFC 3696 erratum 1690 (AUTH-1).
const _maxEmailLength = 254;

/// The minimum of the Firebase password policy; the two must match
/// (doc/guide/setup.md, Password policy).
const _minPasswordLength = 6;

/// AUTH-2; doc/guide/setup.md, Password policy.
const _maxPasswordLength = 128;

AuthFieldError? validateEmail(String email) {
  if (email.isEmpty) return AuthFieldError.emailEmpty;
  if (email.length > _maxEmailLength) return AuthFieldError.emailTooLong;
  if (!_emailFormat.hasMatch(email)) return AuthFieldError.emailInvalid;
  return null;
}

/// The password of an existing account: its length is Firebase's to judge.
AuthFieldError? validatePassword(String password) =>
    password.isEmpty ? AuthFieldError.passwordEmpty : null;

/// A password chosen on sign-up, counted in Unicode code points
/// (NIST SP 800-63B-4, section 3.1.1.2).
AuthFieldError? validateNewPassword(String password) {
  final length = password.runes.length;
  if (length < _minPasswordLength) return AuthFieldError.passwordTooShort;
  if (length > _maxPasswordLength) return AuthFieldError.passwordTooLong;
  return null;
}

AuthFieldError? validateConfirmation(String password, String confirmation) =>
    password == confirmation ? null : AuthFieldError.passwordsDoNotMatch;
