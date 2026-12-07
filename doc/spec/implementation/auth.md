# Implementation: auth

**Code:** `domain/entity/user.dart`, `domain/entity/sign_in_method.dart`,
`domain/entity/provider_sign_in.dart`, `domain/entity/apple_credential_state.dart`,
`domain/repository/auth_repository.dart`, `domain/use_case/auth` (account deletion:
[profile.md](profile.md)), `data/auth`, `presentation/auth`,
`presentation/_shared/widget/field/password_field.dart`, `app/auth`. Behavior:
[behavior/auth.md](../behavior/auth.md).

## Domain

- `User` entity: `id`, `email` (nullable: a provider may not supply one),
  `signInMethods`, a set of `SignInMethod` (`password`, `google`, `apple`), and
  `isEmailVerified` (PRF-11). Its `reauthenticationMethod(offeredProviders:)` is the method
  that checks the user again before account deletion, a link or an added password (PRF-5,
  PRF-16, PRF-17).
  `offeredProviders` is the set the sign-in page offers (`AppConfig.signInProviders`, AUTH-9):
  each page that leads to such an action (`ProfilePage`, `SignInMethodPage`) receives it from
  its route builder and passes it through the dialog and the event to the use case.
- `ProviderSignIn` entity: the `user` of a Google or Apple sign-in and `isNewUser`, true when
  the sign-in created the account (AUTH-8).
- `AuthRepository`:
  - `Stream<User?> authStateChanges()`
  - `Future<Result<User>> signIn({email, password})`
  - `Future<Result<User>> signUp({email, password, languageCode})`
  - `Future<Result<ProviderSignIn>> signInWithGoogle()`
  - `Future<Result<ProviderSignIn>> signInWithApple()`
  - `Future<Result<void>> sendPasswordReset({email, languageCode})`
  - `Future<Result<void>> sendEmailVerification({languageCode})`
  - `Future<Result<User>> reloadUser()`
  - `Future<Result<void>> signOut()`
  - `Future<Result<void>> reauthenticate(SignInMethod method, {password, revokeAppleToken})`
  - `Future<Result<SignInMethod?>> linkPendingSignIn()`
  - `Future<Result<void>> dropPendingSignIn()`
  - `Future<Result<void>> linkGoogle()`
  - `Future<Result<void>> linkApple()`
  - `Future<Result<void>> addPassword({password})`
  - `Future<Result<void>> changePassword({password})`
  - `Future<Result<void>> sendEmailChangeLink({newEmail, languageCode})`
  - `Future<Result<void>> unlink(SignInMethod)`
  - `Future<Result<void>> deleteAccount()`
  - `Future<Result<AppleCredentialState?>> appleCredentialState()`
  - `Stream<void> appleCredentialRevocations()`
- The use cases choose the method of `reauthenticate` (`User.reauthenticationMethod`, or the
  method being unlinked) and whether an Apple check revokes the token; `AuthRepositoryImpl` only
  turns the method into its SDK call.
- Use cases:
  - `WatchAuthStateUseCase`: the current user.
  - `SignInUseCase`, `SignUpUseCase`, `SendPasswordResetUseCase`: send the AUTH-8 event when
    the request succeeds.
  - `SignInWithGoogleUseCase`, `SignInWithAppleUseCase`: send `sign_up` when `isNewUser`,
    otherwise `login`.
  - `SignOutUseCase`.
  - The linking use cases (Account linking): send the AUTH-19 events.
  - `ChangePasswordUseCase`, `ChangeEmailUseCase` (Password and email change): send the
    AUTH-20 events.
  - `CheckAppleCredentialUseCase`, `WatchAppleCredentialRevocationsUseCase` (Apple
    credential state).
  - Account deletion and the verification actions of the profile: [profile.md](profile.md).

## Data

