# Security

Every security rule of the app and the repository lives here. A rule belongs here when
breaking it leaks credentials, tokens or personal data, or weakens the app against an
attacker. A protection the starter does not use is recorded as a decision with its reason and
the trigger that reopens it; a rule not implemented yet says so and names the change that
implements it.

**Here:** the security rules of the app and the repository, including what an AI agent may
access; the decisions on protections the starter does not use, each with its reason and
trigger.

**Not here:** the mechanics these rules constrain ([architecture.md](architecture.md):
Networking, Logging and errors, Local storage); procedures
([guide/setup.md](../guide/setup.md), Security checklist; [guide/ci.md](../guide/ci.md);
[guide/store-release.md](../guide/store-release.md)); other rules for agents (`CLAUDE.md`);
the policy's entries (`.claude/settings.json`).

## Secrets and the repository

- No real secrets are ever committed: git history keeps them forever. A pattern is added to
  `.gitignore` before a new kind of secret enters the project.
- `config/*.json` holds non-secret values only, because they can be extracted from the
  binary.
- The starter ships without Firebase config files
  ([guide/setup.md](../guide/setup.md), Committing Firebase configs). A project created
  from it commits them: they are not secrets, they only identify the Firebase projects. Their API keys are restricted in Google Cloud Console to Firebase-related APIs
  and to the app (Android: package name + SHA-1; iOS: bundle ID)
  ([guide/setup.md](../guide/setup.md), Restrict the API keys). This limits casual misuse
  of a copied key but is easy to bypass, so it protects no data: once a project adds a
  Firebase database or storage, its Security Rules do.
- The release signing key and its passwords live only in `android/key.properties`, which is
  never committed.

## Agent access

Secrets must never reach an AI agent's context. The whole policy is `.claude/settings.json`;
what each sandbox entry is for: [guide/agent.md](../guide/agent.md), Agent sandbox. The rules
an agent follows are in the project's `CLAUDE.md`, so the agent of every developer and machine
gets the same ones.

- `permissions.deny`: never allowed. Every secret file is a `Read(...)` entry here and nowhere
  else; with the sandbox on, these entries also stop every shell command and its child
  processes from reading the file. `Edit(...)` entries stop writes the same way, so generated
  files, which generators must write, are `ask` entries.
- `permissions.ask`: only after the user's click in the chat, also in auto mode and after
  "Yes, and don't ask again". `disableBypassPermissionsMode` keeps every prompt.
- `permissions.allow`: no prompt.
- `sandbox`: on, with no unsandboxed retry and no command outside it
  (`allowUnsandboxedCommands: false`). Where it cannot run (native Windows, WSL1, Linux
  without its packages; [guide/agent.md](../guide/agent.md), Agent sandbox), Claude Code
  stops at startup instead of running commands without it (`failIfUnavailable: true`). The
  agent does not build or run the app; the user does, because a build outside the sandbox
  would execute code that sandboxed commands may change (the Flutter and pub caches). The
  files that decide what a build executes (build scripts, the Gradle wrapper,
  `local.properties`, `Package.swift`, native-assets hooks) are `ask` entries, since the
  user's builds run them.

An item changes its level by moving to another list. A new kind of secret also gets a
`Read(...)` entry in the change that adds its `.gitignore` pattern (Secrets and the
repository).

- `google-services.json` and `GoogleService-Info.plist` are denied: no tool the agent runs
  needs them. The Firebase options (`lib/app/config/firebase/`) are not: the app's tools
  compile them.
- Git output is not restricted: the sandbox guards files, not git objects, and no secret is
  ever committed.
- The sandbox refuses every connection to GitHub, so the agent cannot push while the remote
  is on GitHub; `git push` and `gh pr create` are also denied.
- `firebase` and `flutterfire` are denied: the user runs them with their Google login.
- `tool/render_design.dart` runs chrome-headless-shell in one process, without Chromium's
  own sandbox, because the agent sandbox refuses the Mach port its child processes need.
  So it starts only the browser from `~/.cache/chrome-headless-shell`, never one named by
  an argument, and `cwebp` from `PATH`; and the page it renders carries a Content Security
  Policy that blocks every script and every load but `data:` URLs.
- `Bash(...)` entries match the command text, so they stop the usual form of a command, not
  every way to run it (for example, environment dumps). The boundary is the sandbox.
