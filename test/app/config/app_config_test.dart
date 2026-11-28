import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_starter/app/config/app_config.dart';
import 'package:flutter_starter/app/config/flavor.dart';
import 'package:flutter_starter/domain/entity/sign_in_method.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fromEnvironment keeps the flavor and defaults the cache TTL', () {
    final config = AppConfig.fromEnvironment(Flavor.prod);

    expect(config.flavor, Flavor.prod);
    expect(config.characterCacheTtlMinutes, 30);
  });

  for (final file in ['config/dev.json', 'config/prod.json']) {
    test('$file defines every value AppConfig reads', () {
      final values =
          jsonDecode(File(file).readAsStringSync()) as Map<String, dynamic>;

      expect(values.keys, {
        'RICK_AND_MORTY_API_BASE_URL',
        'BACKEND_BASE_URL',
        'CHARACTER_CACHE_TTL_MINUTES',
        'PRIVACY_POLICY_URL',
        'USAGE_DATA_SHARING_DEFAULT',
        'AUTH_GOOGLE_ENABLED',
        'AUTH_APPLE_ENABLED',
        'APP_CHECK_ENABLED',
      });
    });
  }

  group('signInProviders', () {
    AppConfig config({required bool google, required bool apple}) => AppConfig(
      flavor: Flavor.dev,
      rickAndMortyApiBaseUrl: '',
      backendBaseUrl: '',
      characterCacheTtlMinutes: 30,
      privacyPolicyUrl: '',
      usageDataSharingDefault: false,
      authGoogleEnabled: google,
      authAppleEnabled: apple,
    );

    test('AUTH-9.1, AUTH-9.2: Google when enabled, on both platforms', () {
      for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
        expect(config(google: true, apple: false).signInProviders(platform), {
          SignInMethod.google,
        });
        expect(
          config(google: false, apple: false).signInProviders(platform),
          isEmpty,
        );
      }
    });

    test('AUTH-9.3, AUTH-9.4: Apple only on iOS and when enabled', () {
      final both = config(google: true, apple: true);

      expect(both.signInProviders(TargetPlatform.iOS), {
        SignInMethod.apple,
        SignInMethod.google,
      });
      expect(both.signInProviders(TargetPlatform.android), {
        SignInMethod.google,
      });
      expect(
        config(google: false, apple: false).signInProviders(TargetPlatform.iOS),
        isEmpty,
      );
    });
  });

  test('both flavors enable Google and keep Apple off', () {
    for (final file in ['config/dev.json', 'config/prod.json']) {
      final values =
          jsonDecode(File(file).readAsStringSync()) as Map<String, dynamic>;

      expect(values['AUTH_GOOGLE_ENABLED'], isTrue, reason: file);
      expect(values['AUTH_APPLE_ENABLED'], isFalse, reason: file);
    }
  });

  test('both flavors keep App Check off', () {
    for (final file in ['config/dev.json', 'config/prod.json']) {
      final values =
          jsonDecode(File(file).readAsStringSync()) as Map<String, dynamic>;

      expect(values['APP_CHECK_ENABLED'], isFalse, reason: file);
    }
  });

  test('SET-9.4: both flavors open the same privacy policy page', () {
    final urls = ['config/dev.json', 'config/prod.json'].map((file) {
      final values =
          jsonDecode(File(file).readAsStringSync()) as Map<String, dynamic>;
      return values['PRIVACY_POLICY_URL'];
    }).toSet();

    expect(urls, hasLength(1));
  });
}
