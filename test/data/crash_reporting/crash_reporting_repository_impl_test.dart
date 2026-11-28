import 'package:flutter_starter/data/crash_reporting/crash_reporting_repository_impl.dart';
import 'package:flutter_starter/data/crash_reporting/data_source/crash_reporting_firebase_data_source.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:talker/talker.dart';

class _MockDataSource extends Mock
    implements CrashReportingFirebaseDataSource {}

void main() {
  late _MockDataSource dataSource;
  late Talker talker;
  late CrashReportingRepositoryImpl repository;

  setUp(() {
    dataSource = _MockDataSource();
    talker = Talker(settings: TalkerSettings(useConsoleLogs: false));
    repository = CrashReportingRepositoryImpl(dataSource, talker);
  });

  setUpAll(() => registerFallbackValue(StackTrace.empty));

  void stubRecordError(Future<void> Function() answer) {
    when(
      () => dataSource.recordError(
        any<Object>(),
        any(),
        reason: any(named: 'reason'),
        information: any(named: 'information'),
        fatal: any(named: 'fatal'),
      ),
    ).thenAnswer((_) => answer());
  }

  test('recordError passes the error, the reason and the fatal flag', () async {
    stubRecordError(() async {});
    final error = StateError('boom');

    final result = await repository.recordError(
      error,
      StackTrace.empty,
      reason: 'While testing',
      fatal: true,
    );

    expect(result, const Ok<void>(null));
    verify(
      () => dataSource.recordError(
        error,
        StackTrace.empty,
        reason: 'While testing',
        fatal: true,
      ),
    ).called(1);
  });

  test('OBS-2.1: setUserId reaches the data source', () async {
    when(() => dataSource.setUserId(any())).thenAnswer((_) async {});

    expect(await repository.setUserId('user-1'), const Ok<void>(null));
    expect(await repository.setUserId(null), const Ok<void>(null));

    verifyInOrder([
      () => dataSource.setUserId('user-1'),
      () => dataSource.setUserId(null),
    ]);
  });

  test('setCollectionEnabled reaches the data source', () async {
    when(() => dataSource.setCollectionEnabled(false)).thenAnswer((_) async {});

    expect(await repository.setCollectionEnabled(false), const Ok<void>(null));

    verify(() => dataSource.setCollectionEnabled(false)).called(1);
  });

  test(
    'a failure to report is logged once and returned as unexpected',
    () async {
      stubRecordError(() async => throw Exception('channel'));

      final result = await repository.recordError(
        StateError('boom'),
        StackTrace.empty,
      );

      expect(result, const Err<void>(Failure.unexpected()));
      expect(talker.history, hasLength(1));
    },
  );
}