- `git commit` is in `allow`: a commit stays on the machine, and only the user pushes, so
  it exposes nothing. The `PreToolUse` hooks (which commits they refuse, the plan gate,
  the agents' commands and files: [guide/agent.md](../guide/agent.md), Agent sandbox) match command
  text and paths, like `Bash(...)` entries: they stop mistakes, not a session or an agent
  that works around them, so no rule here relies on them.

## Tokens

- The Firebase ID token goes only to the app's own backend, through `backendDio`. It is
  **never** attached to a third-party API: `publicDio` carries no auth header.
- The Google ID token and the Apple authorization code go only to Firebase Auth. The app never
  logs or stores them.
- The credential of a pending Google or Apple sign-in (AUTH-17) stays in memory only, until it
  is linked or the sign-in page closes; it is never logged or stored.

## Sign-in methods

- A session started with Apple ends when Apple reports its credential revoked or not found,
  so a user who stopped using Apple for the app, or another person on a handed-over iPhone,
  keeps no session (AUTH-21, AUTH-22).
- Every change of an account's sign-in methods re-authenticates the user first, because a
  Google or Apple sign-in proves control of the new method, not of the account (PRF-16 to
  PRF-18).
- A password or email change re-authenticates the user with the current password first,
  whatever other methods the account has, and an email changes only through a link to the new
  address, so a person with an unlocked phone cannot take the account over (PRF-21,
  PRF-22). Firebase requires a recent sign-in for a password change, so that check is also
  enforced by the server.
- A pending sign-in is linked only to an account with its email (AUTH-18), so on a shared
  device it never reaches another person's account.
- **Server-side check of a change: not used.** OWASP MASVS (MASVS-AUTH-3) asks that the extra
  check before a sensitive action is enforced by the server. Firebase requires a recent
  sign-in for account deletion; its docs do not list linking or unlinking among the actions
  that need one, so the check before them is treated as running in the app only, which a
  modified build could skip. Trigger: a project adds its own
  backend, which then performs the change after its own check.
- **Verified email before use: not required.** A user whose email is not verified (PRF-11)
  uses every feature. The starter keeps no user data on a server, only favorites on the
  device, so an unverified address gives no one access to another person's data. Trigger: a
  project stores user data on its own backend; the backend then checks the `email_verified`
  claim of the Firebase ID token before it serves that data.
- **Out-of-band notice: not used.** NIST SP 800-63B and the OWASP Multifactor Authentication
  Cheat Sheet recommend telling the user, by email or push, that a sign-in method was linked or
  unlinked. Firebase sends no such email and the starter has no backend; the app shows only an
  in-app confirmation. Trigger: a project adds its own backend.

## Logs and reports

- Network logs never contain the `Authorization` header and, in `prod`, no bodies (OBS-6).
- An event never prints a secret in `toString()`, because events are logged outside `prod`
  (OBS-7).
- `TalkerBlocObserver` logs only errors in `prod` (OBS-6), because states hold user data.

## Deep links

The starter registers none
([behavior/navigation.md](behavior/navigation.md), NAV-8); these rules apply to the change
that adds them ([guide/setup.md](../guide/setup.md), Deep links).

- Only verified `https` links: Android App Links and iOS Universal Links. No custom URL
  scheme besides the Google Sign-In redirect (NAV-8), because any app can register the same
  scheme and receive the link.
- A link is input from outside the app: its path and query open a route only after the check
  of NTF-7 ([behavior/notification.md](behavior/notification.md)), both at launch and while
  the app runs.

## Personal data

What may reach crash reports and analytics:

- the Firebase UID in crash reports (OBS-2);
- route names that carry no ids (OBS-3);
- event parameters that name no person. The search term (CHR-17) is accepted as is: the
  starter sets no Analytics User-ID, so it is not linked to the account.

Never: an email address, a password, a token. Logs outside `prod` may hold user data from
states and bodies, never a password (OBS-7) or the `Authorization` header.

New data that reaches crash reports or analytics updates the store data forms
([guide/store-release.md](../guide/store-release.md), Declare the data).

## Usage data consent

- Usage data is collected only when the flavor allows it and the "Share usage data" setting is
  on (SET-7).

## Local storage

- No secure storage: Firebase Auth persists and refreshes the session itself.
- Hive stores no secrets and no sensitive personal data, so it is not encrypted: the character
  cache holds public API data and favorites hold snapshots of it. Trigger: when secrets or
  sensitive personal data must be stored, they go to the platform keystore through a new
  package, in a change of their own.
- **Device backup: the platform default.** Android and iOS back up the app's data, so the
  favorites, which have no copy on a server, survive a new phone. Android also restores the
  data when the app is reinstalled, and its backup holds the Firebase Auth session, so a
  restored app starts signed in; whether iOS restores the session to another iPhone was not
  checked. The cloud backup is end-to-end encrypted only on Android 9 or higher with a
  screen lock, and on iOS only with Advanced Data Protection; otherwise Google or Apple hold
  its keys (Android docs, "Back up user data with Auto Backup" and "Backup best practices";
  Apple Support, "iCloud data security overview"; checked 2026-12-14). Excluding the session
  would rely on an internal Firebase file name. Trigger: a project stores data that must not
  leave the device; it excludes that data from backup and device transfer, and updates the
  on-device data of `hosting/privacy.html` and `hosting/delete-account.html`.
- **iOS session after deleting the app: kept.** Firebase Auth keeps its session in the
  Keychain, and a reinstall on the same iPhone starts signed in (developer reports, such as
  Stack Overflow question 43791524, "Firebase authentication persists across app deletion",
  checked 2026-12-14; Apple does not document whether an app's Keychain items outlive it).
  The starter does not sign out on the first launch after an install: the person who
  reinstalls holds the same unlocked iPhone, and deleting an app is not signing out.
  Trigger: a project must start every install signed out.

## Release hardening

- **Obfuscation:** store builds are built with `--obfuscate --split-debug-info`, and the
  symbols are uploaded to Crashlytics
  ([guide/store-release.md](../guide/store-release.md), Crashlytics symbols).
- **Firebase App Check:** in place and off (`APP_CHECK_ENABLED` `false` in both flavors),
  because turning it on needs console setup and, on iOS, an Apple Developer Program
  membership. Enforced for Authentication (a Preview feature, checked 2026-11-24), it rejects
  sign-in and sign-up calls that do not come from the app, so a script with the app's API key
  cannot guess passwords. A project turns it on before release
  ([guide/setup.md](../guide/setup.md), App Check). A debug token is a secret: it goes only
  into the Firebase console and the developer's own run setup, never into the repository.
- **Sign-in request quotas:** the prod project lowers the default quotas of the Identity
  Toolkit API to the app's expected traffic before release, so a script that guesses
  passwords with the app's API key is stopped sooner. Firebase security checklist,
  Authentication, checked 2026-11-24; the steps: [guide/setup.md](../guide/setup.md), Limit
  sign-in requests.
- **Certificate pinning:** not used. The starter calls a public API and Firebase, and pinning
  breaks the app when a certificate rotates. Trigger: a project adds its own backend.
- **Root and jailbreak detection, runtime protection (RASP): not used.** The checks run on a
  device the attacker controls, so a modified build or a hook can skip them, and they turn
  away users of rooted or custom-ROM devices. The only credential on the device is the
  Firebase Auth session, which such a check cannot keep from a device that skips it. A
  backend that must trust the app uses App Check (above), not these checks. Trigger: a
  project handles payments, health or financial data.

## Dependencies and CI

- `permissions: contents: read`: the run's token can only read the repository.
- `persist-credentials: false` on checkout: the token is not left in `.git/config`, so later
  steps (third-party actions, package build hooks, code generators) cannot read it. The
  workflow never pushes, so it needs no stored token.
- Actions are pinned to full commit SHAs, with the version in a comment
  (`actions/checkout@<sha> # v7.0.1`): a moved tag cannot run changed code. An action is
  updated by hand to a release at least 14 days old, with its new SHA and version comment.
  No check enforces this: the age check below reads only pub.dev.
- Every direct dependency in `pubspec.yaml` has an exact version (`dio: 5.11.1`), so
  `pub upgrade` cannot move it; a new version enters only by an edit of `pubspec.yaml` that
  the diff shows. The exceptions are the `any` constraints that the SDK pins
  ([tech-stack.md](tech-stack.md), Compatibility notes); the SDK constraint keeps its range.
- `.fvmrc` names an exact Flutter version, and no other version or source, so a new
  release enters only by an edit of `.fvmrc` that the diff shows. `tool/check_spec.dart`
  checks that the file exists, names an exact release, the one of
  [tech-stack.md](tech-stack.md), Verified toolchain, and has no key besides the version
  and the FVM settings that do not touch the SDK (the `pin` rule). An update takes a stable
  release published at least 14 days before the update, for the reason the package age
  rule below gives. No check enforces its age, as for actions.
- **Flutter pinned to a commit: not used.** A commit, unlike a version, would fix the
  content of the SDK, as the SHA of an action does. But `subosito/flutter-action` takes a
  commit only on the `master` channel, by a git clone, so a commit pin would leave stable
  releases; a stable release it finds by version in Flutter's release list on
  `storage.googleapis.com` and downloads without checking the archive against a hash (its
  README and `setup.sh` on `main`, checked 2026-12-15, not those of v2.23.0, which
  `ci.yml` pins). So an archive replaced under the same version would go unnoticed.
  Developer machines have the same gap: FVM installs the version of `.fvmrc` by its number
  too, and its docs do not say how it checks a release (FVM docs, Basic commands, checked
  2026-12-15). Trigger: an installer that checks a stable release against a hash the
  repository records; `.fvmrc` or the workflow then records the hash.
- A package version enters `pubspec.lock` only from pub.dev, and only when it was published
  there at least 14 days before, transitive packages included, so the publisher, pub.dev and
  other users have time to find and retract a malicious release before it reaches the app.
  Another registry, a git or a path source would bring code whose age and origin no check
  sees. `tool/check_dependency_age.dart` checks both in CI. A version that must come sooner
  or from elsewhere (a fix of a known vulnerability) is named with its reason in a
  `Dependency-age:` trailer of a commit on the branch.
- CI installs packages with `flutter pub get --enforce-lockfile`, so it builds exactly the
  versions and archives that `pubspec.lock` records.
- Dependabot alerts report known vulnerabilities. Dependabot version update pull requests
  are not used: versions are raised by hand ([guide/ci.md](../guide/ci.md), Dependency
  updates). Security update pull requests are off, because GitHub always opens them against
  the default branch (`main`), which receives only merges from `develop`; an alert is fixed
  by a manual update.
