import 'package:flutter_starter/presentation/_shared/theme/const/app_color.dart';
import 'package:material_ui/material_ui.dart';

/// Color roles that `ColorScheme` does not have, for one brightness.
class AppColorExtension extends ThemeExtension<AppColorExtension> {
  const AppColorExtension({
    required this.success,
    required this.onSuccess,
    required this.warning,
    required this.onWarning,
    required this.googleButton,
    required this.onGoogleButton,
    required this.googleButtonOutline,
  });

  /// Takes each role from the [AppColor] record of [brightness].
  factory AppColorExtension.of(Brightness brightness) {
    final colors = switch (brightness) {
      Brightness.light => AppColor.light,
      Brightness.dark => AppColor.dark,
    };
    return AppColorExtension(
      success: colors.success,
      onSuccess: colors.onSuccess,
      warning: colors.warning,
      onWarning: colors.onWarning,
      googleButton: colors.googleButton,
      onGoogleButton: colors.onGoogleButton,
      googleButtonOutline: colors.googleButtonOutline,
    );
  }

  final Color success;
  final Color onSuccess;
  final Color warning;
  final Color onWarning;
  final Color googleButton;
  final Color onGoogleButton;
  final Color googleButtonOutline;

  @override
  AppColorExtension copyWith({
    Color? success,
    Color? onSuccess,
    Color? warning,
    Color? onWarning,
    Color? googleButton,
    Color? onGoogleButton,
    Color? googleButtonOutline,
  }) => AppColorExtension(
    success: success ?? this.success,
    onSuccess: onSuccess ?? this.onSuccess,
    warning: warning ?? this.warning,
    onWarning: onWarning ?? this.onWarning,
    googleButton: googleButton ?? this.googleButton,
    onGoogleButton: onGoogleButton ?? this.onGoogleButton,
    googleButtonOutline: googleButtonOutline ?? this.googleButtonOutline,
  );

  @override
  AppColorExtension lerp(AppColorExtension? other, double t) {
    if (other == null) return this;
    return AppColorExtension(
      success: Color.lerp(success, other.success, t)!,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      onWarning: Color.lerp(onWarning, other.onWarning, t)!,
      googleButton: Color.lerp(googleButton, other.googleButton, t)!,
      onGoogleButton: Color.lerp(onGoogleButton, other.onGoogleButton, t)!,
      googleButtonOutline: Color.lerp(
        googleButtonOutline,
        other.googleButtonOutline,
        t,
      )!,
    );
  }
}

/// Reads [AppColorExtension] from a theme built by `AppTheme`.
extension ThemeDataAppColor on ThemeData {
  // AppTheme registers the extension in every theme it builds.
  AppColorExtension get appColor => extension<AppColorExtension>()!;
}
