/// Size tokens, named by role: element sizes, their corner radii and the
/// paddings a brand sets. A new project replaces the values with the sizes of
/// its design, except the Google button values, which Google's branding
/// guidelines set.
abstract final class AppSize {
  /// The side of a square thumbnail at the start of a list tile.
  static const double thumbnail = 56;

  /// The corner radius of [thumbnail].
  static const double thumbnailRadius = 8;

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
