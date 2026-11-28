import 'package:flutter_starter/l10n/gen/app_localizations.dart';
import 'package:flutter_starter/presentation/_shared/l10n/app_localizations_delegate.dart';
import 'package:flutter_starter/presentation/_shared/widget/state/message_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'ACC-4.1: a message taller than its space at 200% text scrolls instead of '
    'overflowing',
    (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final l10n = lookupAppLocalizations(const Locale('uk'));
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('uk'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          // The space the character list leaves under its search field on a
          // phone in landscape with the keyboard open.
          home: Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                height: 120,
                child: MessageView(
                  text: l10n.failureNetwork,
                  action: FilledButton(
                    onPressed: () => tapped = true,
                    child: Text(l10n.commonRetry),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      await tester.dragUntilVisible(
        find.byType(FilledButton),
        find.byType(MessageView),
        const Offset(0, -50),
      );
      await tester.tap(find.byType(FilledButton));
      expect(tapped, isTrue);
    },
  );
}
