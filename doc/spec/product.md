# Product

**Here:** what the product is and for whom: vision, users, scope, the devices and
orientations it supports, localization, non-goals and what is not included yet.

**Not here:** behavior of each area ([behavior/](behavior/)); how it is built
([architecture.md](architecture.md)); packages ([tech-stack.md](tech-stack.md)).

## Vision

`flutter_starter` is a GitHub template for starting small and medium Flutter apps (Android
and iOS), prepared for release to the App Store and Google Play
([guide/store-release.md](../guide/store-release.md)). It is meant for solo developers and
small teams who build the app together with AI agents in Claude Code. It is a small working
demo app that shows the agreed architecture, stack and conventions end to end. A new project
starts as a copy of it and removes the blocks it does not need
([guide/new-project.md](../guide/new-project.md), Demo and optional blocks).

The architecture is Clean Architecture, layer-first: the code is split into `domain`, `data`
and `presentation`, and the presentation layer by feature ([architecture.md](architecture.md)).
The workflow is spec-driven and test-first: every behavior change starts in the spec, and a
new test of a scenario fails before its code exists ([workflow.md](../workflow.md), Changes). The documents in `doc/` and the Claude Code
subagents support both.

A new app needs setup before it works: its own two Firebase projects with Google sign-in
([guide/new-project.md](../guide/new-project.md), Connect your own Firebase projects). An App
Store release needs an Apple Developer Program membership and, with Google sign-in, Sign in with
Apple ([guide/store-release.md](../guide/store-release.md)).

## Users

- **Developers** who start a new app from the template. They replace this product spec and
  the demo behavior specs with their own ([guide/new-project.md](../guide/new-project.md)).
- **End users of the demo app:** guests (no account) and signed-in users. Authentication is
  optional: characters, character details and settings work without signing in.

## Scope

What the demo app does (details in [behavior/](behavior/)):

- Optional authentication with Firebase Auth: email and password (sign in, sign up, password
  reset), Google, and Apple on iOS. Apple is off until a project has an Apple Developer
  Program membership ([guide/setup.md](../guide/setup.md), Enable Sign in with Apple).
- Linking a password, Google and Apple to one account, and unlinking them.
- Bottom navigation with three tabs: Characters, Profile, Settings.
- Characters: a paginated, searchable list from the public Rick and Morty API, cached locally.
- Character details screen.
- Profile: sign-in entry for guests; account info, favorites, sign-in methods, sign out and
  account deletion when signed in.
- Favorites for signed-in users.
- Settings: theme (system / light / dark), language (system / English / Ukrainian), a "Share
  usage data" switch and the privacy policy.
- Crashlytics, Analytics and push notifications (Android; iOS needs an APNs key).
- Accessibility basics on every screen: screen reader labels, tap target sizes, text contrast
  and large text ([behavior/accessibility.md](behavior/accessibility.md)).
- Native splash screen.
- Two flavors, `dev` and `prod`, each with its own Firebase project.

## Devices

The one declaration of the device classes and orientations the app supports:

| Device | Orientations |
|---|---|
| phone | portrait, landscape |

- A device is `phone` or `tablet`; an orientation is `portrait` or `landscape`.
- A phone in landscape shows the portrait design: content that does not fit scrolls
  ([behavior/accessibility.md](behavior/accessibility.md), ACC-4). Only a tablet has
  mockups of its own for landscape ([design.md](design.md), Screens).
- iOS builds for the declared devices only. iPadOS runs an iPhone-only app in compatibility
  mode ([Apple QA1623](https://developer.apple.com/library/archive/qa/qa1623/_index.html),
  checked 2026-12-07).
- Android cannot keep the app off tablets in code: for an app that targets API 37,
  Android 17 ignores orientation, resizability and aspect ratio restrictions on displays
  whose smallest width is greater than 600 dp, games excepted, with no opt-out
  ([Android 17 behavior changes](https://developer.android.com/about/versions/17/changes/ff-restrictions-ignored),
  checked 2026-12-07). Without a declared tablet, the phone layout fills a tablet's window,
  and a project keeps tablets away in Google Play
  ([guide/store-release.md](../guide/store-release.md), Android).
- `tool/check_spec.dart` checks that the platform settings match the table
  ([guide/setup.md](../guide/setup.md), Devices and orientations), and
  `tool/check_design.dart` that every declared device has its mockups
  ([design.md](design.md), Layout). How a project adds tablets:
  [guide/new-project.md](../guide/new-project.md), Devices.

## Localization

Every user-facing string comes from ARB files in English (template) and Ukrainian.

## Non-goals

- Web and desktop targets.
- Sign in with Apple on Android: a user with Apple signs in there with a password or Google
  added to the account on an iPhone ([behavior/profile.md](behavior/profile.md), PRF-16,
  PRF-17).
- A feature-first architecture and domain-driven design (DDD): they pay off in much larger
  apps than the starter targets.

## Not included yet

- An own backend: account deletion removes the Firebase Auth account and local favorites only
  ([behavior/profile.md](behavior/profile.md)).
- Native deep links (Android intent filters, iOS URL schemes); the one iOS URL scheme is the
  Google Sign-In redirect ([behavior/navigation.md](behavior/navigation.md), NAV-8). How a
  project adds them: [guide/setup.md](../guide/setup.md), Deep links.
- iOS push delivery: the code is present, but an APNs key is not configured.
