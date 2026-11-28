import 'package:flutter/foundation.dart';
import 'package:flutter_starter/app/config/flavor.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';

class AppConfig {
  const AppConfig({
    required this.flavor,
    required this.rickAndMortyApiBaseUrl,
    required this.backendBaseUrl,
    required this.characterCacheTtlMinutes,
    required this.privacyPolicyUrl,
    required this.usageDataSharingDefault,
    this._authGoogleEnabled = false,
    this._authAppleEnabled = false,
    this.appCheckEnabled = false,
  });

  /// Reads the values passed with `--dart-define-from-file`.
  factory AppConfig.fromEnvironment(Flavor flavor) => AppConfig(
    flavor: flavor,
    rickAndMortyApiBaseUrl: const String.fromEnvironment(
      'RICK_AND_MORTY_API_BASE_URL',
    ),
    backendBaseUrl: const String.fromEnvironment('BACKEND_BASE_URL'),
    characterCacheTtlMinutes: const int.fromEnvironment(
      'CHARACTER_CACHE_TTL_MINUTES',
      defaultValue: 30,
    ),
    privacyPolicyUrl: const String.fromEnvironment('PRIVACY_POLICY_URL'),
    usageDataSharingDefault: const bool.fromEnvironment(
      'USAGE_DATA_SHARING_DEFAULT',
    ),
    authGoogleEnabled: const bool.fromEnvironment('AUTH_GOOGLE_ENABLED'),
    authAppleEnabled: const bool.fromEnvironment('AUTH_APPLE_ENABLED'),
    appCheckEnabled: const bool.fromEnvironment('APP_CHECK_ENABLED'),
  );

  final Flavor flavor;
  final String rickAndMortyApiBaseUrl;
  final String backendBaseUrl;
  final int characterCacheTtlMinutes;
  final String privacyPolicyUrl;
  final bool usageDataSharingDefault;

  /// Shows "Continue with Google" on the sign-in page (AUTH-9).
  final bool _authGoogleEnabled;

  /// Shows "Continue with Apple" on iOS (AUTH-9). Needs an Apple Developer
  /// Program membership (doc/guide/setup.md, Enable Sign in with Apple).
  final bool _authAppleEnabled;

  /// Activates Firebase App Check at startup. Needs console setup per project
  /// and platform (doc/guide/setup.md, App Check).
  final bool appCheckEnabled;

  /// The Google and Apple sign-in buttons for [platform] (AUTH-9): Apple only
  /// on iOS.
  Set<SignInMethod> signInProviders(TargetPlatform platform) => {
    if (_authAppleEnabled && platform == TargetPlatform.iOS) SignInMethod.apple,
    if (_authGoogleEnabled) SignInMethod.google,
  };
}
