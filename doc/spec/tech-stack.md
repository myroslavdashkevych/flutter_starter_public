# Tech Stack

**Here:** the approved dependencies with their purpose, the core choices with their reasons,
the toolchain the starter was last verified with, compatibility notes (why a version is held
back or what an upgrade needs), deferred and excluded packages.

**Not here:** version constraints (`pubspec.yaml`) and resolved versions (`pubspec.lock`); how
a dependency change is approved (`CLAUDE.md`, Safety); which layer may
import a package ([architecture.md](architecture.md), External packages).

## 1. Runtime dependencies

| Package | Purpose |
|---|---|
| `flutter_bloc` | State management |
| `bloc_concurrency` | Event transformers: `sequential`, `droppable`, `restartable`, `concurrent` |
| `stream_transform` | `debounce` and `switchMap` for the search event transformer; `switchMap` and `startWith` in domain use cases that follow the current user |
| `get_it` | Service locator / DI container |
| `injectable` | DI annotations |
| `go_router` | Navigation, redirects, in-app routes from notifications |
| `dio` | HTTP client |
| `retrofit` | Declarative API clients on top of Dio |
| `freezed_annotation` | Immutable models and unions |
| `json_annotation` | JSON annotations |
| `hive_ce` | Local API response cache and favorites |
| `hive_ce_flutter` | Hive Flutter integration |
| `shared_preferences` | Settings (`SharedPreferencesAsync`) |
| `intl` | Constraint `any`: pinned by `flutter_localizations` |
| `talker` | Logging and error handling |
| `talker_flutter` | `TalkerScreen`, Flutter integration |
| `talker_bloc_logger` | Bloc logging |
| `talker_dio_logger` | HTTP logging |
| `firebase_core` | Firebase |
| `firebase_auth` | Authentication: email and password, Google (with `google_sign_in`) and Apple |
| `google_sign_in` | Google ID token for Firebase Auth on Android and iOS |
| `firebase_crashlytics` | Crash reporting |
| `firebase_analytics` | Analytics |
| `firebase_messaging` | Push notifications |
| `firebase_app_check` | Attests Firebase requests (App Check); off by default |
| `flutter_local_notifications` | Foreground notifications on Android |
| `material_ui` | Material widgets, theme and Material localizations, moved out of the Flutter SDK |
| `cached_network_image_ce` | Cached network images (Hive-backed) |
| `package_info_plus` | App version on the settings page |
| `url_launcher` | Opens the privacy policy in the in-app browser |

SDK packages: `flutter`, `flutter_localizations`.

`cupertino_icons` from the Flutter project template is removed: the app uses Material
`Icons` only. Add it back if a project needs `CupertinoIcons`.

## 2. Dev dependencies

| Package | Purpose |
|---|---|
| `flutter_lints` | Base lint set (extended in `analysis_options.yaml`) |
| `build_runner` | Code generation runner |
| `freezed` | Generator for freezed |
| `json_serializable` | JSON generator |
| `injectable_generator` | DI generator |
| `retrofit_generator` | API client generator |
| `go_router_builder` | Typed routes generator |
| `mocktail` | Mocks without codegen |
| `bloc_test` | Bloc tests |
| `fake_async` | Fake time in unit and Bloc tests (debounces) |
| `flutter_native_splash` | Native splash generator, dev-only: it writes platform files once and the app has no runtime dependency on it |
| `flutter_launcher_icons` | Launcher icons per flavor, dev-only: it writes platform files and the app has no runtime dependency on it |

SDK packages: `flutter_test`.

## 3. Core choices

Packages that shape the architecture, where another package could have been chosen. A
project that replaces one edits its row in the same change. `—` means no trigger is known.

| Choice | Why | Not chosen | Revisit when |
|---|---|---|---|
| `flutter_bloc` + `bloc_concurrency` | Every state change is an event, so each handler states its concurrency policy with a transformer ([architecture.md](architecture.md), State management), events are logged by `talker_bloc_logger`, and `bloc_test` checks transitions | Riverpod; `Cubit` (no events, so no transformers) | Only for the whole app: a second state library beside it splits the patterns |
| `get_it` + `injectable` | Classes take plain constructor parameters and never see the container; registration is generated from annotations next to each class | Riverpod providers as DI; wiring by hand in `app/` | — |
| `go_router` + `go_router_builder` | Typed routes that take ids, a top-level redirect, and a stateful shell route for the bottom navigation ([architecture.md](architecture.md), Routing) | `auto_route`; Navigator 2.0 by hand | — |
| `dio` + `retrofit` | Interceptors carry the token refresh, the retry and the logs ([implementation/network.md](implementation/network.md)); tests fake its `HttpClientAdapter`; retrofit generates the clients | `http`; `chopper` | — |
| `hive_ce` | Records are JSON strings read by key, with no queries, so a key-value store without an SQL schema is enough ([architecture.md](architecture.md), Local storage). The community edition, because the original `hive` has had no stable release since 2.2.3 (pub.dev, checked 2026-12-07) | `hive`; `drift`, `sqflite` | Data needs queries, relations or sorting in storage: `drift` |
| `talker` | One logger for the app, Dio and Bloc, with an in-app log screen in the dev flavor (SCR-10) | `logger`; `package:logging` | — |
| `freezed` + `json_serializable` | Sealed unions for states and failures with exhaustive `switch`, and generated JSON for DTOs | `dart_mappable`; Dart records and classes by hand | — |

