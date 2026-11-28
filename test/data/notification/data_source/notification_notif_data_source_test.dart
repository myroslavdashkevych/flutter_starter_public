import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_starter/data/notification/data_source/notification_notif_data_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockPlugin extends Mock implements FlutterLocalNotificationsPlugin {}

class _MockAndroidPlugin extends Mock
    implements AndroidFlutterLocalNotificationsPlugin {}

void main() {
  late _MockPlugin plugin;
  late _MockAndroidPlugin android;
  late NotificationNotifDataSource dataSource;

  void stubInitialize() => when(
    () => plugin.initialize(
      settings: any(named: 'settings'),
      onDidReceiveNotificationResponse: any(
        named: 'onDidReceiveNotificationResponse',
      ),
    ),
  ).thenAnswer((_) async => true);

  setUpAll(() {
    registerFallbackValue(const InitializationSettings());
    registerFallbackValue(const AndroidNotificationChannel('id', 'name'));
  });

  setUp(() {
    plugin = _MockPlugin();
    android = _MockAndroidPlugin();
    dataSource = NotificationNotifDataSource(plugin);
    when(
      () => plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >(),
    ).thenReturn(android);
    when(() => android.createNotificationChannel(any()))
        .thenAnswer((_) async {});
    stubInitialize();
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  group('on Android', () {
    setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.android);

    test(
      'NTF-4.1: initialize creates the general channel with its name',
      () async {
        await dataSource.initialize(channelName: 'General');

        final channel =
            verify(() => android.createNotificationChannel(captureAny()))
                    .captured
                    .single
                as AndroidNotificationChannel;
        expect(channel.id, NotificationNotifDataSource.channelId);
        expect(channel.name, 'General');
        expect(channel.importance, Importance.high);
      },
    );

    test(
      'NTF-6.1: a tap on a notification with a route emits the route',
      () async {
        await dataSource.initialize(channelName: 'General');
        final onResponse =
            verify(
                  () => plugin.initialize(
                    settings: any(named: 'settings'),
                    onDidReceiveNotificationResponse: captureAny(
                      named: 'onDidReceiveNotificationResponse',
                    ),
                  ),
                ).captured.single
                as DidReceiveNotificationResponseCallback;
        final routes = <String>[];
        final subscription = dataSource.tappedRoutes.listen(routes.add);
        addTearDown(subscription.cancel);

        onResponse(
          const NotificationResponse(
            notificationResponseType:
                NotificationResponseType.selectedNotification,
            payload: '/character-list/1',
          ),
        );
        onResponse(
          const NotificationResponse(
            notificationResponseType:
                NotificationResponseType.selectedNotification,
          ),
        );
        await pumpEventQueue();

        expect(routes, ['/character-list/1']);
      },
    );

    test('NTF-4.1: show uses the general channel, the route as payload and a '
        'new id each time', () async {
      when(
        () => plugin.show(
          id: any(named: 'id'),
          title: any(named: 'title'),
          body: any(named: 'body'),
          notificationDetails: any(named: 'notificationDetails'),
          payload: any(named: 'payload'),
        ),
      ).thenAnswer((_) async {});
      await dataSource.initialize(channelName: 'General');

      await dataSource.show(title: 'Hi', body: 'There', route: '/settings');
      await dataSource.show(title: 'Again');

      final calls = verify(
        () => plugin.show(
          id: captureAny(named: 'id'),
          title: captureAny(named: 'title'),
          body: captureAny(named: 'body'),
          notificationDetails: captureAny(named: 'notificationDetails'),
          payload: captureAny(named: 'payload'),
        ),
      ).captured;
      // Captured in argument order, five per call.
      expect(calls[0], 0);
      expect(calls[1], 'Hi');
      expect(calls[2], 'There');
      expect(calls[4], '/settings');
      final details = (calls[3] as NotificationDetails).android!;
      expect(details.channelId, NotificationNotifDataSource.channelId);
      expect(details.channelName, 'General');
      expect(calls[5], 1);
      expect(calls[9], isNull);
    });

    test(
      'NTF-6.2: launchRoute is the payload of a launch by a notification',
      () async {
        when(plugin.getNotificationAppLaunchDetails).thenAnswer(
          (_) async => const NotificationAppLaunchDetails(
            true,
            notificationResponse: NotificationResponse(
              notificationResponseType:
                  NotificationResponseType.selectedNotification,
              payload: '/character-list/2',
            ),
          ),
        );

        expect(await dataSource.launchRoute(), '/character-list/2');
      },
    );

    test('launchRoute is null when no notification launched the app', () async {
      when(plugin.getNotificationAppLaunchDetails).thenAnswer(
        (_) async => const NotificationAppLaunchDetails(
          false,
          notificationResponse: NotificationResponse(
            notificationResponseType:
                NotificationResponseType.selectedNotification,
            payload: '/character-list/2',
          ),
        ),
      );

      expect(await dataSource.launchRoute(), isNull);
    });
  });

  test('on iOS every call does nothing', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;

    await dataSource.initialize(channelName: 'General');
    await dataSource.show(title: 'Hi');

    expect(await dataSource.launchRoute(), isNull);
    verifyZeroInteractions(plugin);
  });
}
