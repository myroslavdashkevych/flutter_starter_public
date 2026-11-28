# Implementation: profile

**Code:** `domain/use_case/auth/delete_account_use_case.dart`,
`domain/use_case/auth/send_email_verification_use_case.dart`,
`domain/use_case/auth/reload_user_use_case.dart`; feature `presentation/profile`.
Behavior: [behavior/profile.md](../behavior/profile.md).

## Presentation

- `ProfileBloc` reads the current user from `WatchAuthStateUseCase`. It does not
  import `presentation/auth`. Sign-out and account deletion switch the page to the guest view
  without navigation.
- Sign out calls `SignOutUseCase`; delete account calls `DeleteAccountUseCase`. Both
  are a `ProfileAction` with one `droppable` handler, so no account action starts while one
  runs (PRF-9). The delete event leaves the password out of `toString()` (OBS-7).
- **Send again** and **I have verified** are `ProfileAction`s too
  (`ProfileVerificationEmailRequested`, `ProfileVerificationCheckRequested`), so they share
  the `droppable` handler (PRF-12, PRF-13). They call `SendEmailVerificationUseCase` and
  `ReloadUserUseCase`; the check takes the user from its result. The outcome is
  `verificationMessage` or `verificationFailure` in the state, cleared when the next action
  starts so the page shows the same snackbar again.
- `DeleteAccountDialog` receives the providers the sign-in page offers from `ProfilePage`,
  whose route builder takes them from `AppConfig.signInProviders`, and asks for the password
  only when the user's `reauthenticationMethod` for them is `password`; otherwise it explains
  that the user signs in again with Google or Apple, and the delete event carries no password
  (PRF-5). A `cancelled` failure ends the deletion without a failure, so the dialog closes and
  the user stays signed in.
- **Sign-in methods** calls `onSignInMethods`, which the route builder implements with
  `SignInMethodRoute` (PRF-14); the screen belongs to `presentation/auth`
  ([auth.md](auth.md), Presentation).

## Use case: `domain/use_case/auth/delete_account_use_case.dart`

Encodes a business rule (deletion only after the user is checked again):

1. Reads the current user, whose id step 4 needs after deletion ends the session; without a
   signed-in user it returns `unknown` and deletes nothing.
2. Re-authenticates with `User.reauthenticationMethod` for the offered providers of the
   event, in the order of PRF-5; a password check uses the password the dialog entered, and
   an Apple check also revokes the app's Apple token (`revokeAppleToken`, PRF-10;
   [auth.md](auth.md), Data). Apple comes first where it is offered, because only an Apple
   sign-in gives the authorization code the revocation needs; where it is not offered, an
   account with Apple alone still uses it, since it has no other method. Firebase requires a
   recent sign-in for deletion; re-authenticating first avoids the `requires-recent-login`
   error. If it fails, stop and return the failure.
3. `AuthRepository.deleteAccount()`, which also disconnects Google for a Google account
   (PRF-10).
4. `FavoriteRepository.clearForUser(uid)`. A failure is logged by the repository and does not
   fail the use case: the account is already gone. The orphaned box stays on the device and is
   not retried.

The rule for other user data stored on the device:
[architecture.md](../architecture.md), Cache or user data.

The use case also sends `account_deleted` (PRF-8) after step 3 succeeds.
