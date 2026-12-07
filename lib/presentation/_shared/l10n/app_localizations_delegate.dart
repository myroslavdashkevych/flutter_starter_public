import 'package:flutter_localizations/flutter_localizations.dart' as legacy;
import 'package:flutter_starter/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The delegates of every `MaterialApp` in the app and in tests.
///
/// The app's strings, the translations of the SDK's legacy
/// `package:flutter/material.dart`, which `TalkerScreen` (talker_flutter) still
/// uses, and the translations that `material_ui` widgets read. The legacy ones
/// are listed here, not taken from `AppLocalizations.localizationsDelegates`,
/// because gen-l10n of Flutter 3.50.2 no longer adds them there.
const List<LocalizationsDelegate<dynamic>> appLocalizationsDelegates = [
  AppLocalizations.delegate,
  // TalkerScreen fails without these legacy translations; drop them when
  // talker_flutter moves to material_ui (doc/spec/tech-stack.md, Compatibility
  // notes).
  // ignore: deprecated_member_use
  ...legacy.GlobalMaterialLocalizations.delegates,
  ...GlobalMaterialLocalizations.delegates,
];
