import 'package:injectable/injectable.dart';
import 'package:shared_preferences/shared_preferences.dart';

@lazySingleton
class SettingsPrefsDataSource {
  SettingsPrefsDataSource(this._preferences);

  final SharedPreferencesAsync _preferences;

  static const _themeKey = 'settings.theme';
  static const _localeKey = 'settings.locale';
  static const _usageDataSharingKey = 'settings.usage_data_sharing';

  Future<String?> readTheme() => _preferences.getString(_themeKey);

  Future<String?> readLocale() => _preferences.getString(_localeKey);

  Future<bool?> readUsageDataSharing() =>
      _preferences.getBool(_usageDataSharingKey);

  Future<void> writeTheme(String value) =>
      _preferences.setString(_themeKey, value);

  Future<void> writeLocale(String value) =>
      _preferences.setString(_localeKey, value);

  Future<void> writeUsageDataSharing(bool value) =>
      _preferences.setBool(_usageDataSharingKey, value);
}
