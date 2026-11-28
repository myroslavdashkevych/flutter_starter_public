import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:injectable/injectable.dart';

@lazySingleton
class CrashReportingFirebaseDataSource {
  CrashReportingFirebaseDataSource(this._crashlytics);

  final FirebaseCrashlytics _crashlytics;

  // Crashlytics applies `false` only from the next run of the app, so errors
  // are dropped here to stop reporting right away.
  bool _collectionEnabled = true;

  Future<void> setCollectionEnabled(bool enabled) async {
    _collectionEnabled = enabled;
    await _crashlytics.setCrashlyticsCollectionEnabled(enabled);
    // Reports stored while collection is off must not be sent if it is turned
    // on later.
    if (!enabled) await _crashlytics.deleteUnsentReports();
  }

  // Crashlytics has no call to clear the identifier: an empty one replaces it.
  Future<void> setUserId(String? id) =>
      _crashlytics.setUserIdentifier(id ?? '');

  Future<void> recordError(
    Object error,
    StackTrace? stackTrace, {
    String? reason,
    Iterable<Object> information = const [],
    bool fatal = false,
  }) async {
    if (!_collectionEnabled) return;
    await _crashlytics.recordError(
      error,
      stackTrace,
      reason: reason,
      information: information,
      printDetails: false,
      fatal: fatal,
    );
  }
}
