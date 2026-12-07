# Profile

Guest or account view, sign-in methods, sign-out and account deletion. Implementation:
[implementation/profile.md](../implementation/profile.md); the Sign-in methods screen:
[implementation/auth.md](../implementation/auth.md).

## Requirements

- **PRF-1** While the auth state is unknown, the profile page shows an empty body, so the
  sign-in button does not flash.
  - **PRF-1.1** GIVEN the auth state is not known yet WHEN the Profile tab opens THEN the body is empty
- **PRF-2** A guest sees a short explanation and **Sign in**, which opens `/sign-in`.
  - **PRF-2.1** GIVEN a guest WHEN the Profile tab opens THEN the explanation and **Sign in** are shown
  - **PRF-2.2** WHEN the guest taps **Sign in** THEN `/sign-in` opens
- **PRF-3** A signed-in user sees their email and the entries **Favorites**, **Sign-in
  methods**, **Sign out** and **Delete account**. **Favorites** opens
  `/profile/favorite-list`.
  - **PRF-3.1** GIVEN a signed-in user WHEN the Profile tab opens THEN the email and the four entries are
    shown
  - **PRF-3.2** WHEN the user taps **Favorites** THEN `/profile/favorite-list` opens
- **PRF-4** **Sign out** asks for confirmation, then signs the user out. The page switches to the
  guest view without navigation. A failed sign-out shows its failure message in a SnackBar.
  - **PRF-4.1** WHEN the user taps **Sign out** and confirms THEN the user is signed out and the guest view
    is shown on the same page
  - **PRF-4.2** WHEN the user cancels THEN nothing changes
  - **PRF-4.3** WHEN sign-out fails THEN a SnackBar shows the failure message
- **PRF-5** **Delete account** shows a warning that the action is permanent, then checks the
  user again, and deletes the account only after that check, with the first linked one of:
  Apple where the sign-in page offers it (AUTH-9), the password, Google, Apple.
  - **PRF-5.1** WHEN the user taps **Delete account** THEN a warning dialog explains that the action is
    permanent
  - **PRF-5.2** GIVEN an account with a password and without Apple WHEN the user confirms and enters the
    correct password THEN the account is deleted and the guest view is shown without navigation
  - **PRF-5.3** GIVEN an account with Apple, with or without other methods, on a device that offers Apple
    sign-in WHEN the user confirms and completes the Apple sign-in THEN the account is deleted
    and the guest view is shown without navigation
  - **PRF-5.4** GIVEN an account with a password and Apple on a device that does not offer Apple sign-in
    WHEN the user confirms and enters the correct password THEN the account is deleted
  - **PRF-5.5** GIVEN an account that signs in only with Google WHEN the user confirms and completes the
    Google sign-in THEN the account is deleted and the guest view is shown without navigation
  - **PRF-5.6** GIVEN the check is a provider sign-in WHEN the user cancels it THEN nothing is deleted, no
    message is shown and the user stays signed in
- **PRF-6** Deleting the account also deletes the user's favorites stored on the device. A
  failure to delete them does not fail the account deletion.
  - **PRF-6.1** WHEN the account is deleted THEN the user's favorites are removed from the device
  - **PRF-6.2** WHEN removing the favorites fails THEN the account deletion still counts as successful
- **PRF-7** A failed deletion shows a localized message for a wrong password, a different
  Google or Apple account than the signed-in one, a network failure or too many requests, and
  the user stays signed in.
  - **PRF-7.1** WHEN the user enters a wrong password THEN the wrong password message is shown and the user
    stays signed in
  - **PRF-7.2** WHEN the user signs in again with a different Google or Apple account THEN the matching
    message is shown and the user stays signed in
  - **PRF-7.3** WHEN deletion fails because of the network or too many requests THEN the matching message
    is shown and the user stays signed in
- **PRF-8** `account_deleted` is sent when the account has been deleted.
  - **PRF-8.1** WHEN deletion succeeds THEN `account_deleted` is sent
  - **PRF-8.2** WHEN deletion fails THEN no event is sent
- **PRF-9** While sign-out or account deletion runs, a repeated request starts nothing new.
  - **PRF-9.1** GIVEN account deletion runs WHEN deletion is requested again THEN no second request starts
  - **PRF-9.2** GIVEN sign-out runs WHEN sign-out is requested again THEN no second request starts
- **PRF-10** Deleting an account that is checked with Apple (PRF-5) revokes the app's Apple
  token, whatever other methods it has, and deleting one that has Google disconnects the app
  from the Google account. A failure to disconnect Google does not fail the account deletion.
  - **PRF-10.1** GIVEN a device that offers Apple sign-in WHEN an account with Apple is deleted THEN its
    Apple token is revoked before the account is deleted
  - **PRF-10.2** GIVEN a device that offers Apple sign-in WHEN an account with a password and Apple is
    deleted THEN its Apple token is revoked
  - **PRF-10.3** GIVEN a device that does not offer Apple sign-in WHEN an account with a password and Apple
    is deleted THEN the account is deleted and its Apple token is not revoked
  - **PRF-10.4** WHEN an account with Google is deleted THEN the app is disconnected from the Google account
  - **PRF-10.5** WHEN disconnecting Google fails THEN the account deletion still counts as successful
