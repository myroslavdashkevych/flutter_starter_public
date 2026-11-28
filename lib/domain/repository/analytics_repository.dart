import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/analytics_event.dart';

abstract interface class AnalyticsRepository {
  /// Turns sending analytics data on or off.
  Future<Result<void>> setCollectionEnabled(bool enabled);

  Future<Result<void>> logEvent(AnalyticsEvent event);

  Future<Result<void>> logScreenView(String name);
}
