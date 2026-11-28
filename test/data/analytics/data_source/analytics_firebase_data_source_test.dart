import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter_starter/data/analytics/data_source/analytics_firebase_data_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockFirebaseAnalytics extends Mock implements FirebaseAnalytics {}

void main() {
  late _MockFirebaseAnalytics analytics;
  late AnalyticsFirebaseDataSource dataSource;

  setUp(() {
    analytics = _MockFirebaseAnalytics();
    dataSource = AnalyticsFirebaseDataSource(analytics);
  });

  test('setCollectionEnabled reaches the SDK', () async {
    when(() => analytics.setAnalyticsCollectionEnabled(false))
        .thenAnswer((_) async {});

    await dataSource.setCollectionEnabled(false);

    verify(() => analytics.setAnalyticsCollectionEnabled(false)).called(1);
  });

  test('logEvent sends the name and parameters', () async {
    when(
      () => analytics.logEvent(
        name: any(named: 'name'),
        parameters: any(named: 'parameters'),
      ),
    ).thenAnswer((_) async {});

    await dataSource.logEvent(name: 'search', parameters: {'search_term': 'a'});

    verify(
      () =>
          analytics.logEvent(name: 'search', parameters: {'search_term': 'a'}),
    ).called(1);
  });

  test('logScreenView sends the screen name', () async {
    when(() => analytics.logScreenView(screenName: 'character_list'))
        .thenAnswer((_) async {});

    await dataSource.logScreenView('character_list');

    verify(() => analytics.logScreenView(screenName: 'character_list'))
        .called(1);
  });
}