- `AuthFirebaseDataSource` (`data_source/auth_firebase_data_source.dart`) is the only class
  that calls `FirebaseAuth`, which `auth_firebase_module.dart` provides. It translates
  `FirebaseAuthException.code` into `AuthFirebaseException(failure)`
  (`mapper/auth_failure_mapper.dart`), and `AuthRepositoryImpl` returns that failure and
  logs only an unknown code. `network-request-failed` becomes `NetworkFailure`, like any
  other network error; every other code becomes `AuthFailure(reason)`: `invalidCredentials`,
  `emailAlreadyInUse`, `weakPassword`, `passwordDoesNotMeetRequirements`
  (`password-does-not-meet-requirements`: the project's password policy; taken from the
  `firebase_auth` 7.1.0 source), `invalidEmail`, `userDisabled`, `tooManyRequests`,
  `requiresRecentLogin`, `accountExistsWithDifferentCredential`, `userMismatch`,
  `credentialAlreadyInUse`, `cancelled` (`canceled`: the Apple dialog closed), `unknown`
  (also `provider-already-linked` and `no-such-provider`, which the screen never causes).
- `authStateChanges()` follows `FirebaseAuth.userChanges()`, which also emits when a method is
  linked or unlinked, so every reader of the user sees the new methods (PRF-15, PRF-11).
- `AuthGoogleDataSource` (`data_source/auth_google_data_source.dart`, type `google`) is the
  only class that calls `GoogleSignIn`, which `auth_google_module.dart` provides
  (`GoogleSignIn.instance`). It initializes `GoogleSignIn` on its first call, so a flavor with
  Google off never initializes it, and gives the ID token of the chosen account, which is never
  logged. `GoogleSignInException` becomes `AuthGoogleException(failure)`: `canceled` →
  `cancelled`, `userMismatch` → `userMismatch`, every other code → `unknown`.
- Google sign-in: `AuthGoogleDataSource.idToken()`, then
  `signInWithCredential(GoogleAuthProvider.credential(idToken:))`. Apple sign-in:
  `signInWithProvider(AppleAuthProvider())`, natively on iOS; no Apple package and no nonce of
  our own (the reasons: [tech-stack.md](../tech-stack.md), Intentionally not included).
- `reauthenticate` checks the password with `EmailAuthProvider.credential` and Google with a
  new Google ID token; without a password, the password method fails as `unknown` and is
  logged, because the page always asks for it. Apple re-authenticates with
  `reauthenticateWithProvider`; with `revokeAppleToken` (deletion, unlinking Apple) it then
  revokes the app's Apple token with the authorization code of that sign-in
  (`revokeTokenWithAuthorizationCode`), because the code exists only in that credential
  (PRF-10, PRF-18).
- `signOut` and `deleteAccount` read the user's methods first: a Google user is also signed out
  of `GoogleSignIn` (AUTH-12) or disconnected from it after the deletion (PRF-10). Both Google
  calls are logged on failure and never returned: the app session has already ended.
