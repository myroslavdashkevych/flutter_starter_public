import 'package:flutter_starter/data/analytics/analytics_repository_impl.dart';
import 'package:flutter_starter/data/analytics/data_source/analytics_firebase_data_source.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/failure.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/analytics_event.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:talker/talker.dart';

class _MockDataSource extends Mock implements AnalyticsFirebaseDataSource {}

void main() {
  late _MockDataSource dataSource;
  late Talker talker;
  late AnalyticsRepositoryImpl repository;

  setUp(() {
    dataSource = _MockDataSource();
    talker = Talker(settings: TalkerSettings(useConsoleLogs: false));
    repository = AnalyticsRepositoryImpl(dataSource, talker);
  });

  void stubLogEvent(Future<void> Function() answer) {
    when(
      () => dataSource.logEvent(
        name: any(named: 'name'),
        parameters: any(named: 'parameters'),
      ),
    ).thenAnswer((_) => answer());
  }

  test('OBS-5.1: logEvent sends the mapped event', () async {
    stubLogEvent(() async {});

    final result = await repository.logEvent(
      const AnalyticsEvent.searched(term: 'rick'),
    );

    expect(result, const Ok<void>(null));
    verify(
      () => dataSource.logEvent(
        name: 'search',
        parameters: {'search_term': 'rick'},
      ),
    ).called(1);
  });

  test(
    'setCollectionEnabled and logScreenView reach the data source',
    () async {
      when(() => dataSource.setCollectionEnabled(false))
          .thenAnswer((_) async {});
      when(() => dataSource.logScreenView('settings')).thenAnswer((_) async {});

      expect(
        await repository.setCollectionEnabled(false),
        const Ok<void>(null),
      );
      expect(await repository.logScreenView('settings'), const Ok<void>(null));

      verify(() => dataSource.setCollectionEnabled(false)).called(1);
      verify(() => dataSource.logScreenView('settings')).called(1);
    },
  );

  test('a failure is logged once and returned as unexpected', () async {
    stubLogEvent(() async => throw Exception('offline'));

    final result = await repository.logEvent(
      const AnalyticsEvent.accountDeleted(),
    );

    expect(result, const Err<void>(Failure.unexpected()));
    expect(talker.history, hasLength(1));
  });
}
