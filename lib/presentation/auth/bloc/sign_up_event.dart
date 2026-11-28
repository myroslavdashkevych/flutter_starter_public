sealed class SignUpEvent {
  const SignUpEvent();
}

final class SignUpSubmitted extends SignUpEvent {
  const SignUpSubmitted({
    required this.email,
    required this.password,
    required this.confirmation,
    required this.languageCode,
  });

  final String email;
  final String password;
  final String confirmation;

  /// The language the app shows; the verification email uses it (AUTH-14).
  final String languageCode;

  /// Without the password and its confirmation: events are logged outside
  /// prod (OBS-7).
  @override
  String toString() =>
      'SignUpSubmitted(email: $email, languageCode: $languageCode)';
}
