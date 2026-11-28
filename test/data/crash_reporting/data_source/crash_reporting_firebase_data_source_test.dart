import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter_starter/data/crash_reporting/data_source/crash_reporting_firebase_data_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockFirebaseCrashlytics extends Mock implements FirebaseCrashlytics {}

void main() {
  late _MockFirebaseCrashlytics crashlytics;
  late CrashReportingFirebaseDataSource dataSource;

  setUp(() {
    crashlytics = _MockFirebaseCrashlytics();
    dataSource = CrashReportingFirebaseDataSource(crashlytics);
  });

  void stubRecordError() {
    when(
      () => crashlytics.recordError(
        any<Object>(),
        any(),
        reason: any<Object?>(named: 'reason'),
        information: any(named: 'information'),
        printDetails: any(named: 'printDetails'),
        fatal: any(named: 'fatal'),
      ),
    ).thenAnswer((_) async {});
  }

  setUpAll(() => registerFallbackValue(StackTrace.empty));

  test('setCollectionEnabled reaches the SDK', () async {
    when(() => crashlytics.setCrashlyticsCollectionEnabled(true))
        .thenAnswer((_) async {});

    await dataSource.setCollectionEnabled(true);

    verify(() => crashlytics.setCrashlyticsCollectionEnabled(true)).called(1);
  });

  group('with collection turned off', () {
    setUp(() {
      when(() => crashlytics.setCrashlyticsCollectionEnabled(false))
          .thenAnswer((_) async {});
      when(() => crashlytics.deleteUnsentReports()).thenAnswer((_) async {});
    });

    test('deletes the reports stored on the device', () async {
      await dataSource.setCollectionEnabled(false);

      verifyInOrder([
        () => crashlytics.setCrashlyticsCollectionEnabled(false),
        () => crashlytics.deleteUnsentReports(),
      ]);
    });

    test('drops errors right away, and sends them once on again', () async {
      when(() => crashlytics.setCrashlyticsCollectionEnabled(true))
          .thenAnswer((_) async {});
      stubRecordError();

      await dataSource.setCollectionEnabled(false);
      await dataSource.recordError(StateError('dropped'), StackTrace.empty);
      verifyNever(
        () => crashlytics.recordError(
          any<Object>(),
          any(),
          reason: any<Object?>(named: 'reason'),
          information: any(named: 'information'),
          printDetails: any(named: 'printDetails'),
          fatal: any(named: 'fatal'),
        ),
      );

      await dataSource.setCollectionEnabled(true);
      await dataSource.recordError(StateError('sent'), StackTrace.empty);
      verify(
        () => crashlytics.recordError(
          any<Object>(),
          any(),
          reason: any<Object?>(named: 'reason'),
          information: any(named: 'information'),
          printDetails: any(named: 'printDetails'),
          fatal: any(named: 'fatal'),
        ),
      ).called(1);
    });
  });

  test('OBS-2.1, OBS-2.2: setUserId sets the id, and null clears it', () async {
    when(() => crashlytics.setUserIdentifier(any())).thenAnswer((_) async {});

    await dataSource.setUserId('user-1');
    await dataSource.setUserId(null);

    verifyInOrder([
      () => crashlytics.setUserIdentifier('user-1'),
      () => crashlytics.setUserIdentifier(''),
    ]);
  });

  test('recordError passes the error and the fatal flag', () async {
    stubRecordError();
    final error = StateError('boom');

    await dataSource.recordError(
      error,
      StackTrace.empty,
      reason: 'While testing',
      fatal: true,
    );

    verify(
      () => crashlytics.recordError(
        error,
        StackTrace.empty,
        reason: 'While testing',
        printDetails: false,
        fatal: true,
      ),
    ).called(1);
  });
}
