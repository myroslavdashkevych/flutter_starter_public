# Auth

Email and password, Google and Apple authentication with Firebase Auth. Optional: see NAV-4.
Implementation: [implementation/auth.md](../implementation/auth.md).

## Requirements

- **AUTH-1** The email field accepts a non-empty value of at most 254 characters in a basic
  email format; spaces at its start and end are removed before the check and the request.
  - **AUTH-1.1** WHEN the user submits an empty email or one without a basic email format THEN a validation
    message is shown and no request is sent
  - **AUTH-1.2** WHEN the user submits an email longer than 254 characters THEN a validation message is
    shown and no request is sent
  - **AUTH-1.3** WHEN the user submits ` user@example.com ` THEN the request is sent with
    `user@example.com`
- **AUTH-2** On sign-up the password must have 6 to 128 characters, where 6 is the minimum of
  the Firebase password policy ([guide/setup.md](../../guide/setup.md), Password policy); on
  sign-in it must only not be empty.
  - **AUTH-2.1** WHEN the user signs up with a password shorter than 6 characters THEN a validation
    message is shown and no request is sent
  - **AUTH-2.2** WHEN the user signs up with a password longer than 128 characters THEN a validation
    message is shown and no request is sent
  - **AUTH-2.3** WHEN the user signs in with an empty password THEN a validation message is shown and no
    request is sent
  - **AUTH-2.4** WHEN the user signs in with a non-empty password shorter than 6 characters THEN the
    request is sent
- **AUTH-3** On sign-up, the password confirmation must match the password.
  - **AUTH-3.1** WHEN the confirmation differs from the password THEN a validation message is shown and no
    request is sent
- **AUTH-4** A form is submitted by its submit button or by the keyboard action of its last
  field, and while a request runs, the page shows a loading state, every field and button of
  the form, including **Continue with Google** and **Continue with Apple**, is disabled, and a
  repeated submit or tap starts no second request.
  - **AUTH-4.1** WHEN the user presses the keyboard action in a field that is not the last of its form
    THEN the next field gets the focus
  - **AUTH-4.2** WHEN the user presses the keyboard action in the last field of a form THEN the form is
    submitted as by its submit button
  - **AUTH-4.3** WHEN the user submits a valid form THEN a loading state is shown and every field and
    button of the form is disabled until the request ends
  - **AUTH-4.4** WHEN the user taps **Continue with Google** or **Continue with Apple** THEN a loading state
    is shown and every field and button of the form is disabled until the request ends
  - **AUTH-4.5** GIVEN a request runs WHEN the form is submitted again or a provider button is tapped THEN
    no second request starts
- **AUTH-5** Each failure reason is shown as its own localized message: invalid credentials,
  email already in use, weak password, password does not meet the requirements, invalid
  email, user disabled, too many requests, requires recent login, account exists with
  another sign-in method, the Google or Apple account is already linked to another account,
  network, unknown.
  - **AUTH-5.1** WHEN a request fails THEN the page shows the localized message for that reason
  - **AUTH-5.2** GIVEN an account with the same email signed up with another method WHEN the user signs in
    with Apple THEN the "account exists with another sign-in method" explanation of AUTH-17 is
    shown
  - **AUTH-5.3** GIVEN the Firebase project has a password policy WHEN a sign-up or sign-in fails because
    the password does not meet it THEN the "password does not meet the requirements" message
    is shown
  - **AUTH-5.4** WHEN the user links a Google or Apple account that another account signs in with THEN the
    "already linked to another account" message is shown
- **AUTH-6** On sign-in, a wrong email and a wrong password give the same message (invalid
  credentials), because email enumeration protection is on
  ([implementation/auth.md](../implementation/auth.md), Data); sign-up is not protected and
  shows "email already in use" for an address that has an account.
  - **AUTH-6.1** WHEN the user signs in with an unknown email THEN the invalid credentials message is shown
  - **AUTH-6.2** WHEN the user signs in with a known email and a wrong password THEN the same message is shown
  - **AUTH-6.3** WHEN the user signs up with an email that has an account THEN the "email already in use"
    message is shown
- **AUTH-7** Password reset reports success whether or not the address has an account.
  - **AUTH-7.1** WHEN the user requests a reset for an address without an account THEN "check your email"
    is shown, as for an existing account
