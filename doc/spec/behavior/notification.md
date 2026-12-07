# Notifications

Push notifications through Firebase Cloud Messaging. Not tied to an account.
Implementation: [implementation/notification.md](../implementation/notification.md).

## Requirements

### Permission

- **NTF-1** The app asks for notification permission after the first opened character loads, for
  guests and signed-in users alike. A failed load and a retry do not trigger it.
  - **NTF-1.1** GIVEN permission was never asked WHEN character details load for the first time THEN the
    permission dialog is shown
  - **NTF-1.2** WHEN character details fail to load, or the user taps retry THEN the dialog is not shown
- **NTF-2** Permission is asked once per install: first an own dialog with **Allow** and
  **Not now**, and the system request only after **Allow**. Dismissing the dialog counts as
  **Not now**.
  - **NTF-2.1** WHEN the user taps **Allow** THEN the system permission request is shown
  - **NTF-2.2** WHEN the user taps **Not now** or dismisses the dialog THEN no system request is shown
  - **NTF-2.3** GIVEN the dialog was answered once WHEN another character loads THEN the dialog is not shown
    again
- **NTF-3** **Not now** must not use up the system request: iOS shows it a single time.
  - **NTF-3.1** WHEN the user taps **Not now** THEN the system request has not been shown and stays unused

### Delivery

- **NTF-4** On Android, a message received while the app is in the foreground is shown as a
  notification on the `general` channel, unless it has neither a title nor a body. The channel
  name is localized by the device language, as the system settings show it.
  - **NTF-4.1** GIVEN the app is in the foreground on Android WHEN a message with a title or a body
    arrives THEN a notification is shown on the `general` channel
  - **NTF-4.2** GIVEN the app is in the foreground on Android WHEN a message without a title and a
    body arrives THEN no notification is shown
- **NTF-5** On iOS the code is present, but delivery needs an APNs key, which is not
  configured. Until then registration fails on every launch; this is logged as a warning and
  not sent to Crashlytics.
  - **NTF-5.1** GIVEN iOS without an APNs key WHEN the app launches THEN registration fails, a warning is
    logged and no crash report is sent

### Taps

- **NTF-6** Tapping a notification with `data.route` (for example `/character-list/1`) navigates
  there. This includes the message that launched the app.
  - **NTF-6.1** WHEN the user taps a notification with `route: /character-list/1` THEN character 1 opens
  - **NTF-6.2** GIVEN the app is not running WHEN a tap on such a notification launches it THEN the app
    starts on `/character-list` and then navigates to the route
- **NTF-7** A route that is not an existing in-app location, or has an `id` that is not a
  number, is logged and ignored. A `route` that is not a string is ignored.
  - **NTF-7.1** WHEN a notification carries `route: /unknown` THEN nothing happens apart from a log entry
  - **NTF-7.2** WHEN it carries `route: /character-list/abc` THEN nothing happens apart from a log entry
  - **NTF-7.3** WHEN a notification carries a `route` that is not a string THEN a tap on it
    navigates nowhere
- **NTF-8** On Android, a launch from a notification may show only the splash background,
  without the logo. This is system behavior; a launch from the home screen shows the logo.
  - **NTF-8.1** WHEN a notification launches the app on Android THEN the splash may show without the logo

The "Share usage data" switch and notifications: SET-8.

## Dialogs

- **Notification permission dialog** (`presentation/_shared/widget/dialog`): **Allow** and
  **Not now** (NTF-2). Design: doc/design/screen/notification/phone/canvas/notification-permission-dialog--default.dc.html, doc/design/screen/notification/phone/canvas/notification-permission-dialog--default--dark.dc.html

## Implementation notes

- NTF-1: where the permission flow runs: [implementation/notification.md](../implementation/notification.md),
  Domain.
- NTF-6: why a launch from a notification starts on `/character-list`:
  [implementation/notification.md](../implementation/notification.md), App wiring.

Manual: NTF-8

Retired: none
