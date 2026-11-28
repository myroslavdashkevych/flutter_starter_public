import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:injectable/injectable.dart';

@lazySingleton
class AnalyticsFirebaseDataSource {
  AnalyticsFirebaseDataSource(this._analytics);

  final FirebaseAnalytics _analytics;

  Future<void> setCollectionEnabled(bool enabled) =>
      _analytics.setAnalyticsCollectionEnabled(enabled);

  Future<void> logEvent({
    required String name,
    Map<String, Object>? parameters,
  }) => _analytics.logEvent(name: name, parameters: parameters);

  Future<void> logScreenView(String name) =>
      _analytics.logScreenView(screenName: name);
}