- **AUTH-8** Analytics events: `login` after a successful sign-in, `sign_up` after a successful
  sign-up (standard Firebase event names), both with the `method` parameter (`password`,
  `google` or `apple`), and `password_reset_requested` after a successful reset request. A
  Google or Apple sign-in that creates the account sends `sign_up`, otherwise `login`.
  - **AUTH-8.1** WHEN sign-in with email and password succeeds THEN `login` is sent with `method` `password`
  - **AUTH-8.2** WHEN sign-up succeeds THEN `sign_up` is sent with `method` `password`
  - **AUTH-8.3** WHEN a Google or Apple sign-in succeeds for an existing account THEN `login` is sent with
    `method` `google` or `apple`
  - **AUTH-8.4** WHEN a Google or Apple sign-in creates the account THEN `sign_up` is sent with `method`
    `google` or `apple`
  - **AUTH-8.5** WHEN a password reset request succeeds THEN `password_reset_requested` is sent
  - **AUTH-8.6** WHEN any of these requests fails or is cancelled THEN no event is sent
- **AUTH-9** The sign-in page shows **Continue with Google** when Google sign-in is enabled for
  the flavor, and **Continue with Apple** when Apple sign-in is enabled for the flavor and the
  device runs iOS.
  - **AUTH-9.1** GIVEN Google sign-in is enabled WHEN the sign-in page opens THEN **Continue with Google** is
    shown
  - **AUTH-9.2** GIVEN Google sign-in is disabled WHEN the sign-in page opens THEN **Continue with Google**
    is not shown
  - **AUTH-9.3** GIVEN Apple sign-in is enabled and the device runs iOS WHEN the sign-in page opens THEN
    **Continue with Apple** is shown
  - **AUTH-9.4** GIVEN Apple sign-in is disabled, or the device runs Android, WHEN the sign-in page opens
    THEN **Continue with Apple** is not shown
- **AUTH-10** Signing in with Google or Apple signs the user in, and creates the account on the
  first sign-in.
  - **AUTH-10.1** WHEN the user completes Google sign-in THEN the user is signed in and lands on `/profile`
    (NAV-6)
  - **AUTH-10.2** WHEN the user completes Apple sign-in THEN the user is signed in and lands on `/profile`
  - **AUTH-10.3** GIVEN no account exists for that Google or Apple identity WHEN sign-in completes THEN an
    account is created
- **AUTH-11** Cancelling Google or Apple sign-in shows no message and leaves the page as it
  was.
  - **AUTH-11.1** WHEN the user closes the Google or Apple dialog without signing in THEN no message is shown
    and the user stays on the sign-in page as a guest
- **AUTH-12** Signing out also makes the app forget the Google account it used, so the next
  Google sign-in asks the user to choose or confirm an account; the user stays signed in to
  Google on the device.
  - **AUTH-12.1** GIVEN a user signed in with Google WHEN the user signs out and taps **Continue with
    Google** THEN the user chooses or confirms an account instead of being signed in to the
    previous one automatically
- **AUTH-13** After a successful sign-up, the app sends a verification email to the new
  address; a failure to send it does not fail the sign-up.
  - **AUTH-13.1** WHEN sign-up succeeds THEN a verification email is sent to the address
  - **AUTH-13.2** WHEN sending the verification email fails THEN the user is still signed up and lands on
    `/profile` (NAV-6)
- **AUTH-14** Password reset, verification and email change emails are sent in the app's
  current language.
  - **AUTH-14.1** GIVEN the app language is Ukrainian WHEN the user requests a password reset THEN the email
    is sent in Ukrainian
  - **AUTH-14.2** GIVEN the app language is English WHEN a verification email is sent THEN it is in English
  - **AUTH-14.3** GIVEN the app language is Ukrainian WHEN the user requests an email change THEN the link is
    sent in Ukrainian
  - **AUTH-14.4** GIVEN the app language is Ukrainian WHEN the user signs up THEN the verification
    email is sent in Ukrainian
- **AUTH-15** The auth forms mark their fields for password managers, and a successful email
  sign-in or sign-up asks the platform to save the entered email and password.
  - **AUTH-15.1** WHEN the sign-in page opens THEN the email field is marked as an email and the password
    field as the current password, both in one autofill group
  - **AUTH-15.2** WHEN the sign-up page opens THEN the email field is marked as an email and the password
    and confirmation fields as a new password, all in one autofill group
  - **AUTH-15.3** WHEN the reset password page opens THEN the email field is marked as an email
  - **AUTH-15.4** WHEN an email sign-in or a sign-up succeeds THEN the app asks the platform to save the
    entered credentials
  - **AUTH-15.5** WHEN a request fails, a Google or Apple sign-in ends, or the user leaves the page without
    signing in THEN the app does not ask the platform to save the credentials
