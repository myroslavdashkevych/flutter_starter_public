import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter_starter/app/app_check/app_check_activation.dart';
import 'package:flutter_starter/app/config/app_config.dart';
import 'package:flutter_starter/app/config/flavor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helper/mock.dart';

void main() {
  late MockFirebaseAppCheck appCheck;

  AppConfig config(Flavor flavor, {required bool enabled}) => AppConfig(
    flavor: flavor,
    rickAndMortyApiBaseUrl: '',
    backendBaseUrl: '',
    characterCacheTtlMinutes: 30,
    privacyPolicyUrl: '',
    usageDataSharingDefault: true,
    appCheckEnabled: enabled,
  );

  List<Object?> activatedProviders() => verify(
    () => appCheck.activate(
      providerAndroid: captureAny(named: 'providerAndroid'),
      providerApple: captureAny(named: 'providerApple'),
    ),
  ).captured;

  setUpAll(registerFallbackValues);

  setUp(() {
    appCheck = MockFirebaseAppCheck();
    when(
      () => appCheck.activate(
        providerAndroid: any(named: 'providerAndroid'),
        providerApple: any(named: 'providerApple'),
      ),
    ).thenAnswer((_) async {});
  });

  test('does not activate when the flag is off', () async {
    for (final flavor in Flavor.values) {
      await activateAppCheck(config(flavor, enabled: false), appCheck);
    }

    verifyNever(
      () => appCheck.activate(
        providerAndroid: any(named: 'providerAndroid'),
        providerApple: any(named: 'providerApple'),
      ),
    );
  });

  test('dev uses the debug providers', () async {
    await activateAppCheck(config(Flavor.dev, enabled: true), appCheck);

    expect(activatedProviders(), [
      isA<AndroidDebugProvider>(),
      isA<AppleDebugProvider>(),
    ]);
  });

  test(
    'prod uses Play Integrity and App Attest with DeviceCheck fallback',
    () async {
      await activateAppCheck(config(Flavor.prod, enabled: true), appCheck);

      expect(activatedProviders(), [
        isA<AndroidPlayIntegrityProvider>(),
        isA<AppleAppAttestWithDeviceCheckFallbackProvider>(),
      ]);
    },
  );
}
