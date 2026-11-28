import 'package:material_ui/material_ui.dart';

/// Every color value of the theme, as seeds. Material 3 derives the light and
/// dark variants of each role from its seed, with readable on-colors. A new
/// project replaces the values with the colors of its design.
abstract final class AppColor {
  /// Brand color: the seed of the whole `ColorScheme`.
  static const Color seed = Color(0xFF1E40AF);

  /// Seed of the success role (`AppColorExtension.success`).
  static const Color successSeed = Color(0xFF2E7D32);

  /// Seed of the warning role (`AppColorExtension.warning`).
  static const Color warningSeed = Color(0xFFF9A825);

  /// The "Continue with Google" button, Google's "Light" theme in both app
  /// themes. Fixed brand values, not seeds: Google's sign-in branding
  /// guidelines set them (doc/spec/implementation/auth.md, Sign-in buttons).
  static const Color googleButton = Color(0xFFFFFFFF);
  static const Color onGoogleButton = Color(0xFF1F1F1F);
  static const Color googleButtonOutline = Color(0xFF747775);
}
