import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/l10n/gen/app_localizations.dart';
import 'package:flutter_starter/presentation/_shared/l10n/app_localizations_delegate.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../helper/auth_fixture.dart';
import '../../../../../helper/character_fixture.dart';
import '../../../../../helper/fake_favorite_repository.dart';

void main() {
  late FakeFavoriteRepository favorites;

  Future<void> pumpToggle(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: favoriteToggleBuilder(signedInAuthRepository(), favorites)(
            testCharacter(1),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  setUp(() => favorites = FakeFavoriteRepository());

  testWidgets('FAV-4.1: a failed toggle shows the failure in a SnackBar', (
    tester,
  ) async {
    favorites.toggleFailure = const Failure.cache();
    await pumpToggle(tester);

    await tester.tap(find.byIcon(Icons.favorite_border));
    await tester.pump();
    await tester.pump();

    expect(find.byType(SnackBar), findsOneWidget);
    expect(
      find.text('Could not save the data on this device.'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.favorite_border), findsOneWidget);
  });

  testWidgets('a successful toggle shows no SnackBar', (tester) async {
    await pumpToggle(tester);

    await tester.tap(find.byIcon(Icons.favorite_border));
    await tester.pump();
    await tester.pump();

    expect(find.byType(SnackBar), findsNothing);
    expect(find.byIcon(Icons.favorite), findsOneWidget);
  });
}
