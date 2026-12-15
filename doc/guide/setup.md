# Setup

**Here:** how the project is set up and how a developer changes that setup: tools,
identifiers, FVM, platforms, flavors, Firebase and its services, the security checklist,
generated code, lints, the theme, design mockups, the native splash, launcher icons, hosted
pages, associated domains, deep links and the iOS privacy manifest.

**Not here:** CI, dependency updates other than Flutter's (FVM, below) and branch protection
([ci.md](ci.md)); the setup of the AI agents ([agent.md](agent.md)); turning a copy into a
new app ([new-project.md](new-project.md)); store submission ([store-release.md](store-release.md));
fixes for failed builds and runs ([troubleshooting.md](troubleshooting.md)).

## Quick start

You need:

- [FVM](https://fvm.app): installs the Flutter version from `.fvmrc` ("FVM").
- Xcode (iOS) and Android Studio or the Android SDK (Android).
- FlutterFire CLI: every iOS build calls it, and it generates the Firebase configs
  ("Firebase").
- Firebase CLI: only for `flutterfire configure`, which uses it and its login, for
  deploying the hosted pages and for uploading Crashlytics symbols.
- For AI agents: Claude Code on macOS, Linux or WSL2, not native Windows
  ([agent.md](agent.md), Versions and context, names the versions the agents need), `jq` for
  the hooks, and on Linux or WSL2 `bubblewrap` and `socat` for the sandbox
  ([agent.md](agent.md), Agent sandbox).

Then, from the project root:

```bash
fvm install
fvm flutter pub get
fvm dart run build_runner build
fvm flutter gen-l10n
fvm flutter run --flavor dev --dart-define-from-file=config/dev.json
```

The repository ships without Firebase configs ("Committing Firebase configs"), so
`flutter run` works only after you connect your own Firebase projects
([new-project.md](new-project.md), Connect your own Firebase projects). Analyze and the tests
work without them.

For prod: `--flavor prod --dart-define-from-file=config/prod.json` ("Flavors"). When
building, running or analyzing fails: [troubleshooting.md](troubleshooting.md).

## Another developer or machine

Every developer and every machine that works on a project made from the starter does these
steps once, after "Quick start":

- **Flutter:** `fvm install` gives the version of `.fvmrc` ("FVM").
- **Google sign-in on Android:** add the SHA-1 of your own debug key to the Android app of
  both Firebase projects ("Google sign-in"); without it, Google sign-in fails in your builds.
- **Android Studio:** point it to the project's `.fvm/flutter_sdk` ("Flavors").
- **Claude Code:** accept the workspace trust dialog for the repository folder
  ([agent.md](agent.md), Reviewers), and check that the sandbox runs
  ([agent.md](agent.md), Agent sandbox). Which rules your agent follows:
  [spec/security.md](../spec/security.md), Agent access.

## Identifiers

| | dev | prod |
|---|---|---|
| Dart package (`pubspec` name) | `flutter_starter` | `flutter_starter` |
| Android applicationId / iOS bundle ID | `com.yourcompany.flutterstarter.dev` | `com.yourcompany.flutterstarter` |
| App name on device | `Flutter Starter Dev` | `Flutter Starter` |
| Firebase project ID | `your-firebase-project-dev` | `your-firebase-project` |
| Firebase display name | `Flutter Starter Dev` | `Flutter Starter` |

Organization (reverse domain): `com.yourcompany`.

Firebase project ID convention: `<prefix>-dev` for dev and `<prefix>` without a suffix
for prod. The prod ID is user-facing: by default it forms the auth domain
`<project-id>.firebaseapp.com` used in password reset and email action links.

## FVM

- `.fvmrc` pins an exact Flutter version, the one in
  [spec/tech-stack.md](../spec/tech-stack.md), Verified toolchain, so every machine and CI
  build with the same version.
- All commands use `fvm flutter` / `fvm dart`.
- To upgrade Flutter (which branch and review the update takes:
  [doc/workflow.md](../workflow.md), Changes):
  1. Choose a stable release at least as old as the age rule asks
     ([spec/security.md](../spec/security.md), Dependencies and CI).
  2. Run `fvm use <version>`: it installs the version if it is not cached, writes `.fvmrc`
     and points `.fvm/flutter_sdk` to it (FVM docs, Basic commands, checked 2026-12-15).
  3. Set the Flutter and Dart rows of [spec/tech-stack.md](../spec/tech-stack.md), Verified
     toolchain, to the versions `fvm flutter --version` reports: `tool/check_spec.dart`
     fails while the Flutter row differs from `.fvmrc`.
  4. Check that Android Studio's Flutter SDK path is still the project's `.fvm/flutter_sdk`
     ("Flavors"): Android Studio did not follow `fvm use` (observed 2026-12-15).
  5. Re-render every sheet and the README images with
     `fvm dart run tool/render_design.dart --all`, since the icon font comes from the SDK
     ([spec/design.md](../spec/design.md), Screens).
  6. Run every step of [doc/workflow.md](../workflow.md), Verification, and update the rest
     of the verified toolchain: its date and every row the new version changes.
  7. Recheck the values that name the verified Flutter version (the Compatibility notes of
     [spec/tech-stack.md](../spec/tech-stack.md), and "Platforms" below) and update the ones
     the new version changes.

## Platforms

Android and iOS only. Web, macOS, Windows and Linux folders are not created.

- Android `minSdk`: `flutter.minSdkVersion` in `android/app/build.gradle.kts`, which is
  24 on the verified Flutter version ([spec/tech-stack.md](../spec/tech-stack.md),
  Verified toolchain). It is not pinned, so it follows the Flutter version from `.fvmrc`.
- iOS deployment target: 15.0, set in `ios/Runner.xcodeproj/project.pbxproj` for all six
  build configurations.
- Android `compileSdk` and `targetSdk`: 37, set explicitly in
  `android/app/build.gradle.kts`. `flutter_local_notifications` 23 requires `compileSdk` 37.

### Devices and orientations

The platform settings follow the Devices table of
[spec/product.md](../spec/product.md), Devices, and `tool/check_spec.dart` (rule
`devices`) fails when they differ. Orientations are set only in these files, never with
`SystemChrome.setPreferredOrientations`.

| Setting | File | Phone only (the starter) | With a tablet |
|---|---|---|---|
| `TARGETED_DEVICE_FAMILY`, in all six build configurations | `ios/Runner.xcodeproj/project.pbxproj` | `1` | `"1,2"` (`2` for a tablet only) |
| `UISupportedInterfaceOrientations`: the iPhone's | `ios/Runner/Info.plist` | `UIInterfaceOrientationPortrait`, `…LandscapeLeft`, `…LandscapeRight` | Same; absent without a phone |
| `UISupportedInterfaceOrientations~ipad`: the iPad's | `ios/Runner/Info.plist` | Absent | `UIInterfaceOrientationPortrait`, `…PortraitUpsideDown`, `…LandscapeLeft`, `…LandscapeRight` |
| `android:screenOrientation` on the activity | `android/app/src/main/AndroidManifest.xml` | Absent | Absent |

The lists above are for both orientations. A device with `portrait` only lists the portrait
values; with `landscape` only, the landscape ones. Android has one activity for every
device: it sets `android:screenOrientation` to `portrait` or `landscape` only when the
phone (or, without a phone, the tablet) declares that one orientation, and Android 17
ignores the value on large screens ([spec/product.md](../spec/product.md), Devices).

## Flavors

| | dev | prod |
|---|---|---|
| Android product flavor | `dev` (`applicationIdSuffix ".dev"`) | `prod` |
| iOS build configurations | `Debug-dev`, `Profile-dev`, `Release-dev` | `Debug-prod`, `Profile-prod`, `Release-prod` |
| iOS scheme | `dev` | `prod` |
| Runtime config | `config/dev.json` | `config/prod.json` |
| Firebase options | `lib/app/config/firebase/firebase_options_dev.dart` | `lib/app/config/firebase/firebase_options_prod.dart` |
| Android Firebase file | `android/app/src/dev/google-services.json` | `android/app/src/prod/google-services.json` |
| iOS Firebase file | `ios/flavors/dev/GoogleService-Info.plist` | `ios/flavors/prod/GoogleService-Info.plist` |

- One `main.dart`. The flavor is read from `appFlavor`
  (`package:flutter/services.dart`) only in `app/bootstrap.dart` and mapped to a
  `Flavor` enum in `app/config/flavor.dart`. A missing or unknown value fails at
  startup. `bootstrap` builds `AppConfig` and passes it to DI
  (`configureDependencies`); `App` receives the router and `SettingsBloc` through
  its constructor. So tests do not depend on `appFlavor` (it is null in
  `flutter test`).
- iOS has only the six configurations above and the `dev` and `prod` schemes; the
  default `Debug`, `Profile`, `Release` and the `Runner` scheme are removed, so
  running without `--flavor` does not work on either platform.
- iOS plugins use Swift Package Manager, so there is no `ios/Podfile`. If one is
  ever added, its `project 'Runner'` mapping must cover all six configurations:
  `Debug-*` → `:debug`, `Profile-*` and `Release-*` → `:release`.
- `config/*.json` holds the API base URLs, the character cache TTL, the privacy policy URL,
  the default of the "Share usage data" setting, the Google and Apple sign-in flags
  (`AUTH_GOOGLE_ENABLED`, `AUTH_APPLE_ENABLED`) and the App Check flag
  (`APP_CHECK_ENABLED`, "App Check"). `AppConfig` reads them. Only non-secret
  values: [spec/security.md](../spec/security.md), Secrets and the repository.
- Every run needs `--flavor` and `--dart-define-from-file`; the commands are in
  "Quick start".
- Android Studio: the `dev` and `prod` run configurations are committed in `.run/`
  and appear in the run configuration list. Point Settings → Languages & Frameworks
  → Flutter → Flutter SDK path to the project's `.fvm/flutter_sdk`, so the IDE uses
  the same Flutter as `fvm flutter`; this setting lives in the gitignored `.idea/`.

## Firebase

### Done by the user (needs a Google account)

1. Create two projects in Firebase Console with the IDs from "Identifiers".
   Plan: Spark (free).
2. In both projects: **Authentication → Sign-in method → Email/Password → Enable**, and
   **Google → Enable** ("Google sign-in"). Keep **Authentication → Settings → User account
   linking** at "Link accounts that use the same email", the default: account linking
   (AUTH-17, [spec/implementation/auth.md](../spec/implementation/auth.md), Account linking)
   relies on one account per email.
3. Google Analytics: enable when creating each project.
4. Install the Firebase CLI and FlutterFire CLI, then run `firebase login`.

### Generate configs (run by the user)

The agent prepares these commands and the user runs them in their own terminal: they need the
user's Google login ([spec/security.md](../spec/security.md), Agent access). Check flags
against `flutterfire configure --help` of the installed version before running.

Each command below runs three times, once per iOS build configuration of its flavor: as
shown with `Debug-*`, then with `--ios-build-config` set to `Profile-*` and to `Release-*`.
`tool/init_project.dart` prints all six for a new project.

```bash
# dev: also with Profile-dev and Release-dev
flutterfire configure \
  --yes \
  --project=your-firebase-project-dev \
  --platforms=android,ios \
  --out=lib/app/config/firebase/firebase_options_dev.dart \
  --android-package-name=com.yourcompany.flutterstarter.dev \
  --android-out=android/app/src/dev/google-services.json \
  --ios-bundle-id=com.yourcompany.flutterstarter.dev \
  --ios-build-config=Debug-dev \
  --ios-out=ios/flavors/dev/GoogleService-Info.plist

# prod: also with Profile-prod and Release-prod
flutterfire configure \
  --yes \
  --project=your-firebase-project \
  --platforms=android,ios \
  --out=lib/app/config/firebase/firebase_options_prod.dart \
  --android-package-name=com.yourcompany.flutterstarter \
  --android-out=android/app/src/prod/google-services.json \
  --ios-bundle-id=com.yourcompany.flutterstarter \
  --ios-build-config=Debug-prod \
  --ios-out=ios/flavors/prod/GoogleService-Info.plist
```

Checked against the FlutterFire CLI version in
[spec/tech-stack.md](../spec/tech-stack.md), Verified toolchain. `--yes` lets repeated runs
overwrite the Dart options file without a prompt. Besides the config files, the command adds the
Google Services and Crashlytics plugins to the Gradle files, adds two build phases
to the `Runner` target and writes `firebase.json` in the project root. Those build
phases call `flutterfire` and read `firebase.json`, so every iOS build needs the
FlutterFire CLI installed.

### Auth email language (done by the user)

Firebase writes its auth emails in the app's language (AUTH-14); which languages its
templates have is not documented
([spec/implementation/auth.md](../spec/implementation/auth.md), Data). After "Generate
configs", in each project, sign up with an address you can read, then, for each language the
app ships, choose it in Settings, sign out and request a password reset for that address: the
email comes in that language. An email in another language means AUTH-14 does not hold for
that language.

### Google sign-in (done by the user)

`google_sign_in` needs an OAuth client per platform in each Firebase project. Firebase creates
them when the Google provider is on and the apps are registered:

1. **Provider settings:** enabling Google asks for two values that the Google sign-in screen
   shows to every user. **Public-facing name:** the flavor's app name ("Identifiers", App name
   on device). **Support email:** an address of your Google account or a Google Group you
   manage; for prod, a support address rather than a personal one, the same as on the hosting
   pages. Both can be changed later in Project settings → General; Google Cloud Console →
   Google Auth Platform → Branding shows them as the app name and the support email.