- **PRF-11** A signed-in user with a password whose email is not verified sees a notice that
  the email is not verified, with **Send again** and **I have verified**. A user without a
  password, or with a verified email, sees no notice.
  - **PRF-11.1** GIVEN a signed-in user with a password and an unverified email WHEN the Profile tab opens
    THEN the notice with both actions is shown
  - **PRF-11.2** GIVEN a signed-in user with a verified email WHEN the Profile tab opens THEN no notice is
    shown
  - **PRF-11.3** GIVEN a signed-in user who signs in only with Google or Apple WHEN the Profile tab opens
    THEN no notice is shown
- **PRF-12** **Send again** sends a new verification email and confirms that it was sent; a
  failure shows the localized message for its reason (AUTH-5), and a repeated tap while one
  runs starts no second request.
  - **PRF-12.1** WHEN the user taps **Send again** and the email is sent THEN a confirmation is shown
  - **PRF-12.2** WHEN sending fails because of the network or too many requests THEN the matching message is
    shown
  - **PRF-12.3** GIVEN a request runs WHEN **Send again** is tapped again THEN no second request starts
- **PRF-13** **I have verified** checks the address again with Firebase: a verified address
  removes the notice, an unverified one shows that the email is not verified yet, and a
  repeated tap while one runs starts no second request.
  - **PRF-13.1** GIVEN the user opened the link in the email WHEN the user taps **I have verified** THEN the
    notice disappears
  - **PRF-13.2** GIVEN the user has not opened the link WHEN the user taps **I have verified** THEN a message
    says the email is not verified yet and the notice stays
  - **PRF-13.3** GIVEN a check runs WHEN **I have verified** is tapped again THEN no second request starts
- **PRF-14** A signed-in user sees **Sign-in methods** on the Profile page, which opens
  `/profile/sign-in-method` (SCR-11).
  - **PRF-14.1** WHEN the user taps **Sign-in methods** THEN `/profile/sign-in-method` opens
- **PRF-15** **Sign-in methods** lists the password and every provider the sign-in page offers
  (AUTH-9), each marked as linked or not, with **Link** or **Add** for a missing one and
  **Unlink** for a linked one; the last linked method has no **Unlink**.
  - **PRF-15.1** GIVEN an account with a password and Google WHEN the screen opens THEN both are linked and
    both have **Unlink**
  - **PRF-15.2** GIVEN an account with Google only WHEN the screen opens THEN Google has no **Unlink** and
    the password has **Add**
  - **PRF-15.3** GIVEN Apple sign-in is not offered on the device (AUTH-9) WHEN the screen opens THEN Apple
    is not listed
  - **PRF-15.4** GIVEN an account without an email WHEN the screen opens THEN the password is not listed
- **PRF-16** **Link** for Google or Apple first re-authenticates the user with an existing
  method, chosen as in PRF-5, then runs the new provider's sign-in and links it to the
  account; a cancel changes nothing and shows no message.
  - **PRF-16.1** GIVEN an account with a password and without Apple WHEN the user taps **Link** for Google
    THEN the password is asked first, and Google's sign-in runs only after it is correct
  - **PRF-16.2** GIVEN an account with a password and Apple on a device that does not offer Apple sign-in
    WHEN the user taps **Link** for Google THEN the password is asked first
  - **PRF-16.3** WHEN the user completes the re-authentication and the provider sign-in THEN the provider is
    shown as linked
  - **PRF-16.4** WHEN the user cancels the re-authentication or the provider sign-in THEN nothing changes
    and no message is shown
  - **PRF-16.5** WHEN the re-authentication fails THEN the PRF-7 message is shown and nothing is linked
  - **PRF-16.6** WHEN the provider account is linked to another account THEN the AUTH-5 message is shown
  - **PRF-16.7** GIVEN an account with a password and Apple on a device that offers Apple sign-in
    WHEN the user taps **Link** for Google THEN Apple's sign-in runs first, and Google's sign-in
    runs only after it
- **PRF-17** **Add** for the password asks for a new password and its confirmation under the
  sign-up rules (AUTH-2, AUTH-3, AUTH-15, AUTH-16), then re-authenticates the user with a
  method chosen as in PRF-5 (Apple or Google, since the account has no password), and adds the
  password for the account's email.
  - **PRF-17.1** WHEN the user enters a valid password twice and completes the re-authentication THEN the
    password is shown as linked and the user can sign in with the email and that password
  - **PRF-17.2** WHEN the user cancels the re-authentication THEN nothing changes and no message is shown
  - **PRF-17.3** WHEN the password breaks AUTH-2 or AUTH-3 THEN a validation message is shown and no
    request is sent
