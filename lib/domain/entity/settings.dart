import 'package:freezed_annotation/freezed_annotation.dart';

part 'settings.freezed.dart';

enum ThemePreference { system, light, dark }

enum LocalePreference { system, en, uk }

@freezed
abstract class Settings with _$Settings {
  const factory Settings({
    @Default(ThemePreference.system) ThemePreference themePreference,
    @Default(LocalePreference.system) LocalePreference localePreference,
    @Default(true) bool usageDataSharing,
  }) = _Settings;
}