2. **Android:** in Firebase Console → Project settings → Your apps → the flavor's Android app,
   add the SHA-1 of every key that signs its builds: the debug key of each developer's machine
   for local runs, and for prod also the upload key and the Play App Signing key ("Restrict
   the API keys" says where each SHA-1 is). Then run "Generate configs" again, so `google-services.json` holds the web
   client (`oauth_client` with `client_type: 3`) that `google_sign_in` reads on Android.
3. **iOS:** "Generate configs" again also refreshes `GoogleService-Info.plist`. Copy its
   `CLIENT_ID` and `REVERSED_CLIENT_ID` into the build settings `GOOGLE_CLIENT_ID` and
   `GOOGLE_REVERSED_CLIENT_ID` of the flavor's three build configurations (Xcode: Runner
   target → Build Settings → User-Defined). `ios/Runner/Info.plist` reads them as
   `GIDClientID` and as a URL scheme. They name OAuth clients and are not secrets. The starter
   ships them empty; until they are set, Google sign-in on iOS fails.
4. **Check:** sign in with Google in `dev` on both platforms, sign out and sign in again: the
   account chooser appears (AUTH-12).

### Enable Sign in with Apple

The code and the button are in place and the flag is off: Sign in with Apple needs an Apple
Developer Program membership, which the starter does not assume. It runs on iOS only
([spec/product.md](../spec/product.md), Non-goals), so these steps set up no Android part.
When a project has the membership:

