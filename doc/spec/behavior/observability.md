# Observability

Crash reporting, analytics and logs. Implementation:
[implementation/observability.md](../implementation/observability.md).

## Requirements

- **OBS-1** Crashlytics and Analytics run in both flavors; collection follows the rule in SET-7.
  - **OBS-1.1** GIVEN collection is allowed WHEN a Dart error is reported THEN it reaches Crashlytics in
    either flavor
- **OBS-2** Crash reports carry the Firebase UID after sign-in; it is cleared on sign-out.
  - **OBS-2.1** WHEN a user signs in THEN later crash reports carry their UID
  - **OBS-2.2** WHEN the user signs out THEN later crash reports carry no UID
- **OBS-3** `screen_view` is sent with the route name on a push, a replace, a return to a
  screen, and a tab selection. Tapping the active tab on its root sends nothing.
  - **OBS-3.1** WHEN the user opens character details THEN `screen_view` is sent with the details route name
  - **OBS-3.2** WHEN the user goes back to the list THEN `screen_view` is sent for the list
  - **OBS-3.3** WHEN the user selects another tab THEN `screen_view` is sent for that tab's top route
  - **OBS-3.4** WHEN the user taps the active tab on its root THEN nothing is sent
- **OBS-4** Dialogs, bottom sheets and popups are not screens and send no `screen_view`.
  - **OBS-4.1** WHEN a dialog opens THEN no `screen_view` is sent
- **OBS-5** Feature events are listed in each behavior file (AUTH-8, AUTH-19, AUTH-20, CHR-17,
  CHR-18, PRF-8, FAV-11) and are sent through `AnalyticsRepository`.
  - **OBS-5.1** WHEN a feature event fires THEN it goes through `AnalyticsRepository`
- **OBS-6** Talker logs HTTP traffic in every flavor, with bodies only outside `prod`, and Bloc
  transitions only outside `prod` (errors only in `prod`). The log screen is in `dev` only
  (NAV-7, SET-11).
  - **OBS-6.1** GIVEN the `dev` flavor WHEN an HTTP request runs THEN it appears in the log screen
  - **OBS-6.2** GIVEN the `prod` flavor THEN Bloc transitions are not logged (errors only)
  - **OBS-6.3** GIVEN the `prod` flavor WHEN an HTTP request runs THEN it is logged without its bodies
  - **OBS-6.4** GIVEN the `dev` flavor THEN Bloc events, transitions and errors are logged
- **OBS-7** Logs never contain a password.
  - **OBS-7.1** GIVEN the `dev` flavor WHEN the user submits the sign-in, sign-up or delete-account form
    THEN no log entry contains the password

Retired: none
