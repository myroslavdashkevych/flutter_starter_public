import 'package:flutter_starter/app/observability/usage_data_collection.dart';
import 'package:flutter_starter/domain/_shared/wrapper/result/result.dart';
import 'package:flutter_starter/domain/entity/settings.dart';
import 'package:flutter_starter/domain/use_case/analytics/set_analytics_collection_use_case.dart';
import 'package:flutter_starter/domain/use_case/crash_reporting/set_crash_reporting_collection_use_case.dart';
import 'package:flutter_starter/domain/use_case/settings/load_settings_use_case.dart';
import 'package:flutter_starter/domain/use_case/settings/save_settings_use_case.dart';
import 'package:flutter_starter/presentation/settings/bloc/settings_bloc.dart';
import 'package:flutter_starter/presentation/settings/bloc/settings_event.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helper/fake_analytics_repository.dart';
import '../../helper/fake_crash_reporting_repository.dart';
import '../../helper/mock.dart';

void main() {
  late MockSettingsRepository repository;
  late SettingsBloc settingsBloc;
  late FakeCrashReportingRepository crashReporting;
  late FakeAnalyticsRepository analytics;

  setUpAll(registerFallbackValues);

  setUp(() {
    repository = MockSettingsRepository();
    when(() => repository.save(any())).thenAnswer((_) async => const Ok(null));
    settingsBloc = SettingsBloc(
      LoadSettingsUseCase(repository),
      SaveSettingsUseCase(repository),
    );
    crashReporting = FakeCrashReportingRepository();
    analytics = FakeAnalyticsRepository();
    addTearDown(settingsBloc.close);
  });

  Future<void> sync({required bool collectionAllowed}) async {
    final subscription = await syncUsageDataCollection(
      settingsBloc: settingsBloc,
      collectionAllowed: collectionAllowed,
      setAnalyticsCollection: SetAnalyticsCollectionUseCase(analytics),
      setCrashReportingCollection: SetCrashReportingCollectionUseCase(
        crashReporting,
      ),
    );
    addTearDown(subscription.cancel);
  }

  void expectCollection({required bool enabled}) {
    expect(crashReporting.collectionEnabled, enabled);
    expect(analytics.collectionEnabled, enabled);
  }

  Future<void> loadSetting({required bool sharing}) async {
    when(() => repository.load())
        .thenAnswer((_) async => Ok(Settings(usageDataSharing: sharing)));
    settingsBloc.add(const SettingsLoadRequested());
    await settingsBloc.stream.firstWhere((state) => state.isLoaded);
  }

  Future<void> change(SettingsEvent event) async {
    settingsBloc.add(event);
    await pumpEventQueue();
  }

  test(
    'SET-7.3: on start, collects when the rule and the setting allow it',
    () async {
      await loadSetting(sharing: true);

      await sync(collectionAllowed: true);

      expectCollection(enabled: true);
    },
  );

  test('SET-7.1: on start, a setting turned off stops collection', () async {
    await loadSetting(sharing: false);

    await sync(collectionAllowed: true);

    expectCollection(enabled: false);
  });

  test('SET-7.2: the rule wins over a setting turned on', () async {
    await loadSetting(sharing: true);

    await sync(collectionAllowed: false);

    expectCollection(enabled: false);
  });

  test('SET-7.1: a change applies right away, in both directions', () async {
    await loadSetting(sharing: true);
    await sync(collectionAllowed: true);

    await change(const SettingsUsageDataSharingChanged(false));
    expectCollection(enabled: false);

    await change(const SettingsUsageDataSharingChanged(true));
    expectCollection(enabled: true);
  });

  test('SET-7.2: turning the setting on does not override the rule', () async {
    await loadSetting(sharing: false);
    await sync(collectionAllowed: false);
    // Cleared, so the check below sees the value the change applied.
    crashReporting.collectionEnabled = null;
    analytics.collectionEnabled = null;

    await change(const SettingsUsageDataSharingChanged(true));

    expectCollection(enabled: false);
  });

  test('other settings do not touch collection', () async {
    await loadSetting(sharing: true);
    await sync(collectionAllowed: true);
    crashReporting.collectionEnabled = null;
    analytics.collectionEnabled = null;

    await change(const SettingsThemeChanged(ThemePreference.dark));

    expect(crashReporting.collectionEnabled, isNull);
    expect(analytics.collectionEnabled, isNull);
  });
}