## 4. Verified toolchain

Verified on 2026-12-05: every command step of [doc/workflow.md](../workflow.md),
Verification, passed on this Flutter version. Those steps do not build the app, so the
Android and iOS rows are what the repository and the developer's machine set on that date,
not a build made on it. The compatibility notes below and the version-dependent values in
[guide/setup.md](../guide/setup.md) hold for this toolchain.

`.fvmrc` tracks `stable` ([guide/setup.md](../guide/setup.md), FVM), so a newer Flutter may
already be in use; `tool/check_setup.dart` warns about it ([guide/ci.md](../guide/ci.md),
Workflow). Update the table in the change that runs the Verification on a new
Flutter version or changes a row. Dependabot updates none of these
versions ([guide/ci.md](../guide/ci.md), Dependabot).

| Tool | Version | Set by |
|---|---|---|
| Flutter | 3.50.2 | `.fvmrc` (`stable`) |
| Dart | 3.14.2 | Flutter |
| FVM | 4.3.1 | the developer's machine |
| Gradle | 9.5.0 | `android/gradle/wrapper/gradle-wrapper.properties` |
| Android Gradle Plugin | 9.3.1 | `android/settings.gradle.kts` |
| Kotlin | 2.4.20 | `android/settings.gradle.kts` |
| Google Services Gradle plugin | 4.4.4 | `android/settings.gradle.kts` |
| Crashlytics Gradle plugin | 3.0.7 | `android/settings.gradle.kts` |
| JDK | 17.0.12 | the developer's machine (`flutter config --jdk-dir`) |
| JVM target | 17 | `android/app/build.gradle.kts` |
| `desugar_jdk_libs` | 2.1.4 | `android/app/build.gradle.kts` |
| Android NDK | 28.2.13676358 | Flutter (`flutter.ndkVersion`) |
| Xcode | 27.2 | the developer's machine |
| iOS Swift packages | resolved versions | `ios/Runner.xcworkspace/xcshareddata/swiftpm/Package.resolved` |
| FlutterFire CLI | 1.4.1 | the developer's machine ([guide/setup.md](../guide/setup.md), Firebase) |
| libwebp (`cwebp`) | 1.6.0 | the developer's machine ([guide/setup.md](../guide/setup.md), Design mockups) |
| chrome-headless-shell | 158.0.8127.107 | the developer's machine ([guide/setup.md](../guide/setup.md), Design mockups) |

Platform levels (`minSdk`, `compileSdk`, `targetSdk`, iOS deployment target):
[guide/setup.md](../guide/setup.md), Platforms.

## 5. Compatibility notes

- **`build_runner` is held back** at 2.16.x (resolved on the verified Flutter version:
  `build_runner` 2.16.1, `freezed` 4.0.3, analyzer 14.1.0). `build_runner` 2.17.1 moved to
  `build` 5, which `injectable_generator` (up to 3.1.3) does not support; 2.17.0 is retracted.
  Revisit when `injectable_generator` is upgraded.
- **material_ui** replaces `package:flutter/material.dart`, which the verified Flutter version
  reports as deprecated. From Flutter 3.50.2, gen-l10n imports `material_ui` in
  `lib/l10n/gen/app_localizations.dart`, so `l10n` may import it
  ([architecture.md](architecture.md), Import rules), and its `localizationsDelegates` no
  longer hold the legacy translations of `flutter_localizations`, so
  `appLocalizationsDelegates` lists them itself (checked 2026-12-05).
  Every `MaterialApp`, in the app and in tests, takes `appLocalizationsDelegates`
  (`presentation/_shared/l10n`): the translations of both libraries, because
  `material_ui` widgets do not read those of the legacy one. `talker_flutter`
  (`TalkerScreen`) still builds legacy widgets, so it keeps the legacy translations and
  the legacy default theme; `cached_network_image_ce` only imports the legacy library, and
  `hive_ce_flutter` imports both. `MaterialUiCompatibilityBridge` is not used: it is deprecated itself.
  Drop the legacy translations from `appLocalizationsDelegates` when `talker_flutter` has
  migrated.
