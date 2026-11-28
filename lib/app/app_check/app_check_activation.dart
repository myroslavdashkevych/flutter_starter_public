import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter_starter/app/config/app_config.dart';
import 'package:flutter_starter/app/config/flavor.dart';

/// Activates App Check when the flavor config enables it
/// (doc/spec/security.md, Release hardening). Runs right after
/// `Firebase.initializeApp`, so every later Firebase request carries a token.
Future<void> activateAppCheck(AppConfig config, FirebaseAppCheck appCheck) {
  if (!config.appCheckEnabled) return Future.value();
  return switch (config.flavor) {
    // Emulators, simulators and CI cannot attest; their debug tokens are
    // registered in the console (doc/guide/setup.md, App Check).
    Flavor.dev => appCheck.activate(
      providerAndroid: const AndroidDebugProvider(),
      providerApple: const AppleDebugProvider(),
    ),
    Flavor.prod => appCheck.activate(
      providerAndroid: const AndroidPlayIntegrityProvider(),
      providerApple: const AppleAppAttestWithDeviceCheckFallbackProvider(),
    ),
  };
}
