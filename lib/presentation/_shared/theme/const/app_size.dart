/// The size tokens of `doc/design/system/tokens.json`, named by role: element
/// sizes, the border width and the paddings a brand sets. A field of a record
/// is the token `<name>-<field>`. The Google button values are brand values:
/// Google's branding guidelines set them.
abstract final class AppSize {
  /// The width of every border and divider: the hairline.
  static const double border = 1;

  /// The side of a square thumbnail at the start of a list tile.
  static const double thumbnail = 56;

  /// The minimum height of a row with a label and its value: a field of the
  /// character details.
  static const double fieldRow = 48;

  /// The visual height of the "Continue with Google" and "Continue with Apple"
  /// buttons, the same for both (doc/spec/implementation/auth.md, Sign-in
  /// buttons).
  static const double signInButtonHeight = 44;

  /// The tap target around [signInButtonHeight] (ACC-2).
  static const double signInButtonTapTarget = 48;

  /// The "Continue with Google" button: fixed brand values, not the app's
  /// design. Google's sign-in branding guidelines set the "G" size and the
  /// padding before the "G", between the "G" and the text, and after the text,
  /// per platform (doc/spec/implementation/auth.md, Sign-in buttons).
  static const double googleLogo = 20;
  static const googleButtonAndroidPadding = (start: 12.0, gap: 10.0, end: 12.0);
  static const googleButtonIosPadding = (start: 16.0, gap: 12.0, end: 16.0);
}