1. **Capability:** in Xcode, Runner target → Signing & Capabilities, add **Sign in with
   Apple** for all six build configurations, with the team of the membership. Xcode creates
   `ios/Runner/Runner.entitlements`; commit it. A personal team cannot add this capability,
   so the starter does not ship the file.
2. **Firebase:** in both projects, **Authentication → Sign-in method → Apple → Enable**. Fill
   in the OAuth code flow configuration (Apple Team ID, key ID and the private key of a Sign
   in with Apple key from the Apple Developer portal): Firebase needs it to revoke the Apple
   token when an account is deleted or Apple is unlinked (PRF-10, PRF-18). The private key
   (`.p8`) is a secret: it goes only into the Firebase console, never into the repository.
3. **Email relay:** a user who hides their email with Apple gets a
   `privaterelay.appleid.com` address, and Apple forwards to it only mail from the sources
   registered for the app. Firebase sends such a user the password reset email once they add
   a password (PRF-17). In the Apple Developer portal, Certificates, Identifiers & Profiles →
   Services → Sign in with Apple for Email Communication → Configure, add
   `noreply@<project-id>.firebaseapp.com` of both projects ("Identifiers") under Email Sources,
   or the custom domain of the Firebase email templates if a project sets one. Firebase docs,
   "Authenticate Using Apple" (Apple platforms), Configure Sign In with Apple, and Apple
   Account Help, "Configure private email relay service", checked 2026-11-23.
4. **Flag:** set `AUTH_APPLE_ENABLED` to `true` in `config/dev.json` and `config/prod.json`.
5. **Check on a device:**
   1. Close the Apple dialog once: no message (AUTH-11).
   2. Sign in with Apple, hide the email, and add a password (PRF-17).
   3. Note the relay address that Profile shows, sign out and request a password reset for
      it on the sign-in page: the email arrives in the inbox of the Apple Account's own
      email address.
   4. Sign in with the relay address and the new password, then delete the account: the
      device's Apple Account settings no longer list the app among the apps that use Sign in
      with Apple.
   5. Sign in with Apple again, send the app to the background and back: it stays signed in
      (AUTH-23).
   6. Stop using Apple for the app in the device's Apple Account settings and return to the
      app: it signs out with the AUTH-22 message.

   Then update the Sign in with Apple note in [spec/tech-stack.md](../spec/tech-stack.md),
   Compatibility notes, and [spec/implementation/auth.md](../spec/implementation/auth.md),
   Device checks.

### Password policy

The app checks a new password before sign-up against the limits of AUTH-2, the constants
`_minPasswordLength` and `_maxPasswordLength` in
`lib/presentation/auth/bloc/auth_validator.dart`. Firebase checks the password again with the
project's password policy, so the minimums must be equal. The starter sets no policy. To
change the minimum (done by the user):

1. **Firebase:** in both projects, **Authentication → Settings → Password policy**: set the
   minimum length (Firebase accepts 6 to 30) and keep any maximum at 128 or more (Firebase
   accepts up to 4096). Firebase Android and iOS password auth guides and Identity Platform
   docs, "Password policy", checked 2026-11-22; they do not say whether the Spark plan has
   the setting.
