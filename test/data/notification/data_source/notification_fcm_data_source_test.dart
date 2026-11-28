import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_starter/data/notification/data_source/notification_fcm_data_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockMessaging extends Mock implements FirebaseMessaging {}

NotificationSettings _settings(AuthorizationStatus status) =>
    NotificationSettings(
      alert: AppleNotificationSetting.enabled,
      announcement: AppleNotificationSetting.disabled,
      authorizationStatus: status,
      badge: AppleNotificationSetting.enabled,
      carPlay: AppleNotificationSetting.disabled,
      lockScreen: AppleNotificationSetting.enabled,
      notificationCenter: AppleNotificationSetting.enabled,
      showPreviews: AppleShowPreviewSetting.always,
      timeSensitive: AppleNotificationSetting.disabled,
      criticalAlert: AppleNotificationSetting.disabled,
      sound: AppleNotificationSetting.enabled,
      providesAppNotificationSettings: AppleNotificationSetting.disabled,
    );

void main() {
  late _MockMessaging messaging;
  late NotificationFcmDataSource dataSource;

  setUp(() {
    messaging = _MockMessaging();
    dataSource = NotificationFcmDataSource(messaging);
  });

  const granted = {
    AuthorizationStatus.authorized: true,
    AuthorizationStatus.provisional: true,
    AuthorizationStatus.denied: false,
    AuthorizationStatus.deniedPermanently: false,
    AuthorizationStatus.notDetermined: false,
  };

  test('the permission counts as granted only when authorized or '
      'provisional', () async {
    expect(granted.keys, containsAll(AuthorizationStatus.values));
    for (final MapEntry(key: status, value: isGranted) in granted.entries) {
      when(messaging.requestPermission)
          .thenAnswer((_) async => _settings(status));

      expect(
        await dataSource.requestPermission(),
        isGranted,
        reason: '$status',
      );
    }
  });
}
