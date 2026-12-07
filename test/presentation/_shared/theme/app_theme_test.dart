import 'package:flutter_starter/presentation/_shared/theme/app_color_extension.dart';
import 'package:flutter_starter/presentation/_shared/theme/app_theme.dart';
import 'package:flutter_starter/presentation/_shared/theme/const/app_color.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helper/contrast.dart';

void main() {
  for (final (theme, colors) in [
    (AppTheme.light, AppColor.light),
    (AppTheme.dark, AppColor.dark),
  ]) {
    group('${theme.brightness.name} theme', () {
      test('registers the extra color roles of its brightness', () {
        final expected = AppColorExtension.of(theme.brightness);
        expect(theme.appColor.success, expected.success);
        expect(theme.appColor.warning, expected.warning);
      });

      test('keeps the app bar title at the start on every platform', () {
        expect(theme.appBarTheme.centerTitle, isFalse);
      });

      test('takes every ColorScheme role from its AppColor record', () {
        final scheme = theme.colorScheme;
        expect(scheme.primary, colors.primary);
        expect(scheme.onPrimary, colors.onPrimary);
        expect(scheme.primaryContainer, colors.primaryContainer);
        expect(scheme.onPrimaryContainer, colors.onPrimaryContainer);
        expect(scheme.secondary, colors.secondary);
        expect(scheme.onSecondary, colors.onSecondary);
        expect(scheme.secondaryContainer, colors.secondaryContainer);
        expect(scheme.onSecondaryContainer, colors.onSecondaryContainer);
        expect(scheme.error, colors.error);
        expect(scheme.onError, colors.onError);
        expect(scheme.errorContainer, colors.errorContainer);
        expect(scheme.onErrorContainer, colors.onErrorContainer);
        expect(scheme.surface, colors.surface);
        expect(scheme.onSurface, colors.onSurface);
        expect(scheme.onSurfaceVariant, colors.onSurfaceVariant);
        expect(scheme.surfaceContainerLowest, colors.surfaceContainerLowest);
        expect(scheme.surfaceContainerLow, colors.surfaceContainerLow);
        expect(scheme.surfaceContainer, colors.surfaceContainer);
        expect(scheme.surfaceContainerHigh, colors.surfaceContainerHigh);
        expect(scheme.surfaceContainerHighest, colors.surfaceContainerHighest);
        expect(scheme.outline, colors.outline);
        expect(scheme.outlineVariant, colors.outlineVariant);
        expect(scheme.inverseSurface, colors.inverseSurface);
        expect(scheme.onInverseSurface, colors.onInverseSurface);
        expect(scheme.inversePrimary, colors.inversePrimary);
        expect(scheme.shadow, colors.shadow);
        expect(scheme.scrim, colors.scrim);
      });

      test('text roles meet WCAG AA contrast on their backgrounds', () {
        final scheme = theme.colorScheme;
        final containers = [
          scheme.surface,
          scheme.surfaceContainerLowest,
          scheme.surfaceContainerLow,
          scheme.surfaceContainer,
          scheme.surfaceContainerHigh,
          scheme.surfaceContainerHighest,
        ];
        final pairs = [
          ('onPrimary', scheme.onPrimary, scheme.primary),
          (
            'onPrimaryContainer',
            scheme.onPrimaryContainer,
            scheme.primaryContainer,
          ),
          ('onSecondary', scheme.onSecondary, scheme.secondary),
          (
            'onSecondaryContainer',
            scheme.onSecondaryContainer,
            scheme.secondaryContainer,
          ),
          ('onError', scheme.onError, scheme.error),
          ('onErrorContainer', scheme.onErrorContainer, scheme.errorContainer),
          ('onInverseSurface', scheme.onInverseSurface, scheme.inverseSurface),
          ('inversePrimary', scheme.inversePrimary, scheme.inverseSurface),
          for (final background in containers) ...[
            ('onSurface', scheme.onSurface, background),
            ('onSurfaceVariant', scheme.onSurfaceVariant, background),
          ],
          for (final background in containers.take(5)) ...[
            ('primary', scheme.primary, background),
            ('error', scheme.error, background),
          ],
        ];
        for (final (name, foreground, background) in pairs) {
          expect(
            contrastRatio(foreground, background),
            greaterThanOrEqualTo(4.5),
            reason: '$name on $background',
          );
        }
      });
    });
  }
}