2. **Enforcement:** choose "Require" with force upgrade on sign-in: a sign-up with a
   password that breaks the policy fails, and a user whose existing password breaks it
   cannot sign in until they reset it; both see the AUTH-5 message. "Notify" lets both
   through, and the app shows nothing about the policy. Identity Platform docs, "Password
   policy", checked 2026-11-22: they pair "Require" with force upgrade and "Notify" without
   it; the Firebase guides say that not forcing the upgrade keeps non-compliant users
   signed in.
3. **App:** in one change, set `_minPasswordLength` to the same value and update
   `authPasswordTooShort` in both ARB files and AUTH-2.
4. **Check on a device:** under "Require" with force upgrade on sign-in, sign in with an
   account whose password is shorter than the new minimum; the AUTH-5 message appears. If
   the generic error appears instead, the error code differs from the one in
   [spec/implementation/auth.md](../spec/implementation/auth.md), Data.

### Restrict the API keys (done by the user)

Why the keys are restricted, and what this does not protect:
[spec/security.md](../spec/security.md), Secrets and the repository. Do it in each Firebase
project (dev and prod), in Google Cloud Console → APIs & Services → Credentials, for the API
keys the Android and iOS apps use:

1. **API restrictions:** open each key and check that it is restricted to Firebase-related
   APIs.
   Firebase restricts the keys it creates (older keys were restricted in May 2024). Do not
   remove APIs from the list: Firebase services then fail. When you enable a new API that the
   app calls with this key, add it to the list.
2. **Android key → Application restrictions → Android apps:** add the flavor's
   applicationId ("Identifiers") with the SHA-1 of every key that signs its builds: the debug
   key for local runs, and for prod also the upload key and the Play App Signing key
   ([store-release.md](store-release.md), Android). One entry per package name and SHA-1.
   `./gradlew signingReport` in `android/` prints the SHA-1 of the debug key, and of the
   upload key once `android/key.properties` exists; the Play App Signing SHA-1 is in Play
   Console → Setup → App signing.
3. **iOS key → Application restrictions → iOS apps:** add the flavor's bundle ID.
4. **Check:** sign in from a build of each flavor on both platforms.
   A key that no longer matches the app makes Firebase calls fail. Test a change to a prod
   key that is already in use on a test key first.

### Limit sign-in requests (done by the user)

Why the quotas are lowered: [spec/security.md](../spec/security.md), Release hardening. The
defaults are far above a small app's traffic: 180,000 requests a minute per project and 30,000
per user (Firebase docs, "Authentication limits", checked 2026-11-24). In the prod project,
before release:

1. **Google Cloud Console → APIs & Services → Identity Toolkit API → Quotas:** lower the
   per-minute request quotas. The value is yours to choose: the expected peak of sign-in,
   sign-up and password reset requests, with headroom; a limit below that rejects real users.
   "Authentication limits" does not say which error code a rejected request returns, so the
   app may show the "too many requests" message or the generic one (AUTH-5).
2. **Check:** sign in, sign up and request a password reset in a prod build; none fails.

Raise the quotas again when the app's traffic grows.

### App Check (done by the user)

The code is in place and the flag is off: why, and what App Check protects:
[spec/security.md](../spec/security.md), Release hardening. With `APP_CHECK_ENABLED` `true`,
`app/app_check/app_check_activation.dart` activates it at startup with the debug providers
in `dev`, and Play Integrity and App Attest with a DeviceCheck fallback in `prod`. Firebase
docs, "App Check", "Play Integrity provider", "App Attest provider", "DeviceCheck provider",
"Debug provider" (Flutter), "Monitor App Check request metrics" and "Enable App Check
enforcement", checked 2026-11-24.
Checked on an Android emulator in `dev` only: the iOS steps, enforcement and the final check
have not been run on the starter.