- **freezed 4 breaking change:** the class rules are in
  [architecture.md](architecture.md), Entities and DTOs.
- **FlutterFire packages** are released together. Upgrade all six at once.
- **firebase_app_check 0.5** takes provider objects in `activate(providerAndroid:,
  providerApple:)`; the `androidProvider` and `appleProvider` enums were removed in 0.5.0
  (package changelog), while Firebase's Flutter guide and most examples online still use
  them. The default Apple provider is DeviceCheck, so App Attest is passed explicitly.
- **Kotlin Gradle Plugin warning:** the Android build warns that `firebase_analytics`,
  `firebase_auth`, `firebase_core` and `firebase_crashlytics` apply the Kotlin Gradle Plugin.
  Flutter says future versions will fail such builds, and `.fvmrc` tracks `stable`, so this
  can break without a repository change. These plugins are at their latest versions (checked
  on 2026-11-02), so the fix has to come from them. Setting `android.builtInKotlin=true` in
  `android/gradle.properties` was tried and reverted: the warning stayed, and the app crashed
  at startup with `ClassNotFoundException` for `ShareFileProvider` from `share_plus`. The
  cause of that crash is not established.
- **Talker packages** share one version. Upgrade them together.
- **bloc line:** `flutter_bloc 9`, `bloc_test 10` and `bloc_concurrency 0.3` all target
  `bloc 9`. `bloc` itself is a transitive dependency. Upgrade them together.
- **intl** stays `any`; `flutter_localizations` pins it per Flutter SDK.
- **flutter_launcher_icons** 0.14.4 limits `cli_util` to `^0.4.1`, so pub lowered
  `cli_util` (0.6.0 → 0.4.2) and `coverage` (1.16.0 → 1.15.1). Both are dev tooling only.
  If this blocks upgrades of other dev packages, remove it from `pubspec.yaml` and run the
  generator globally (`fvm dart pub global activate flutter_launcher_icons`). The generated
  icons are committed, so a permanent dependency is not needed.
- **google_sign_in 7** rewrote the API: `GoogleSignIn.instance` is a singleton,
  `initialize()` is awaited before any other call, authentication (`authenticate()`) and
  authorization (scopes, `authorizationClient`) are separate, and
  `GoogleSignInAccount.authentication.idToken` is synchronous. Most examples online use the
  6.x API. A configuration error on Android can look like a user cancel:
  [guide/troubleshooting.md](../guide/troubleshooting.md), By symptom.
- **Sign in with Apple** runs on iOS only ([product.md](product.md), Non-goals). It is not
  verified on a device: it needs an Apple Developer Program membership. Its code, including
  the cancel codes ([implementation/auth.md](implementation/auth.md), Data), follows the
  `firebase_auth` 7.1.0 source and docs (checked 2026-11-19) and is covered by tests with
  mocks; the credential state check talks to Apple through the app's own channel, not
  `firebase_auth`. What is left to check on a device:
  [implementation/auth.md](implementation/auth.md), Device checks.
- **flutter_local_notifications** requires Android core library desugaring even
  when scheduled notifications are not used (package README). It is enabled in
  `android/app/build.gradle.kts` (`desugar_jdk_libs` version from the package README).

## 6. Deferred

- `connectivity_plus`, only if an offline banner is needed.

## 7. Intentionally not included

- **`hive_ce_generator` (^1.12.0):** Hive stores JSON strings produced by DTOs
  ([architecture.md](architecture.md), Local storage), so no type adapters are generated.
  Add it back if Hive adapters are ever needed.
- **`sign_in_with_apple`:** `firebase_auth` signs in with Apple by itself
  (`AppleAuthProvider`) and revokes the token, with no nonce code of our own. The package's
  Android flow needs an own server that sends Apple's callback back to the app. Trigger: a
  project needs control over the native Apple dialog, or adds an own backend.
- **`firebase_ui_auth`:** its widgets call `FirebaseAuth` from the UI, which the layer rules
  forbid ([architecture.md](architecture.md), Import rules), and bring their own texts and
  styles instead of the ARB files and the theme.
- **`flutter_svg`:** the Google "G" is a PNG ([implementation/auth.md](implementation/auth.md),
  Sign-in buttons), so no SVG renderer is needed.
