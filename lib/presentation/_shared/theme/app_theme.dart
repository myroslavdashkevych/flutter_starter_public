import 'package:flutter_starter/presentation/_shared/theme/app_color_extension.dart';
import 'package:flutter_starter/presentation/_shared/theme/const/app_color.dart';
import 'package:flutter_starter/presentation/_shared/theme/const/app_font.dart';
import 'package:flutter_starter/presentation/_shared/theme/const/app_radius.dart';
import 'package:flutter_starter/presentation/_shared/theme/const/app_size.dart';
import 'package:flutter_starter/presentation/_shared/theme/const/app_type_scale.dart';
import 'package:material_ui/material_ui.dart';

/// The light and the dark theme of the design system: the exact color roles
/// of [AppColor], the type scale of [AppTypeScale], and a component theme for
/// each Material widget whose look the design sets (doc/design/element.md).
/// Surfaces are flat: no elevation, separated by a hairline.
abstract final class AppTheme {
  static final light = _build(Brightness.light);
  static final dark = _build(Brightness.dark);

  static const _textTheme = TextTheme(
    displayLarge: AppTypeScale.displayLarge,
    displayMedium: AppTypeScale.displayMedium,
    displaySmall: AppTypeScale.displaySmall,
    headlineLarge: AppTypeScale.headlineLarge,
    headlineMedium: AppTypeScale.headlineMedium,
    headlineSmall: AppTypeScale.headlineSmall,
    titleLarge: AppTypeScale.titleLarge,
    titleMedium: AppTypeScale.titleMedium,
    titleSmall: AppTypeScale.titleSmall,
    bodyLarge: AppTypeScale.bodyLarge,
    bodyMedium: AppTypeScale.bodyMedium,
    bodySmall: AppTypeScale.bodySmall,
    labelLarge: AppTypeScale.labelLarge,
    labelMedium: AppTypeScale.labelMedium,
    labelSmall: AppTypeScale.labelSmall,
  );

  static ThemeData _build(Brightness brightness) {
    final colorScheme = _colorScheme(brightness);
    final hairline = BorderSide(
      color: colorScheme.outlineVariant,
      width: AppSize.border,
    );
    final controlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.control),
    );
    final containerShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.container),
      side: hairline,
    );
    return ThemeData(
      colorScheme: colorScheme,
      fontFamily: AppFont.sans,
      textTheme: _textTheme,
      appBarTheme: AppBarThemeData(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        // At the start on iOS too, as the mockups show it; Flutter centers it
        // there by default.
        centerTitle: false,
        shape: Border(bottom: hairline),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surface,
        elevation: 0,
        shape: containerShape,
      ),
      dividerTheme: DividerThemeData(
        color: hairline.color,
        thickness: hairline.width,
        space: hairline.width,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surface,
        elevation: 0,
        shape: containerShape,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(shape: controlShape),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: controlShape),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
        errorMaxLines: 3,
      ),
      listTileTheme: ListTileThemeData(
        titleTextStyle: AppTypeScale.titleMedium.copyWith(
          color: colorScheme.onSurface,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surface,
        elevation: 0,
        indicatorShape: controlShape,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: controlShape,
      ),
      extensions: [AppColorExtension.of(brightness)],
    );
  }

  static ColorScheme _colorScheme(Brightness brightness) {
    final colors = switch (brightness) {
      Brightness.light => AppColor.light,
      Brightness.dark => AppColor.dark,
    };
    return ColorScheme(
      brightness: brightness,
      primary: colors.primary,
      onPrimary: colors.onPrimary,
      primaryContainer: colors.primaryContainer,
      onPrimaryContainer: colors.onPrimaryContainer,
      secondary: colors.secondary,
      onSecondary: colors.onSecondary,
      secondaryContainer: colors.secondaryContainer,
      onSecondaryContainer: colors.onSecondaryContainer,
      error: colors.error,
      onError: colors.onError,
      errorContainer: colors.errorContainer,
      onErrorContainer: colors.onErrorContainer,
      surface: colors.surface,
      onSurface: colors.onSurface,
      onSurfaceVariant: colors.onSurfaceVariant,
      surfaceContainerLowest: colors.surfaceContainerLowest,
      surfaceContainerLow: colors.surfaceContainerLow,
      surfaceContainer: colors.surfaceContainer,
      surfaceContainerHigh: colors.surfaceContainerHigh,
      surfaceContainerHighest: colors.surfaceContainerHighest,
      outline: colors.outline,
      outlineVariant: colors.outlineVariant,
      inverseSurface: colors.inverseSurface,
      onInverseSurface: colors.onInverseSurface,
      inversePrimary: colors.inversePrimary,
      shadow: colors.shadow,
      scrim: colors.scrim,
    );
  }
}