- **AUTH-16** Every password field has a button that shows or hides the password; its screen
  reader label says what a tap does. Shown or hidden, the field asks the keyboard to keep
  quotes and dashes as typed and to keep the password out of its typing history; on iOS it
  also asks for the keyboard of a visible password, which has only Latin letters and no
  emoji key.
  - **AUTH-16.1** WHEN a page with a password field opens THEN the password is hidden and the button is
    labeled "Show password"
  - **AUTH-16.2** WHEN the user taps the button THEN the password is shown and the button is labeled "Hide
    password"; a second tap hides it again
  - **AUTH-16.3** GIVEN the sign-up page WHEN the user shows the password THEN the confirmation stays hidden
  - **AUTH-16.4** GIVEN the password is shown WHEN the user types it THEN the field asks the keyboard to
    replace no quotes or dashes and to keep no typing history
  - **AUTH-16.5** GIVEN iOS WHEN a password field opens or the user shows or hides the password THEN the
    field asks for the keyboard of a visible password
- **AUTH-17** When a Google or Apple sign-in fails because the email has an account with
  another sign-in method, the sign-in page asks the user to sign in with that account's method
  and keeps the Google or Apple sign-in pending; the next successful sign-in on the page links
  it to the account and confirms that it was linked.
  - **AUTH-17.1** WHEN a Google or Apple sign-in fails with "account exists with another sign-in method" THEN
    the page explains that the email has an account and asks the user to sign in with its method
  - **AUTH-17.2** GIVEN a pending Google sign-in WHEN the user signs in with the password of that account
    THEN Google is linked to the account, a confirmation is shown and the user lands on
    `/profile` (NAV-6)
  - **AUTH-17.3** GIVEN a pending sign-in WHEN the user signs in with the same provider again THEN the sign-in
    fails again with the same explanation
- **AUTH-18** A pending sign-in (AUTH-17) is dropped when the sign-in page closes, is linked
  only to an account with the same email, and a failed link does not fail the sign-in.
  - **AUTH-18.1** GIVEN a pending sign-in WHEN the user leaves the sign-in page without signing in THEN
    nothing is linked on a later sign-in
  - **AUTH-18.2** GIVEN a pending sign-in for one email WHEN the user signs in to an account with another
    email THEN nothing is linked and the user sees that the method was not linked
  - **AUTH-18.3** GIVEN a pending sign-in WHEN the user signs in and the link fails THEN the user is signed
    in, lands on `/profile` and sees that the method was not linked and can be linked in
    **Sign-in methods** (PRF-14)
- **AUTH-19** Analytics events: `account_linked` after a sign-in method is linked and
  `account_unlinked` after one is unlinked, both with the `method` parameter (`password`,
  `google` or `apple`).
  - **AUTH-19.1** WHEN a link succeeds on the sign-in page or in **Sign-in methods** THEN `account_linked` is
    sent with the linked method
  - **AUTH-19.2** WHEN an unlink succeeds THEN `account_unlinked` is sent with the removed method
  - **AUTH-19.3** WHEN a link or unlink fails or is cancelled THEN no event is sent
- **AUTH-20** Analytics events: `password_changed` after a password change and
  `email_change_requested` after the link of an email change is sent; neither has parameters.
  - **AUTH-20.1** WHEN a password change succeeds THEN `password_changed` is sent
  - **AUTH-20.2** WHEN the link of an email change is sent THEN `email_change_requested` is sent
  - **AUTH-20.3** WHEN either fails THEN no event is sent
- **AUTH-21** On iOS, while the current session was started with Apple, the app asks Apple
  for the state of that Apple credential at launch, on every return to the foreground and when
  iOS reports a revoked Apple credential.
  - **AUTH-21.1** GIVEN a session started with Apple WHEN the app launches THEN the Apple credential state
    is checked
  - **AUTH-21.2** GIVEN a session started with Apple WHEN the app returns to the foreground THEN the state
    is checked
  - **AUTH-21.3** GIVEN a session started with Apple WHEN iOS reports a revoked Apple credential THEN the
    state is checked
  - **AUTH-21.4** GIVEN a guest, or a session started with a password or Google, WHEN the app launches or
    returns to the foreground THEN no state is checked
  - **AUTH-21.5** GIVEN Apple sign-in is not offered on the device (AUTH-9) WHEN the app launches THEN no
    state is checked
