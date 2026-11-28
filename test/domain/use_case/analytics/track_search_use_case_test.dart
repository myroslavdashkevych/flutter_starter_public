import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/analytics_event.dart';
import 'package:flutter_starter/domain/use_case/analytics/track_search_use_case.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helper/fake_analytics_repository.dart';

void main() {
  test('CHR-17.1: sends search with the term', () async {
    final analytics = FakeAnalyticsRepository();

    final result = await TrackSearchUseCase(analytics)((term: 'rick'));

    expect(result, isA<Ok<void>>());
    expect(analytics.events, [const AnalyticsEvent.searched(term: 'rick')]);
  });
}