- **PRF-18** **Unlink** asks for confirmation, re-authenticates the user with the method being
  removed (the password dialog for the password), then removes it: unlinking Apple revokes the
  app's Apple token, unlinking Google disconnects the app from the Google account, and a
  failure to disconnect Google does not fail the unlink.
  - **PRF-18.1** WHEN the user confirms and completes the re-authentication THEN the method is shown as not
    linked
  - **PRF-18.2** WHEN the user cancels the confirmation or the provider sign-in THEN nothing changes
  - **PRF-18.3** WHEN the user re-authenticates with a wrong password or another Google or Apple account
    THEN the PRF-7 message is shown and the method stays linked
  - **PRF-18.4** WHEN Apple is unlinked THEN its Apple token is revoked
  - **PRF-18.5** WHEN Google is unlinked THEN the app is disconnected from the Google account
- **PRF-19** On **Sign-in methods**, while a link, add, unlink, password change or email
  change runs, a repeated request starts nothing new.
  - **PRF-19.1** GIVEN a request runs WHEN any action is requested THEN no second request starts
- **PRF-20** **Sign-in methods** shows the account's email; for an account with a password it
  offers **Change email** below the email and **Change password** below the password row. An
  account without a password has neither.
  - **PRF-20.1** GIVEN an account with a password WHEN the screen opens THEN the email is shown with
    **Change email**, and **Change password** is shown
  - **PRF-20.2** GIVEN an account that signs in only with Google or Apple WHEN the screen opens THEN the
    email is shown without **Change email**, and **Change password** is not shown
  - **PRF-20.3** GIVEN an account without an email WHEN the screen opens THEN no email is shown
- **PRF-21** **Change password** asks for the current password, the new password and its
  confirmation, checks the current password with Firebase, then sets the new one; the user
  stays signed in on this device, and a confirmation says that other devices will be signed
  out.
  - **PRF-21.1** WHEN the user enters the correct current password and a valid new password twice THEN the
    password is changed, the dialog closes and the confirmation is shown
  - **PRF-21.2** WHEN the current password is empty THEN **Change** is disabled and no request is sent
  - **PRF-21.3** WHEN the new password breaks AUTH-2 (sign-up rules) or AUTH-3 THEN a validation message is
    shown and no request is sent
  - **PRF-21.4** WHEN the dialog opens THEN the current password field is marked as the current password
    and both new fields as a new password (AUTH-15), and every field has the AUTH-16 toggle
- **PRF-22** **Change email** asks for the current password and the new address (AUTH-1),
  checks the password with Firebase, then sends a link to the new address; the email changes
  only when the link is opened, and until then the app shows the current one.
  - **PRF-22.1** WHEN the user enters the correct password and a valid new address THEN the dialog closes
    and a confirmation says that a link was sent to the new address, that the email changes
    when it is opened, and that the user then signs in again with the new address
  - **PRF-22.2** GIVEN the link was sent WHEN the user looks at **Sign-in methods** THEN the current email
    is still shown
  - **PRF-22.3** WHEN the new address equals the current one, ignoring case THEN a validation message is
    shown and no request is sent
  - **PRF-22.4** WHEN the new address breaks AUTH-1 THEN a validation message is shown and no request is
    sent
- **PRF-23** An email change to an address that has another account shows the same
  confirmation as any other, and that address gets no link.
  - **PRF-23.1** GIVEN another account uses the new address WHEN the user requests the change THEN the
    PRF-22 confirmation is shown
- **PRF-24** A failed password or email change keeps the dialog open with a localized message:
  wrong current password (the PRF-7 message), weak password or password policy, invalid email,
  too many requests, requires recent login, network (AUTH-5); nothing changes.
  - **PRF-24.1** WHEN the user enters a wrong current password THEN the PRF-7 wrong password message is
    shown and nothing changes
  - **PRF-24.2** WHEN the request fails because of the network or too many requests THEN the matching
    message is shown
  - **PRF-24.3** WHEN the new password breaks the project's password policy THEN the "password does not
    meet the requirements" message is shown
- **PRF-25** After the link of an email change is opened, the session on the device ends and
  Profile shows the guest view; the user signs in with the new address.
  - **PRF-25.1** GIVEN the user opened the link WHEN the app next refreshes its session (at the latest an
    hour later) THEN Profile shows the guest view
  - **PRF-25.2** WHEN the user then signs in with the new address and the password THEN the user is signed
    in and the new address is shown
