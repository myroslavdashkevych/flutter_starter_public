import 'package:injectable/injectable.dart';
import 'package:shared_preferences/shared_preferences.dart';

@lazySingleton
class NotificationPrefsDataSource {
  NotificationPrefsDataSource(this._preferences);

  final SharedPreferencesAsync _preferences;

  static const _permissionRequestedKey = 'notification.permission_requested';

  Future<bool> readPermissionRequested() async =>
      await _preferences.getBool(_permissionRequestedKey) ?? false;

  Future<void> writePermissionRequested() =>
      _preferences.setBool(_permissionRequestedKey, true);
}
