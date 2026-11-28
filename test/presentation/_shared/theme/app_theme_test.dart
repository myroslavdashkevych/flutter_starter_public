import 'package:flutter_starter/presentation/_shared/theme/app_color_extension.dart';
import 'package:flutter_starter/presentation/_shared/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final theme in [AppTheme.light, AppTheme.dark]) {
    group('${theme.brightness.name} theme', () {
      test('registers the extra color roles of its brightness', () {
        final expected = AppColorExtension.of(theme.brightness);
        expect(theme.appColor.success, expected.success);
        expect(theme.appColor.warning, expected.warning);
      });
    });
  }
}
