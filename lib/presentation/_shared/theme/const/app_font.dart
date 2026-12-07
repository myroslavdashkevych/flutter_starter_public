/// The font families of `doc/design/system/tokens.json` (`type.families`),
/// each the first family of its stack. Each name matches a `family` under
/// `flutter: fonts:` in `pubspec.yaml`, whose files are in `assets/font/`.
abstract final class AppFont {
  /// Every text role but the two mono labels.
  static const String sans = 'Inter';

  /// Numbers and small labels: `labelMedium` and `labelSmall`.
  static const String mono = 'JetBrains Mono';
}
