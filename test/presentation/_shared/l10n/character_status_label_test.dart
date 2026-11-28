import 'package:flutter_starter/domain/entity/character.dart';
import 'package:flutter_starter/l10n/gen/app_localizations.dart';
import 'package:flutter_starter/presentation/_shared/l10n/character_status_label.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('every status shows its own English label', () {
    final en = lookupAppLocalizations(const Locale('en'));

    expect(
      {for (final status in CharacterStatus.values) status: status.label(en)},
      {
        CharacterStatus.alive: 'Alive',
        CharacterStatus.dead: 'Dead',
        CharacterStatus.unknown: 'Unknown',
      },
    );
  });
}