- With email enumeration protection (default for Firebase projects created on or after
  15 September 2023), wrong email and wrong password both arrive as `invalid-credential` →
  `invalidCredentials`.
  Sign-up is not covered: an address that has an account still returns
  `email-already-in-use` (AUTH-6; Identity Platform docs, "Enable or disable email
  enumeration protection", checked 2026-11-22).
- A password reset treats `user-not-found` as success (AUTH-7).
- `signUp` creates the account, then sends the verification email; a failed send is logged
  with `_logFailure` and the sign-up still succeeds (AUTH-13).
- Every email request carries the `languageCode` of the language the page shows
  (`Localizations.localeOf`). `AuthFirebaseDataSource` sets it with
  `FirebaseAuth.setLanguageCode` right before the send, so Firebase uses the template of that
  language (AUTH-14). The Firebase docs "Manage users" (Android, which shows
  `setLanguageCode`), "Customize email action handlers" and the Help Center article on email
  templates (checked 2026-11-25) list no template languages, so whether Firebase has a
  Ukrainian template is not documented ([guide/setup.md](../../guide/setup.md), Auth email
  language).
- `reloadUser` calls `User.reload()` and returns `currentUser`: no Firebase docs say that the
  user stream emits after a reload (PRF-13).
- `AuthFirebaseDataSource` implements `TokenProvider` for `backendDio`
  ([architecture.md](../architecture.md), Networking; where the token may go:
  [security.md](../security.md), Tokens).
- `mapper/user_mapper.dart` maps Firebase's `User` to the `User` entity, with the provider ids
  `password`, `google.com` and `apple.com` as `signInMethods`, and maps a `SignInMethod` to its
  provider id and back (`unlink`, the pending sign-in);
  `mapper/provider_sign_in_mapper.dart` maps a `UserCredential` to `ProviderSignIn`.

## Account linking

Checked 2026-11-23 against `firebase_auth` 7.1.0 and its sources, the Firebase docs "Users in
Firebase projects" (Verified email addresses) and "Link multiple auth providers to an account"
(Flutter), and the Identity Platform docs "Linking multiple providers to an account".

- **The project setting.** `account-exists-with-different-credential` exists only with
  "Link accounts that use the same email" (Authentication, Settings, User account linking),
  the Firebase default; [guide/setup.md](../../guide/setup.md), Firebase, keeps it.
- **When Firebase reports it.** Google is a trusted provider for `@gmail.com` addresses and
  Apple always. A Google sign-in with a `@gmail.com` address never raises the error. It arises
  for a Google account on another domain whose address has a password or Apple account. With
  email enumeration protection the app cannot ask which method an address has
  (`fetchSignInMethodsForEmail` is not in `firebase_auth` 7.1.0), so AUTH-17 names no method.
- **A trusted provider replaces an unverified password.** When an account has a password and
  an unverified email, a sign-in with a trusted provider for that address does not raise the
  error: "the trusted provider overwrites the untrusted provider" (Firebase docs), and Identity
  Platform docs state that it removes the password to prevent pre-account takeover. The user
  then signs in only with that provider. PRF-11 asks password users to verify the email, and
  PRF-17 lets the user add the password back.
- **Pending sign-in** (AUTH-17, AUTH-18). `AuthFirebaseDataSource` keeps the credential of the
  failed sign-in in memory with the error's email: `FirebaseAuthException.credential`, which the
  native plugins fill (on iOS a handle to a native credential, valid in this process only), and
  for Google, when it is empty, a credential built from the Google ID token. Without an email
  nothing is kept. `linkPending()` clears the slot, then links with `linkWithCredential` only
  when the signed-in user's email matches (case-insensitive). `SignInBloc.close()` drops the
  slot.
- **Profile actions.** `LinkSignInMethodUseCase`, `AddPasswordUseCase` and
  `UnlinkSignInMethodUseCase` call `reauthenticate` (the rule:
  [security.md](../security.md), Sign-in methods; link and add by
  `User.reauthenticationMethod`, unlink with the method being removed), then call
  `linkGoogle` (`linkWithCredential` with a new Google ID token), `linkApple`
  (`linkWithProvider(AppleAuthProvider())`), `addPassword`
  (`linkWithCredential(EmailAuthProvider.credential(...))` with the user's email) or `unlink`
  (`User.unlink(providerId)`; for Google then `GoogleSignIn.disconnect`, logged on failure).
  `UnlinkSignInMethodUseCase` refuses the last method; `AddPasswordUseCase` refuses an account
  without an email or with a password.
- **Adding a password with email enumeration protection.** The Identity Platform docs ("Enable
  or disable email enumeration protection", checked 2026-11-23) say that `linkWithCredential`
  with an `EmailAuthCredential` no longer works, and name the REST `signUp` with the user's
  `idToken` as the way to link a password. In the Firebase iOS SDK 13.2.0
  (`ios/Runner.xcworkspace/xcshareddata/swiftpm/Package.resolved`), `User.link(with:)` passes
  an email credential through `link(withEmailCredential:)` to `link(withEmail:password:...)`
  (`FirebaseAuth/Sources/Swift/User/User.swift`, read 2026-11-24), which sends that `signUp`
  request with the ID token. So, by its source, `addPassword` should work on iOS with the
  protection on. The Android SDK is not open source.

## Password and email change

Checked 2026-11-24 against `firebase_auth` 7.1.0, the Firebase iOS SDK 13.2.0 sources
(`FirebaseAuth/Sources/Swift/User/User.swift` and `UserProfileUpdate.swift`), the Identity
Platform docs "Enable or disable email enumeration protection" and the Firebase docs "Manage
user sessions".

- **The calls.** `ChangePasswordUseCase` and `ChangeEmailUseCase` refuse a user without a
  password or an email (`unknown`), call `reauthenticate(SignInMethod.password)`, then
  `changePassword` (`User.updatePassword`) or `sendEmailChangeLink` (`setLanguageCode`, then
  `User.verifyBeforeUpdateEmail` without `ActionCodeSettings`, so Firebase's own page handles
  the link; AUTH-14).
- **`updatePassword` with email enumeration protection.** The Identity Platform page blocks
  `setAccountInfo` only for changing the email and for linking an email/password provider.
  The iOS SDK sends `updatePassword` as a `SetAccountInfoRequest` with only `password` set, so
  it is neither of the two blocked uses.
- **Email change.** With the protection on, `updateEmail` and `setAccountInfo` no longer
  change the email; `verifyBeforeUpdateEmail` sends a link, and the email changes when it is
  opened. An address that has an account gets no link and the call returns no error, so
  `email-already-in-use` never arrives (PRF-23). The app keeps showing the current email,
  because nothing in the app changes until then (PRF-22).
- **Sessions.** Firebase revokes the refresh tokens on a password or email change. The iOS SDK
  stores the new tokens of the `SetAccountInfo` response, so the device that changes the
  password stays signed in (PRF-21). Other devices, and this device after the email link is
  opened (PRF-25), keep their ID token and are signed out when refreshing it fails; an ID
  token lives an hour, which gives the "within an hour" of the PRF-21 confirmation
  (`signInMethodPasswordChanged`) and the "at the latest an hour later" of PRF-25.
- **The old address.** Firebase's "Email address change" template lets the owner of the old
  address revert a change; the docs tie it to `updateEmail` and say nothing about
  `verifyBeforeUpdateEmail`, so the spec promises nothing about it.

## Apple credential state

Checked 2026-11-24 against Apple's docs for `ASAuthorizationAppleIDProvider`
(`getCredentialState(forUserID:completion:)`, `CredentialState`,
`credentialRevokedNotification`), WWDC22 session 10122 ("Enhance your Sign in with Apple
experience"), TN3194 ("Handling account deletions and revoking tokens for Sign in with
Apple"), the Firebase iOS SDK source `UserInfoImpl.swift` and the Identity Platform REST
reference (`ProviderUserInfo`). Apple recommends the check; it does not require it.

- **Which session.** Only a session started with Apple: the ID token's sign-in provider
  (`IdTokenResult.signInProvider`, the claim `firebase.sign_in_provider`) is `apple.com`.
  `getCredentialState` answers for the Apple Account signed in on the device, so an account
  that has Apple but signed in with a password on an iPhone with another Apple Account would
  get `notFound` and be signed out at every launch. A revoked Apple method of such an account
  stays listed until the user unlinks it (PRF-18).
- **The app's own revocation.** Account deletion and unlinking Apple revoke the app's Apple
  token before they delete or unlink (PRF-10, PRF-18). A check in between would sign the user
  out and make the deletion fail on a missing user, so:
  - from the start of that revocation, also a failed one, `AuthFirebaseDataSource` treats the
    session as not started with Apple, until the next `signInWithApple` (not
    `linkWithApple`) or the next launch: the flag is in memory only;
  - after Apple answers, `appleCredentialState()` asks for the Apple session again and
    returns null unless it is the same Apple user, so a check that started before the
    revocation (on the return to the foreground after Apple's dialog) changes nothing.

  After the deletion or the unlink the `apple.com` entry is gone anyway. When either fails
  after a successful revocation, the user stays signed in for the rest of the run, and the
  next launch finds the credential revoked and signs out with the AUTH-22 message.
- **The Apple user id.** The `uid` of the `apple.com` entry in `providerData`. The Firebase
  iOS SDK sets it from the server's `federatedID`, "the user's identifier at the Identity
  Provider"; `getCredentialState` expects the `user` value of Apple's credential. No source
  states that the two are equal for `apple.com`.
- **Channel.** `AuthAppleDataSource` (type `apple`) calls the `MethodChannel`
  `flutter_starter/apple_credential` (`getCredentialState` with `userId`, answering
  `authorized`, `revoked`, `notFound`, `transferred` or `unknown`) and listens to the
  `EventChannel` `flutter_starter/apple_credential_revoked`. `AppleCredentialChannel` in
  `ios/Runner/AppDelegate.swift` answers both; it replies on the main queue, since Apple's
  docs name no thread for the completion. A `PlatformException` becomes
  `AuthAppleException(unknown)`, which the repository logs like any unknown failure.
- **Repository.** `appleCredentialState()` returns null without an Apple session, logs a
  `transferred` state as a warning (migrating the identifier needs a server) and fails as
  `unknown` for a name it does not know. `appleCredentialRevocations()` logs a stream error
  instead of emitting it.
- **Use case.** `CheckAppleCredentialUseCase` signs out on `revoked` and `notFound`, as
  Apple's sample "Implementing User Authentication with Sign in with Apple" does, and returns
  whether it did; every other state and every failure keep the session (AUTH-23).
- **Triggers.** `app/auth/apple_credential_check.dart` runs the use case after the first frame,
  on `AppLifecycleListener.onResume` and on each revocation, one run at a time, and does
  nothing when `AppConfig.signInProviders` has no Apple (AUTH-9). After a sign-out it shows the
  snackbar through the `scaffoldMessengerKey` that `bootstrap.dart` gives `App` (AUTH-22).

## Presentation

- `AuthBloc` (global singleton): follows `WatchAuthStateUseCase` with `emit.forEach`, started
  by its constructor; states: `unknown`, `authenticated(user)`, `unauthenticated`. It only
  reacts: sign-out is requested by `ProfileBloc` through `SignOutUseCase`.
- `SignInBloc`, `SignUpBloc`, `ResetPasswordBloc` with form validation (AUTH-1 to AUTH-3) from
  `bloc/auth_validator.dart`: `validateEmail` on every form, `validateNewPassword` (the
  length limits, in Unicode code points as NIST SP 800-63B-4, section 3.1.1.2, asks) on
  sign-up, `validatePassword` (non-empty) on sign-in. No field sets `maxLength`, so an
  over-long value gets a message instead of being cut.
  Their submit handler is `droppable`, so a repeated submit is ignored while one runs
  (AUTH-4). `SignInBloc` handles its three events (`SignInSubmitted`,
  `SignInWithGoogleRequested`, `SignInWithAppleRequested`) in one `droppable` handler, so no
  request starts while another runs; a `cancelled` failure restores the state from before the
  request (AUTH-11). Their submit events leave the password out of `toString()` (OBS-7). They
  call the use case of their form, which sends the AUTH-8 event. Failures become messages in
  `presentation/_shared/l10n` ([architecture.md](../architecture.md), Result and failure).
  On success `SignInState.signedInWith` holds the method used (`SignInMethod`).
- While `isSubmitting` is true (AUTH-4), `AuthFormLayout` shows a `LinearProgressIndicator`
  at the top of the body, over the form's padding, so the form does not move; the page
  disables every field and button, the password toggles included. The submit button keeps
  its label, and the Google and Apple buttons fade the same way (Sign-in buttons).
- Autofill (AUTH-15): `EmailField` has `AutofillHints.email`; `PasswordField` takes
  `AutofillHints.password` on sign-in and `AutofillHints.newPassword` on sign-up.
  `AuthFormLayout` wraps each form in one `AutofillGroup` with `onDisposeAction:
  AutofillContextAction.cancel`, so leaving a page saves nothing. Sign-in, after an email
  sign-in only, and sign-up call `TextInput.finishAutofillContext()` before `onSuccess`, which
  asks the platform to save. On iOS that saving, and strong password suggestions, work only
  with associated domains (Flutter 3.50.0 docs, `EditableText.autofillHints`), which the
  starter does not set up ([guide/setup.md](../../guide/setup.md), Associated domains);
  filling saved passwords works without them.
- `PasswordField` keeps whether its password is shown in its own `State` (AUTH-16,
  [architecture.md](../architecture.md), State management); the toggle's `tooltip` is its
  screen reader label. Flutter enables iOS smart quotes and dashes whenever `obscureText` is
  false, so the field disables them, and Android keyboard learning
  (`enableIMEPersonalizedLearning`), in both states. On iOS the field sets `keyboardType` to
  `TextInputType.visiblePassword` in both states (AUTH-16.5), which Flutter maps to
  `UIKeyboardTypeASCIICapable`: the iOS engine applies a changed keyboard type only when the
  field gains focus, and on a toggle it reloads the keyboard only for `obscureText`
  (Flutter 3.50.1, `FlutterTextInputPlugin.mm`, `updateConfig`), so the type never changes
  on a tap. Android keeps `TextInputType.text`: a hidden `visiblePassword` would override
  the password variation that `obscureText` sets, and a shown password already gets the
  visible password variation because suggestions are off (Flutter 3.50.1,
  `TextInputPlugin.inputTypeFromTextInputType`). The toggle's focus node skips
  traversal, so "next" on the keyboard reaches the next field.
- Keyboard action (AUTH-4): `EmailField` and `PasswordField` take `textInputAction` and
  `onSubmitted`. Each page passes `TextInputAction.next` to every field but the last, and
  `TextInputAction.done` with its `_handleSubmit`, the method its submit button calls, to the
  last.
- `SignInPage` receives the provider methods to show in its constructor. Its route builder
  takes them from `AppConfig.signInProviders(platform)`: Google when `AUTH_GOOGLE_ENABLED` is
  true, Apple when `AUTH_APPLE_ENABLED` is true and the platform is iOS (AUTH-9).
- Pending link (AUTH-17, AUTH-18): a provider failure
  `accountExistsWithDifferentCredential` sets `SignInState.pendingLink` instead of `failure`,
  and the page shows the explanation in place of the failure text. Every later state keeps
  `pendingLink`. After any successful sign-in the handler calls `LinkPendingSignInUseCase` and
  sets `linkOutcome` (`linked` or `notLinked`) with `signedInWith`; the page shows the outcome
  in a snackbar of the app's `ScaffoldMessenger` before `onSuccess`, so it stays visible on
  `/profile`.
- Sign-in methods (SCR-11): `SignInMethodPage` and `SignInMethodBloc` belong to this feature,
  which owns the validators they reuse. `PasswordField` lives in
  `presentation/_shared/widget/field`, because the delete-account dialog of `profile` uses it
  too. The page receives the provider methods like `SignInPage`; its route builder is
  `SignInMethodRoute` under `/profile`. The Bloc follows `WatchAuthStateUseCase`
  (`restartable`) and handles the sealed `SignInMethodAction` (dialog opened, link, add
  password, unlink) in one `droppable` handler (PRF-19); a `cancelled` failure leaves no failure. Adding a password validates with
  `validateNewPassword` and `validateConfirmation` first. Opening a dialog sends
  `SignInMethodDialogOpened`, which clears the failure and field errors of an earlier dialog.
  `SignInMethodDialog` confirms each action, asks for the current password when the check is
  the password, stays open while the request runs and closes on success or a cancel; it reads
  the user once, so its text does not change while the methods do. The page shows an empty
  body while the user is unknown or null (a session that ends while it is open; Profile then
  shows the guest view).
- Password and email change (PRF-20 to PRF-22): **Change email** and **Change password** are
  rows of their own, below the email and the password row, because a button next to the
  email leaves no room at 200% text (ACC-4). They open `SignInMethodDialog` with
  `changePassword` (current password, then the new password pair) or `changeEmail` (current
  password, then the new address). Their events are `SignInMethodAction`s, so the `droppable`
  handler covers them (PRF-19). The Bloc validates first: the current password with
  `validatePassword`, the new one with `validateNewPassword` and `validateConfirmation`, the
  address with `validateEmail` and against the current one, ignoring case
  (`AuthFieldError.emailUnchanged`). A success sets `SignInMethodState.outcome`, which the
  page shows in a snackbar and the next action clears.

## Sign-in buttons

Rules checked 2026-11-19: Google, "Sign in with Google Branding Guidelines"; Apple, Human
Interface Guidelines, "Sign in with Apple".

- Both buttons say "Continue with …" (localized), have the same width and a visual height of
  44 with a 48 tap target (ACC-2), and are stadiums, which both rule sets allow; the app's
  own buttons have the `control` radius of `AppRadius`. Apple's
  comes first: both rule sets ask for equal prominence. Their sizes, Google's brand values
  below included, are in `AppSize`.
- `GoogleSignInButton` is drawn by Flutter in Google's "Light" theme in both app themes:
  fill, text and outline colors are the brand values `googleButton`, `onGoogleButton` and
  `googleButtonOutline`, the same in both `AppColor` records, read through
  `AppColorExtension`. Apple has no
  dark style for a dark background, so white is the only pair with the same visual weight in
  both themes. The text uses the theme's `labelLarge` (Inter Medium): Google names Google Sans
  Medium, whose open version (Google Sans Flex) lists no Cyrillic. The padding before the logo,
  after the logo and after the text is Google's: 12 / 10 / 12 on Android, 16 / 12 / 16 on iOS.
- The "G" (`assets/image/auth/google_logo.png`, 1x to 3x) is the 20 × 20 centre of the
  "Theme=Light, Show text=No, Shape=Square" PNGs of Google's `signin-assets.zip`, unchanged;
  the bundle has no standalone "G", and its SVGs use a gradient Flutter cannot render without
  a new package. Google forbids a recolored, monochrome, stretched or self-made "G".
- Disabled (AUTH-4), each button is drawn whole, the "G" and Apple's logo included, with the
  theme's disabled opacity (`theme.disabledColor`), so both fade alike. Neither rule set
  describes a disabled state (checked 2026-11-22), so this is the starter's choice; in the
  dark theme the faded buttons look grey, while both rule sets otherwise ask for white
  buttons and an unchanged "G".
- `AppleSignInButton` shows Apple's system button (`ASAuthorizationAppleIDButton`, type
  `continue`, style `whiteOutline` in the light theme and `white` in the dark one) in an iOS
  platform view, which `AppleSignInButtonFactory` in `ios/Runner/AppDelegate.swift` creates.
  The repository holds no Apple artwork: the logo files of Apple Design Resources come with a
  license for mock-ups only. The native button takes no touches; the Flutter widget above it
  handles the tap, the ripple and the screen reader label. Widget tests answer the platform
  views channel (`test/helper/platform_view.dart`), so the view keeps its place in the layout.

## Device checks

What the sections above rest on but no device has confirmed yet. A project that checks an item
removes it here. The Apple items need an Apple Developer Program membership
([tech-stack.md](../tech-stack.md), Compatibility notes). Steps exist for the password
policy code ([guide/setup.md](../../guide/setup.md), Password policy), the email language
(Auth email language there) and the Apple items (Enable Sign in with Apple there); the
others are checked by running the requirement's scenarios.

- **Errors and emails:** a password that breaks the project's password policy arrives as
  `password-does-not-meet-requirements` (AUTH-5); Firebase sends the auth emails in Ukrainian
  (AUTH-14).
- **Account linking:** a trusted provider replaces an unverified password;
  `account-exists-with-different-credential` arrives with its `credential` on Android for a
  Google account on another domain, and whether an Apple sign-in ever raises it (AUTH-17);
  `addPassword` works with email enumeration protection on, on iOS and Android (PRF-17).
- **Password and email change:** `updatePassword` works with the protection on, on Android
  and iOS, and this device stays signed in after it on Android (PRF-21); other devices and,
  after the email link, this device are signed out within an hour (PRF-21, PRF-25); whether
  the old address gets the revert email.
- **Sign in with Apple:** sign-in, cancel, deletion and token revocation (AUTH-10, AUTH-11,
  PRF-10).
- **Apple credential state:** the Swift code; iOS posts `credentialRevokedNotification` when
  the user stops using Apple for the app; the `providerData` uid equals Apple's user
  identifier (an `authorized` state right after an Apple sign-in confirms it); the sign-in
  provider of the ID token after an Apple re-authentication (AUTH-21 to AUTH-23).