1. **Register the apps:** in each Firebase project, Security → App Check → Apps. Android:
   Play Integrity, with the SHA-256 fingerprint of every key that signs the flavor's builds
   ("Restrict the API keys" says where each key's fingerprint is). iOS: App Attest, and
   DeviceCheck for devices without App Attest; DeviceCheck asks for a DeviceCheck private key
   (`.p8`) created in the Apple Developer portal. The key is a secret: it goes only into the
   Firebase console, never into the repository. The token time to live can stay at its
   default.
2. **Play Integrity (prod):** in Play Console, Release → App integrity → Play Integrity API →
   Link Cloud project, choose the prod Firebase project; you need to be its Owner. The
   standard tier allows 10,000 calls a day.
3. **App Attest (iOS):** needs an Apple Developer Program membership. In Xcode, Runner target
   → Signing & Capabilities, add **App Attest** for all six build configurations. Xcode writes
   it to `ios/Runner/Runner.entitlements`, the file that also holds Sign in with Apple
   ("Enable Sign in with Apple"); one file serves every configuration. Set the App Attest
   environment there to `production` (App Check rejects tokens from the App Attest sandbox),
   then commit the file. `dev` builds use the debug provider, so the value does not affect
   them.
4. **Flag:** set `APP_CHECK_ENABLED` to `true` in `config/dev.json` and `config/prod.json`,
   and change the test "both flavors keep App Check off" in
   `test/app/config/app_config_test.dart` to expect `true`.
5. **Debug tokens (dev):** run `dev` on each emulator or simulator. The token is printed in
   logcat (`Firebase App Check debug token: ...`, tag
   `com.google.firebase.appcheck.debug.internal.DebugAppCheckProvider`, seen on an emulator
   on 2026-11-24; Firebase's guide quotes an older message) and in the Xcode console (`App
   Check debug token: ...`; run from Xcode with the `dev` scheme). Add it in Security → App
   Check → Apps → the app's menu → Manage debug tokens of the dev project. A debug token is
   a secret ([spec/security.md](../spec/security.md), Release hardening). The starter's CI
   runs no app, so it needs no token; a change that runs the app on CI registers one for it.
6. **Watch:** release a build with the flag on and open Security → App Check → APIs →
   Authentication. Requests are counted as verified, outdated client, unknown origin or
   invalid. Wait until most users run the new build.
7. **Enforce** for Authentication only when unverified requests are near zero: from then on,
   every Authentication call that App Check protects fails without a valid token, also from
   older app versions; Identity Platform docs, "Enable App Check for a project", checked
   2026-11-24, list email and password sign-in and sign-up among those calls. The app is
   expected to show the AUTH-5 message for an unknown failure; the error code Firebase
   returns was not checked. Enforcement takes up to 15 minutes. App Check for Authentication
   is a Preview feature (checked 2026-11-24): recheck its status first.
8. **Check:** sign in, sign up and request a password reset in a `dev` build on both
   platforms and in a `prod` build installed from Google Play and from TestFlight; none
   fails, and the APIs tab counts the requests as verified.

### Services per platform

| Service | Android | iOS |
|---|---|---|
| Auth (email/password, Google) | Yes | Yes; Google needs the client IDs ("Google sign-in") |
| Auth (Apple) | No | Code present; needs an Apple Developer Program membership, off ("Enable Sign in with Apple") |
| Crashlytics | Yes | Yes |
| Analytics | Yes | Yes |
| Push (FCM) | Yes | Code present; needs an APNs key (Apple Developer Program), not configured |
| App Check | Code present, off ("App Check") | Code present, off; App Attest needs an Apple Developer Program membership ("App Check") |

### Committing Firebase configs

- The starter ships **without** Firebase configs. `lib/app/config/firebase/firebase_options_*.dart`
  are placeholders that throw at startup; the Android and iOS config files and the
  `flutter` section of `firebase.json` are missing. Analyze, the import check and the
  tests do not need them, so CI works. `flutterfire configure` (Generate configs) writes
  them.
- A project created from the template commits its configs, so the app runs after
  cloning. Why this is safe: [spec/security.md](../spec/security.md), Secrets and the
  repository; how the API keys are restricted: "Restrict the API keys".

### Checking Crashlytics and Analytics

- **Crashlytics on iOS debug builds:** `Debug-*` configurations use
  `DEBUG_INFORMATION_FORMAT = dwarf`, so no dSYM exists and the console lists reports
  from them as unprocessed. Check reports on Android, where no dSYM is needed.
- **Test crash:** the dev Settings entry throws a Dart error. The app stays open, and
  on Android the report was uploaded without a restart.
- **DebugView on Android:**
  `adb shell setprop debug.firebase.analytics.app <application id>`, then restart the
  app. The "Debug Device" counter may stay at 0 while events arrive.
- **DebugView on iOS:** the `dev` scheme passes `-FIRDebugEnabled`, which applies only
  when running from Xcode: `flutter run` launches the simulator app without scheme
  arguments. Without Xcode, use
  `xcrun simctl launch booted <bundle id> -FIRDebugEnabled`.

## Security checklist

The rules: [spec/security.md](../spec/security.md). What is already set up:

- `.gitignore` excludes secrets from the first commit: `.env` files, keystores,
  `key.properties`, service-account JSON files, private keys and certificates (`*.p8`,
  `*.p12`, `*.pfx`, `*.pem`), provisioning profiles, `ExportOptions.plist` and the Firebase
  CLI deploy cache.
- Release signing configs are read from `android/key.properties`. When it does not exist,
  release builds use the debug key, so they cannot be published.
  Format: [store-release.md](store-release.md), Android.
- The Firebase API keys need restricting by you, in each Firebase project: "Restrict the API
  keys".
- The sign-in quotas of the prod project need lowering by you before release: "Limit sign-in
  requests".
- App Check is off until you turn it on and enforce it: "App Check".
- CI runs with a read-only token and actions pinned to commit SHAs: [ci.md](ci.md), Workflow.
- Dependencies and actions are updated by hand, and CI checks the release age of new
  package versions; Dependabot alerts are on: [ci.md](ci.md), Dependency updates.
- Store builds are obfuscated, with the symbols uploaded to Crashlytics:
  [store-release.md](store-release.md), Crashlytics symbols.
- Android release builds also shrink and obfuscate the Java and Kotlin code with R8: the
  Flutter Gradle plugin turns it on (checked in Flutter 3.50.2), and
  `android/app/build.gradle.kts` keeps it on. A store build that ran R8 leaves
  `build/app/outputs/mapping/prodRelease/mapping.txt`.
- Device backup follows the platform default: [spec/security.md](../spec/security.md), Local
  storage.

In a new repository created from the template, the repository settings are set again
([new-project.md](new-project.md), Create the repository).

## Generated code

- Generated files (`*.g.dart`, `*.freezed.dart`, `*.config.dart`, `lib/l10n/gen/`)
  are **not committed**. They are listed in `.gitignore` and produced by
  `build_runner` and gen-l10n locally and in CI. The cost: after a fresh clone, run
  `fvm dart run build_runner build` and `fvm flutter gen-l10n` before the app compiles.
- `build.yaml` limits each generator with `generate_for` to the folders that use it.
  When a generator is needed in a new folder, add the folder there first.

## Lints

`analysis_options.yaml` extends `package:flutter_lints/flutter.yaml` with the strict
`strict-casts`, `strict-inference` and `strict-raw-types` modes and a few extra lint
rules. Generated files are excluded from analysis. `build/**`, `android/**` and `ios/**`
are added by the Flutter tool itself when it runs `flutter analyze`, so they are kept
there.

## Theme

The theme in `lib/presentation/_shared/theme` sets the colors and fonts of the UI; custom
icons go there too. Who owns the look:
[doc/workflow.md](../workflow.md), Source of truth; how widgets read it:
[spec/code-style.md](../spec/code-style.md), Widgets. What every widget of a kind shares is
set once as a component theme in `AppTheme` (`dialogTheme`: the flat dialog with its
hairline border), never on each widget; [design/element.md](../design/element.md) lists
them.

### Tokens

The token classes in `theme/const/` mirror `doc/design/system/tokens.json`, one family per
class, each token under its name in lowerCamelCase (`empty-state` -> `emptyState`):

| Family of `tokens.json` | Class | Form |
|---|---|---|
| `color` | `AppColor` | One record per theme id (`light`, `dark`) with a `Color` per token |
| `type.families` | `AppFont` | The first family of each stack (`sans`, `mono`) |
| `type.groups` | `AppTypeScale` | A `TextStyle` per style, `height` written as lineHeight / fontSize |
| `spacing` | `AppSpacing` | A number per token |
| `radius` | `AppRadius` | A number per token |
| `size` | `AppSize` | A number per token; a record constant stands for the tokens `<constant>-<field>` |

`fvm dart run tool/check_design.dart` fails when a name or a value differs on either side.

To change the style:

1. Edit your Design System artifact in Claude ([spec/design.md](../spec/design.md),
   Tool), and approve it. Without one, start a Design System artifact from
   `doc/design/system/tokens.json` and `doc/design/system/element.css` first.
2. Copy its `tokens.json` to `doc/design/system/tokens.json`, and its
   `components/bundle.css` to `doc/design/system/element.css` when the element styles
   changed.
3. Run `fvm dart run tool/render_design.dart --tokens`, which writes
   `doc/design/system/tokens.css`, then `fvm dart run tool/render_design.dart --all`,
   which re-renders every sheet and the README images ("Design mockups").
4. Update the token classes to match, and `AppTheme` and `AppColorExtension` when a token
   is added or removed.
5. Run `fvm dart run tool/check_design.dart`.

### Colors

- `AppColor` holds every color value of both themes, the brand colors of the Google
  sign-in button included, which Google fixes and which are the same in both themes
  ([spec/implementation/auth.md](../spec/implementation/auth.md), Sign-in buttons).
  `AppTheme` builds each `ColorScheme` from the exact roles of its record, never from a
  seed.
- Roles that `ColorScheme` lacks (`success`, `warning`, the Google button roles) are in
  `AppColorExtension` (`theme/app_color_extension.dart`), taken from the same record.
- To add a role that `ColorScheme` lacks: the token in both themes, its field in both
  `AppColor` records, a field in `AppColorExtension` (constructor, `of`, `copyWith`,
  `lerp`), and the pair in `app_color_extension_test.dart`, which fails when an on-color is
  below WCAG AA contrast. ACC-3 checks the text of every screen in both themes.
- After changing `surface`, update the splash colors ("Native splash").

### Fonts

- Files: `assets/font/<family>/`, static TTFs of the weights the type scale uses, with the
  font's `OFL.txt` in the same folder. Static files work with the `fontWeight` of the text
  theme without extra code.
- The license must allow bundling in an app, such as the SIL Open Font License 1.1, and the
  font must cover Cyrillic as long as the app ships Ukrainian. Fonts are bundled, not loaded by a
  package at run time: they work offline and send no request to a font service.
- Each family is declared under `flutter: fonts:` in `pubspec.yaml`, with the `weight` of
  each file other than Regular. The family name there equals the value in
  `theme/const/app_font.dart` (`AppFont`).
- Each style of `AppTypeScale` names its family: `AppFont.mono` for `labelMedium` and
  `labelSmall`, `AppFont.sans` for the rest.
- Tests render text with the test font, so only the running app shows the fonts: check an
  app bar title, list text and a navigation bar label (mono) in both languages.

### Icons

- UI icons come from Material `Icons` (`uses-material-design: true` in `pubspec.yaml`), in
  the outlined style (`Icons.email_outlined`). A filled icon marks only a state: the selected
  destination of the navigation bar (`selectedIcon`) and a toggle that is on (the favorite
  toggle).
- Icons the design adds come as an icon font, so they take their color and size from the
  theme like any `Icon` and need no package:
  1. Build the font from single-color SVGs with FlutterIcon (fluttericon.com), which also
     gives the Dart class.
  2. Put the TTF and its license in `assets/font/<name>/` and declare it under
     `flutter: fonts:`.
  3. Put the `IconData` constants in one class in `theme/const/` (`app_icon.dart` ->
     `AppIcon`): `static const IconData star = IconData(0xe800, fontFamily: 'AppIcon');`.
     `fontFamily` is the family name from `pubspec.yaml`. Rewrite the class the generator
     gives to follow [spec/code-style.md](../spec/code-style.md) instead of excluding it
     from analysis.
  4. Keep every `IconData` `const`: release builds keep only the used glyphs, and a
     non-constant `IconData` fails the release build.
- Multi-color icons and illustrations need an SVG package. Adding one is a `pubspec.yaml`
  change through the usual change process.
- Launcher icons are separate: "Launcher icons".

## Design mockups

How the mockups of an area on one device go between a Design canvas and
`doc/design/screen/<area>/<device>/canvas/` ([spec/design.md](../spec/design.md),
Screens):

- **Upload.** Artifacts are private to their owner, so a developer edits an area's device
  on a canvas of their own: the agent creates a Design canvas and publishes to its
  `project/` folder the files of the device folder's `canvas/` (`canvas.json`, the cover
  `Main.dc.html` and the mockups) under their names,
  `doc/design/system/tokens.css` as `tokens.css`, and `doc/design/system/tokens.json` and
  `doc/design/system/element.css` as `ds/<folder>/tokens.json` and
  `ds/<folder>/components/bundle.css`, where `<folder>` is the folder the artboards link
  (`flutterstarter` in the starter).
- **Edit.** Each artboard but the cover has the device's size, is titled like its mockup
  (`<screen>--<state>`, with `--landscape` for a tablet in landscape and `--dark` for the
  dark theme) and named after it (`<screen>--<state>.dc.html`); a
  mockup added or removed is also added to or removed from the cover
  ([spec/design.md](../spec/design.md), Screens). The cover and every mockup are static and
  self-contained (the markup inside `<x-dc>` holds no script and loads no file; the
  canvas's own scripts in the head stay), link only `tokens.css` and
  `ds/<folder>/components/bundle.css`, and draw icons as `fs-icon` spans named like
  Flutter's `Icons`.
- **Export.** After the approval, the owner of the canvas, or a person it is shared with,
  has the agent save the canvas's `project/` files to `<folder>/project/`, where
  `<folder>` is a scratch folder outside the repository, and run
  `fvm dart run tool/render_design.dart --canvas <folder> --area <area> --device <device>`.
  The tool refuses
  a canvas that does not open on its cover (`Main.dc.html` first in the `order` of
  `canvas.json`), has an artboard not named after its mockup, or whose copies
  of the tokens or element styles differ from `doc/design/system/`; it copies
  `canvas.json`, laid out by the template (order, positions and row notes;
  [spec/design.md](../spec/design.md), Screens), the cover and every artboard under their
  names into `doc/design/screen/<area>/<device>/canvas/`, removes the sources of mockups
  the canvas no longer has and renders the device folder's sheet. A render that fails
  after the import (an artboard the renderer rejects, a missing tool) leaves the imported
  files, which `check_design` reports until the folder renders. The import may move
  artboards and change their order: upload the folder again before the next edit on the
  canvas.
- **Render.** `fvm dart run tool/render_design.dart --area <area> --device <device>`
  renders every mockup of the device folder (every artboard but the cover) with the app's
  own fonts, places them at 1x on its overview sheet and writes it as lossless WebP to
  `doc/design/screen/<area>/<device>/sheet.webp`, with `render.json`. `--images` renders
  the README images of `doc/image/` from their sources, the showcase and each page
  ([spec/design.md](../spec/design.md), README images); `--all` renders every device
  folder of every area and then the README images, for a change of the tokens, the element
  styles, the fonts or the renderer.
- **A single mockup** is rendered only on request, to look at it closely or compare it
  with a device:
  `fvm dart run tool/render_design.dart --area <area> --device <device> --mockup <name>`
  writes it at 2x, so text stays sharp (a 390×844 phone artboard gives 780×1688), to
  `build/design/<area>/<device>/<name>.png`. An agent shows the file in the chat. `build/` is
  ignored by git and removed by `fvm flutter clean`; the file is never committed
  ([spec/design.md](../spec/design.md), Screens).
- The tool needs `cwebp` and chrome-headless-shell (versions:
  [spec/tech-stack.md](../spec/tech-stack.md), Verified toolchain). The developer installs
  them once per machine, since the agent sandbox blocks the downloads: `brew install webp`
  and
  `npx @puppeteer/browsers install chrome-headless-shell@stable --path ~/.cache/chrome-headless-shell`.

## Native splash

Configured in `flutter_native_splash.yaml`. The generated platform files **are
committed**. They live in `android/app/src/main` and `ios/Runner`, so they are shared
by both flavors and all six iOS build configurations. Regenerate after any change:

```bash
fvm dart run flutter_native_splash:create
```

In a new project, replace:

1. The two logos: `assets/splash/splash_logo.png` (for a light background) and
   `assets/splash/splash_logo_dark.png` (for a dark background). Each is 1152x1152 px
   with a transparent background and the mark inside a centered circle 768 px in
   diameter. They are read by path and are not registered as Flutter assets.
2. The colors in `flutter_native_splash.yaml`: `colorScheme.surface` of
   `AppTheme.light` and `AppTheme.dark`, in both the top level and `android_12`.

Every run rewrites the indentation of `ios/Runner/Info.plist`; its only content
change is the `UIStatusBarHidden` key.

Launch from the app icon when checking the result: Android 12 may skip the splash
when started from an IDE. Reinstall the app first on iOS: it caches the launch screen
and may show a snapshot of the previous run instead, even in the old system theme.

## Launcher icons

Configured per flavor in `flutter_launcher_icons-dev.yaml` and
`flutter_launcher_icons-prod.yaml`, from the sources in `assets/icons/`. The generated
files **are committed**. Regenerate after any change:

```bash
fvm dart run flutter_launcher_icons
```

- Android resources go to `android/app/src/{dev,prod}/res`; there are no launcher icons in
  `src/main`.
- iOS gets `AppIcon-dev` and `AppIcon-prod`. Each of the six build configurations points
  at its flavor's set through `ASSETCATALOG_COMPILER_APPICON_NAME`. The generator matches
  flavors by the name of the `.xcconfig` file and so does not update these settings; they
  were set by hand and do not need to change on regeneration.
- `adaptive_icon_foreground_inset` is `0`, because the source files already keep the
  artwork inside the safe zone.
- There is no dev monochrome file: on Android 13+, themed icons of both flavors look the
  same and differ only by the label.

## Hosted pages

`hosting/` holds the privacy, delete-account and support pages, served by Firebase Hosting
from the **prod project only** (`https://<prod-project-id>.web.app/privacy`, and so on).
`firebase.json` sets `cleanUrls` and `Cache-Control: no-cache`, so a new version shows up
at once. `.firebaserc` has no default project, so a deploy must name one. The user deploys:

```bash
firebase deploy --only hosting --project prod
```

Do not run `firebase init`: it may overwrite `firebase.json`.

## Associated domains

Associated domains tie the app to a web domain, which confirms the tie with a file in its
`.well-known/` folder: `apple-app-site-association` on iOS, `assetlinks.json` (Digital Asset
Links) on Android. On iOS they let the system save the passwords entered in the app and
suggest strong ones on sign-up ([spec/implementation/auth.md](../spec/implementation/auth.md),
Presentation); deep links need them on both platforms (Deep links). The starter has none.
Sources, checked on 2026-11-22: the Flutter 3.50.0 API docs of `EditableText.autofillHints`,
and Apple's pages "Supporting associated domains" and "Configuring an associated domain".

### Domain per flavor

Each flavor uses the hosting domain of its Firebase project (`<project-id>.web.app`, "Hosted
pages") or a custom domain connected to it. iOS keeps saved passwords by domain, so dev and
prod accounts do not mix, and passwords saved for a domain are not offered after the app moves
to another one; prod takes the domain it will keep.

### Hosting

Apple reads `https://<domain>/.well-known/apple-app-site-association` and Android reads
`https://<domain>/.well-known/assetlinks.json` (Deep links), both with no redirects.

- `firebase.json` ignores `**/.*`, which matches `.well-known/` too. Narrow that pattern so the
  folder is deployed.
- For the iOS file, add a `headers` entry with `Content-Type: application/json` for
  `/.well-known/apple-app-site-association`, since the file has no extension.
- Deploy as in "Hosted pages", and also with `--project dev`, so the dev domain serves the
  files; the hosted pages then appear there too, so update "Hosted pages".

### iOS

Only an Apple Developer Program membership, set as the team of the Runner target, can add the
Associated Domains capability: personal teams cannot.

1. In Xcode, Runner target → Build Settings → User-Defined, add `ASSOCIATED_DOMAIN` with the
   flavor's domain in each of the six build configurations.
2. Runner target → Signing & Capabilities, add **Associated Domains** with
   `webcredentials:$(ASSOCIATED_DOMAIN)` for all six build configurations. Xcode writes it to
   `ios/Runner/Runner.entitlements` under `com.apple.developer.associated-domains`; commit the
   file.
3. Add `hosting/.well-known/apple-app-site-association`, without an extension, with the app
   IDs (`<Team ID>.<bundle ID>`) of both flavors. Both domains serve the same file; an app
   uses only the domain its own entitlement names.

   ```json
   {
     "webcredentials": {
       "apps": ["<Team ID>.<dev bundle ID>", "<Team ID>.<prod bundle ID>"]
     }
   }
   ```

### Check

- Open each `.well-known/` file on each flavor's domain in a browser: the JSON is shown
  without a redirect. Apple's CDN may take up to 24 hours to fetch a changed
  `apple-app-site-association`.
- iOS: on a device, sign up in the app: iOS suggests a strong password and, after the sign-up,
  offers to save it; the Passwords app then lists it under the flavor's domain.

## Deep links

The starter registers no links that open the app
([spec/behavior/navigation.md](../spec/behavior/navigation.md), NAV-8). This is the procedure
for a project that adds them, with the link kinds that
[spec/security.md](../spec/security.md), Deep links, allows; such a link opens the app when it
is installed and the web page when it is not. It is a behavior change that modifies NAV-8 and
its test, `test/app/router/native_deep_links_test.dart` ([doc/workflow.md](../workflow.md),
Changes). Sources,
checked on 2026-11-22: the Flutter cookbook pages "Set up app links for Android" and "Set up
universal links for iOS", the Android page "Verify App Links" and the Firebase Hosting page
"Configure Hosting behavior".

### What you need first

- **A domain per flavor and its hosting**, set up as in "Associated domains", Domain per
  flavor and Hosting; for iOS links also its iOS part. Links already shared break when the
  domain changes.
- **The SHA-256 of every key that signs each flavor's builds:** the debug key, and for prod
  also the upload key and the Play App Signing key. They are shown next to the SHA-1 in the
  places "Restrict the API keys" names.

### Routing

A link's path is the in-app route: `https://<domain>/character-list/1` opens
`/character-list/1`. Flutter passes incoming links to go_router by default since Flutter
3.27, so no deep linking package is added (one would need that default turned off).

The same change closes two gaps in the router, with a test for each; how, its change plan
decides:

- The link that launches the app is dropped: `overridePlatformDefaultLocation: true` in
  `lib/app/router/app_router.dart` starts the app on `/character-list`. Removing the flag
  alone is not enough: the route that FCM puts into the launch intent would then skip
  `isOpenableRoute` (the comment there).
- A link that arrives while the app runs reaches the router without the check of NTF-7
  (`isOpenableRoute`), so a path with a bad `id` throws.

`isOpenableRoute` rejects a URI with a scheme or a host, so it receives the path and query of
a link, not the whole link.

### Android

1. In `android/app/src/main/AndroidManifest.xml`, add to the `.MainActivity` activity:

   ```xml
   <intent-filter android:autoVerify="true">
       <action android:name="android.intent.action.VIEW" />
       <category android:name="android.intent.category.DEFAULT" />
       <category android:name="android.intent.category.BROWSABLE" />
       <data
           android:scheme="https"
           android:host="${linkHost}"
           android:pathPrefix="/character-list/" />
   </intent-filter>
   ```

   Set `manifestPlaceholders["linkHost"]` for each product flavor in
   `android/app/build.gradle.kts`, next to `appName`.
2. Add `hosting/.well-known/assetlinks.json` with one entry per flavor:

   ```json
   [
     {
       "relation": ["delegate_permission/common.handle_all_urls"],
       "target": {
         "namespace": "android_app",
         "package_name": "<applicationId>",
         "sha256_cert_fingerprints": ["<SHA-256>", "<SHA-256>"]
       }
     }
   ]
   ```

### iOS

1. Runner target → Signing & Capabilities → **Associated Domains**, add
   `applinks:$(ASSOCIATED_DOMAIN)` for all six build configurations, next to the
   `webcredentials` entry.
2. In `hosting/.well-known/apple-app-site-association`, add an `applinks` key next to
   `webcredentials`, with the app IDs of both flavors:

   ```json
   "applinks": {
     "details": [
       {
         "appIDs": ["<Team ID>.<dev bundle ID>", "<Team ID>.<prod bundle ID>"],
         "components": [{ "/": "/character-list/*" }]
       }
     ]
   }
   ```

   Links open only character details (`/character-list/<id>`): `/character-list/*` here and
   `pathPrefix="/character-list/"` on Android match the same paths. Every other path, the list
   and the hosted pages included, stays on the web.

### Hosting

`.well-known/` is deployed to both projects as set up in "Associated domains", Hosting.
Deploy again after adding `assetlinks.json` (Android) or `applinks` (iOS), then check the files as in
"Associated domains", Check.

### Check

- **Android:** after installing, wait at least 20 seconds, then
  `adb shell pm get-app-links <applicationId>` shows the domain as `verified`.
  `adb shell pm verify-app-links --re-verify <applicationId>` runs the check again. Open a
  link with
  `adb shell am start -a android.intent.action.VIEW -c android.intent.category.BROWSABLE -d "https://<domain>/character-list/1"`.
- **iOS:** `xcrun simctl openurl booted https://<domain>/character-list/1`, after Apple's CDN
  has the changed file ("Associated domains", Check).
- On both, open links with the routes of the NTF-7 scenarios, at launch and while the app
  runs: no screen opens.

## iOS privacy manifest

`ios/Runner/PrivacyInfo.xcprivacy` belongs to the Runner target and declares no tracking,
no data collected by the app's own code and no required reason APIs used directly. Plugins
and SDKs ship their own, except the Analytics binary frameworks. If app code starts using a
required reason API directly, declare it here. How to check:
[store-release.md](store-release.md), iOS.

## New project and store release

- Turning a copy of the starter into a new app: [new-project.md](new-project.md).
- Checklist and data declarations: [store-release.md](store-release.md).
