import 'package:flutter/rendering.dart';
import 'package:flutter_starter/l10n/gen/app_localizations.dart';
import 'package:flutter_starter/presentation/_shared/l10n/app_localizations_delegate.dart';
import 'package:flutter_starter/presentation/_shared/widget/dialog/confirm_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'ACC-4.1: a dialog body taller than a landscape phone at 200% text '
    'scrolls instead of being cut',
    (tester) async {
      // iPhone SE in landscape.
      tester.view
        ..physicalSize = const Size(1136, 640)
        ..devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final l10n = lookupAppLocalizations(const Locale('uk'));
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('uk'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showConfirmDialog(
                  context,
                  title: l10n.notificationPermissionTitle,
                  body: l10n.notificationPermissionBody,
                  cancelLabel: l10n.notificationPermissionNotNow,
                  confirmLabel: l10n.notificationPermissionAllow,
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final body = tester.renderObject<RenderParagraph>(
        find.text(l10n.notificationPermissionBody),
      );
      // A body cut by the dialog gets less height than its text needs.
      expect(body.size.height, body.textSize.height);
    },
  );
}
