import 'package:flutter_starter/l10n/gen/app_localizations.dart';
import 'package:flutter_starter/presentation/_shared/l10n/app_localizations_delegate.dart';
import 'package:flutter_starter/presentation/_shared/widget/field/password_field.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'AUTH-16.4: a shown or hidden password keeps punctuation and stays out of '
    'keyboard history',
    (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: PasswordField(
              controller: controller,
              label: 'Password',
              enabled: true,
              autofillHint: AutofillHints.password,
              textInputAction: TextInputAction.done,
            ),
          ),
        ),
      );

      void expectKeyboardKeepsPassword() {
        final field = tester.widget<TextField>(find.byType(TextField));
        expect(field.smartQuotesType, SmartQuotesType.disabled);
        expect(field.smartDashesType, SmartDashesType.disabled);
        expect(field.enableIMEPersonalizedLearning, isFalse);
      }

      expectKeyboardKeepsPassword();

      await tester.tap(find.byTooltip('Show password'));
      await tester.pump();

      expect(
        tester.widget<TextField>(find.byType(TextField)).obscureText,
        false,
      );
      expectKeyboardKeepsPassword();
    },
  );

  testWidgets(
    'AUTH-16.5: on iOS a shown or hidden password asks for the visible '
    'password keyboard',
    (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.iOS),
          locale: const Locale('en'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: PasswordField(
              controller: controller,
              label: 'Password',
              enabled: true,
              autofillHint: AutofillHints.password,
              textInputAction: TextInputAction.done,
            ),
          ),
        ),
      );

      TextInputType keyboardType() =>
          tester.widget<TextField>(find.byType(TextField)).keyboardType;

      expect(keyboardType(), TextInputType.visiblePassword);

      await tester.tap(find.byTooltip('Show password'));
      await tester.pump();

      expect(keyboardType(), TextInputType.visiblePassword);

      await tester.tap(find.byTooltip('Hide password'));
      await tester.pump();

      expect(keyboardType(), TextInputType.visiblePassword);
    },
  );
}
