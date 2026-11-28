import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/analytics_event.dart';
import 'package:flutter_starter/domain/repository/analytics_repository.dart';

/// Records what is sent, in order. Events compare by value, so `expect`
/// matches them directly.
class FakeAnalyticsRepository implements AnalyticsRepository {
  final events = <AnalyticsEvent>[];
  final screens = <String>[];
  bool? collectionEnabled;

  @override
  Future<Result<void>> setCollectionEnabled(bool enabled) async {
    collectionEnabled = enabled;
    return const Ok(null);
  }

  @override
  Future<Result<void>> logEvent(AnalyticsEvent event) async {
    events.add(event);
    return const Ok(null);
  }

  @override
  Future<Result<void>> logScreenView(String name) async {
    screens.add(name);
    return const Ok(null);
  }
}
