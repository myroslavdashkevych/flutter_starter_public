import 'package:flutter_starter/presentation/_shared/theme/const/app_font.dart';
import 'package:material_ui/material_ui.dart';

/// The type styles of `doc/design/system/tokens.json` (`type.groups`), the
/// Material 3 type scale: each style under its name in lowerCamelCase, its
/// `lineHeight` as `height` over its `fontSize`. `AppTheme` builds the text
/// theme from them.
abstract final class AppTypeScale {
  static const displayLarge = TextStyle(
    fontFamily: AppFont.sans,
    fontSize: 57,
    height: 64 / 57,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.25,
  );
  static const displayMedium = TextStyle(
    fontFamily: AppFont.sans,
    fontSize: 45,
    height: 52 / 45,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
  );
  static const displaySmall = TextStyle(
    fontFamily: AppFont.sans,
    fontSize: 36,
    height: 44 / 36,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
  );
  static const headlineLarge = TextStyle(
    fontFamily: AppFont.sans,
    fontSize: 32,
    height: 40 / 32,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.5,
  );
  static const headlineMedium = TextStyle(
    fontFamily: AppFont.sans,
    fontSize: 28,
    height: 36 / 28,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.25,
  );
  static const headlineSmall = TextStyle(
    fontFamily: AppFont.sans,
    fontSize: 24,
    height: 32 / 24,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
  );
  static const titleLarge = TextStyle(
    fontFamily: AppFont.sans,
    fontSize: 22,
    height: 28 / 22,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
  );
  static const titleMedium = TextStyle(
    fontFamily: AppFont.sans,
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
  );
  static const titleSmall = TextStyle(
    fontFamily: AppFont.sans,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
  );
  static const bodyLarge = TextStyle(
    fontFamily: AppFont.sans,
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
  );
  static const bodyMedium = TextStyle(
    fontFamily: AppFont.sans,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
  );
  static const bodySmall = TextStyle(
    fontFamily: AppFont.sans,
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
  );
  static const labelLarge = TextStyle(
    fontFamily: AppFont.sans,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
  );
  static const labelMedium = TextStyle(
    fontFamily: AppFont.mono,
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
  );
  static const labelSmall = TextStyle(
    fontFamily: AppFont.mono,
    fontSize: 11,
    height: 16 / 11,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
  );
}
