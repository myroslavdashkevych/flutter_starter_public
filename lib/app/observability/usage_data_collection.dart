import 'dart:async';

import 'package:flutter_starter/domain/use_case/analytics/set_analytics_collection_use_case.dart';
import 'package:flutter_starter/domain/use_case/crash_reporting/set_crash_reporting_collection_use_case.dart';
import 'package:flutter_starter/presentation/settings/bloc/settings_bloc.dart';
import 'package:flutter_starter/presentation/settings/bloc/settings_state.dart';

/// Applies the "Share usage data" setting to analytics and crash reporting
/// now and on every change. Collection runs only when [collectionAllowed] and
/// the setting are both true.
Future<StreamSubscription<SettingsState>> syncUsageDataCollection({
  required SettingsBloc settingsBloc,
  required bool collectionAllowed,
  required SetAnalyticsCollectionUseCase setAnalyticsCollection,
  required SetCrashReportingCollectionUseCase setCrashReportingCollection,
}) async {
  Future<void> apply(bool sharing) {
    final enabled = collectionAllowed && sharing;
    return Future.wait([
      setAnalyticsCollection((enabled: enabled)),
      setCrashReportingCollection((enabled: enabled)),
    ]);
  }

  var current = settingsBloc.state.settings.usageDataSharing;
  await apply(current);
  return settingsBloc.stream.listen((state) {
    final sharing = state.settings.usageDataSharing;
    if (sharing == current) return;
    current = sharing;
    unawaited(apply(sharing));
  });
}