- **AUTH-22** When Apple reports the credential as revoked or not found, the app signs the
  user out and says why.
  - **AUTH-22.1** WHEN the state is revoked THEN the user is signed out, Profile shows the guest view and a
    message says that the session ended because Sign in with Apple is no longer used for the
    app
  - **AUTH-22.2** WHEN the state is not found THEN the user is signed out with the same message
- **AUTH-23** An authorized or transferred credential, or a failed check, changes nothing.
  - **AUTH-23.1** WHEN the state is authorized THEN the user stays signed in and no message is shown
  - **AUTH-23.2** WHEN the state is transferred THEN the user stays signed in and the state is logged
  - **AUTH-23.3** WHEN the check fails THEN the user stays signed in and no message is shown

Where the user lands after a successful sign-in or sign-up: NAV-6.

## Screens

### SCR-1 Sign in

- Route: `/sign-in`, pushed over the shell from the Profile tab (also from the favorites page, FAV-6).
- States: form (AUTH-1, AUTH-2, AUTH-15, AUTH-16), provider buttons (AUTH-9), loading
  (AUTH-4), error (AUTH-5, AUTH-6), pending link (AUTH-17, AUTH-18). Links to sign-up and
  password reset.
- Design: doc/design/screen/auth/phone/canvas/sign-in--form.dc.html, doc/design/screen/auth/phone/canvas/sign-in--form--dark.dc.html, doc/design/screen/auth/phone/canvas/sign-in--provider.dc.html, doc/design/screen/auth/phone/canvas/sign-in--provider--dark.dc.html, doc/design/screen/auth/phone/canvas/sign-in--pending-link.dc.html, doc/design/screen/auth/phone/canvas/sign-in--pending-link--dark.dc.html, doc/design/screen/auth/phone/canvas/sign-in--sign-in-progress.dc.html, doc/design/screen/auth/phone/canvas/sign-in--sign-in-progress--dark.dc.html, doc/design/screen/auth/phone/canvas/sign-in--sign-in-failure.dc.html, doc/design/screen/auth/phone/canvas/sign-in--sign-in-failure--dark.dc.html

### SCR-2 Sign up

- Route: `/sign-up`, pushed from `/sign-in`.
- States: form (AUTH-1, AUTH-2, AUTH-3, AUTH-15, AUTH-16), loading (AUTH-4), error (AUTH-5).
- Design: doc/design/screen/auth/phone/canvas/sign-up--form.dc.html, doc/design/screen/auth/phone/canvas/sign-up--form--dark.dc.html, doc/design/screen/auth/phone/canvas/sign-up--sign-up-progress.dc.html, doc/design/screen/auth/phone/canvas/sign-up--sign-up-progress--dark.dc.html, doc/design/screen/auth/phone/canvas/sign-up--sign-up-failure.dc.html, doc/design/screen/auth/phone/canvas/sign-up--sign-up-failure--dark.dc.html

### SCR-3 Reset password

- Route: `/reset-password`, pushed from `/sign-in`.
- States: form (AUTH-1, AUTH-15), loading (AUTH-4), success "check your email" (AUTH-7), error (AUTH-5).
- Design: doc/design/screen/auth/phone/canvas/reset-password--form.dc.html, doc/design/screen/auth/phone/canvas/reset-password--form--dark.dc.html, doc/design/screen/auth/phone/canvas/reset-password--reset-progress.dc.html, doc/design/screen/auth/phone/canvas/reset-password--reset-progress--dark.dc.html, doc/design/screen/auth/phone/canvas/reset-password--reset-success.dc.html, doc/design/screen/auth/phone/canvas/reset-password--reset-success--dark.dc.html, doc/design/screen/auth/phone/canvas/reset-password--reset-failure.dc.html, doc/design/screen/auth/phone/canvas/reset-password--reset-failure--dark.dc.html

## Implementation notes

- AUTH-7: how the Firebase errors are handled: [implementation/auth.md](../implementation/auth.md), Data.
- AUTH-15: what iOS does with the save request without associated domains:
  [implementation/auth.md](../implementation/auth.md), Presentation.
- AUTH-17: when Firebase reports an email with another method, and when it replaces a method
  instead: [implementation/auth.md](../implementation/auth.md), Account linking.
- AUTH-21 to AUTH-23: which session counts as started with Apple, and why only that one:
  [implementation/auth.md](../implementation/auth.md), Apple credential state.

Retired: none
