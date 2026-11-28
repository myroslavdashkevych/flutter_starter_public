enum AuthFieldError {
  emailEmpty,
  emailTooLong,
  emailInvalid,

  /// The new address of an email change is the current one (PRF-22).
  emailUnchanged,
  passwordEmpty,
  passwordTooShort,
  passwordTooLong,
  passwordsDoNotMatch,
}
