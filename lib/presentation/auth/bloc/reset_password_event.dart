sealed class ResetPasswordEvent {
  const ResetPasswordEvent();
}

final class ResetPasswordSubmitted extends ResetPasswordEvent {
  const ResetPasswordSubmitted({
    required this.email,
    required this.languageCode,
  });

  final String email;

  /// The language the app shows; the reset email uses it (AUTH-14).
  final String languageCode;

  @override
  String toString() =>
      'ResetPasswordSubmitted(email: $email, languageCode: $languageCode)';
}