- **PRF-26** Every dialog of **Sign-in methods** opens without the message or the field errors
  of the dialog before it.
  - **PRF-26.1** GIVEN a link failed with a wrong password WHEN the user opens another dialog THEN
    it shows no failure message
  - **PRF-26.2** GIVEN a password change was refused with field errors WHEN the user opens another
    dialog THEN it shows no field error

## Scope

The starter has no backend, so deletion removes the Firebase Auth account and the local
favorites only. A real project with a backend must also delete server-side user data (a
backend endpoint or a Cloud Function on user deletion). Apple App Store and Google Play
require in-app account deletion for apps that allow sign-up.

## Screens

### SCR-7 Profile

- Route: `/profile` (second tab).
- States: unknown (PRF-1); guest (PRF-2); signed in (PRF-3, PRF-14), with the unverified
  email notice (PRF-11, PRF-12, PRF-13); sign-out confirmation dialog and failure message
  (PRF-4); delete account
  warning, password dialog or provider sign-in (PRF-5), and its failure message (PRF-7).
- Design: doc/design/screen/profile/phone/canvas/profile--unknown.dc.html, doc/design/screen/profile/phone/canvas/profile--unknown--dark.dc.html, doc/design/screen/profile/phone/canvas/profile--guest.dc.html, doc/design/screen/profile/phone/canvas/profile--guest--dark.dc.html, doc/design/screen/profile/phone/canvas/profile--unverified.dc.html, doc/design/screen/profile/phone/canvas/profile--unverified--dark.dc.html, doc/design/screen/profile/phone/canvas/profile--verified.dc.html, doc/design/screen/profile/phone/canvas/profile--verified--dark.dc.html, doc/design/screen/profile/phone/canvas/profile--sign-out-dialog.dc.html, doc/design/screen/profile/phone/canvas/profile--sign-out-dialog--dark.dc.html, doc/design/screen/profile/phone/canvas/profile--sign-out-failure.dc.html, doc/design/screen/profile/phone/canvas/profile--sign-out-failure--dark.dc.html, doc/design/screen/profile/phone/canvas/profile--delete-password-dialog.dc.html, doc/design/screen/profile/phone/canvas/profile--delete-password-dialog--dark.dc.html, doc/design/screen/profile/phone/canvas/profile--delete-provider-dialog.dc.html, doc/design/screen/profile/phone/canvas/profile--delete-provider-dialog--dark.dc.html, doc/design/screen/profile/phone/canvas/profile--delete-failure.dc.html, doc/design/screen/profile/phone/canvas/profile--delete-failure--dark.dc.html

### SCR-11 Sign-in methods

- Route: `/profile/sign-in-method`, pushed from `/profile`.
- States: list with the email (PRF-15, PRF-20), running (PRF-19), confirmation dialog with
  the password field or the provider sign-in (PRF-16, PRF-18), new password form (PRF-17),
  change password form (PRF-21), change email form (PRF-22), error (AUTH-5, PRF-7, PRF-24),
  cleared when the next dialog opens (PRF-26).
- Design: doc/design/screen/profile/phone/canvas/sign-in-method--list.dc.html, doc/design/screen/profile/phone/canvas/sign-in-method--list--dark.dc.html, doc/design/screen/profile/phone/canvas/sign-in-method--link-dialog.dc.html, doc/design/screen/profile/phone/canvas/sign-in-method--link-dialog--dark.dc.html, doc/design/screen/profile/phone/canvas/sign-in-method--link-progress.dc.html, doc/design/screen/profile/phone/canvas/sign-in-method--link-progress--dark.dc.html, doc/design/screen/profile/phone/canvas/sign-in-method--link-failure.dc.html, doc/design/screen/profile/phone/canvas/sign-in-method--link-failure--dark.dc.html, doc/design/screen/profile/phone/canvas/sign-in-method--unlink-dialog.dc.html, doc/design/screen/profile/phone/canvas/sign-in-method--unlink-dialog--dark.dc.html, doc/design/screen/profile/phone/canvas/sign-in-method--add-password-dialog.dc.html, doc/design/screen/profile/phone/canvas/sign-in-method--add-password-dialog--dark.dc.html, doc/design/screen/profile/phone/canvas/sign-in-method--change-password-dialog.dc.html, doc/design/screen/profile/phone/canvas/sign-in-method--change-password-dialog--dark.dc.html, doc/design/screen/profile/phone/canvas/sign-in-method--change-email-dialog.dc.html, doc/design/screen/profile/phone/canvas/sign-in-method--change-email-dialog--dark.dc.html

## Implementation notes

- PRF-5: why the checks come in this order:
  [implementation/profile.md](../implementation/profile.md), Use case:
  `domain/use_case/auth/delete_account_use_case.dart`.
- PRF-21, PRF-23, PRF-25: what Firebase does with sessions and with an address that has an
  account: [implementation/auth.md](../implementation/auth.md), Password and email change.

Manual: PRF-23, PRF-25

Retired: none
