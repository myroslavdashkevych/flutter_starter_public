# Navigation

Routing rules for code: [architecture.md](../architecture.md), Routing.

## Route map

```
/sign-in                     # pushed over the shell from the Profile tab
/sign-up                     # pushed from /sign-in
/reset-password              # pushed from /sign-in
StatefulShellRoute (bottom navigation, presentation/home_shell)
  ├─ /character-list              # character_list, the initial location
  │    └─ /character-list/:id     # character_detail
  ├─ /profile                # profile: guest or account view
  │    ├─ /profile/favorite-list       # favorite_list
  │    │    └─ /profile/favorite-list/:id  # character_detail, the same page as /character-list/:id
  │    └─ /profile/sign-in-method      # sign_in_method
  └─ /settings               # settings
         └─ /settings/logs   # TalkerScreen, dev flavor only
```

## Requirements

- **NAV-1** The app starts on `/character-list`.
  - **NAV-1.1** WHEN the app is launched THEN the Characters tab is shown at `/character-list`
- **NAV-2** Bottom navigation shows three tabs in this order: **Characters**, **Profile**,
  **Settings**. Tapping a tab shows it, and the current tab is marked as selected.
  - **NAV-2.1** WHEN the home shell is shown THEN the tabs read Characters, Profile, Settings from left to
    right
  - **NAV-2.2** WHEN the user taps **Profile**, **Settings** or **Characters** THEN `/profile`,
    `/settings` or `/character-list` is shown
  - **NAV-2.3** WHEN a tab is shown THEN its destination is marked as selected
- **NAV-3** Each tab keeps its own navigation stack.
  - **NAV-3.1** GIVEN character details are open in the Characters tab WHEN the user switches to Settings
    and back THEN character details are still shown
- **NAV-4** Authentication is optional: characters, character details and settings work without
  signing in, and no route requires a signed-in user.
  - **NAV-4.1** WHEN a guest opens `/character-list`, `/character-list/:id` or `/settings` THEN the page is
    shown without a sign-in step
  - **NAV-4.2** WHEN a guest reaches `/profile/favorite-list` THEN that page shows a sign-in prompt (FAV-6)
- **NAV-5** A signed-in user who navigates to an auth route is redirected to `/profile`. No
  other redirect depends on the auth state.
  - **NAV-5.1** GIVEN the user is signed in WHEN they navigate to `/sign-in`, `/sign-up` or
    `/reset-password` THEN `/profile` is shown
- **NAV-6** After a successful sign-in or sign-up the user lands on `/profile`; the whole auth
  stack is removed and the other tabs keep their stacks.
  - **NAV-6.1** GIVEN the user opened `/sign-in` and then `/sign-up` WHEN sign-up succeeds THEN `/profile`
    is shown and back does not return to an auth page
- **NAV-7** `/settings/logs` exists only in the `dev` flavor.
  - **NAV-7.1** GIVEN the `prod` flavor WHEN `/settings/logs` is opened THEN `/settings` is shown
- **NAV-8** Native deep links (Android intent filters, iOS URL schemes) are not configured; the
  one iOS URL scheme is the Google Sign-In redirect (the reversed client ID, AUTH-10), which the
  Google Sign-In SDK handles. In-app routes from notifications are covered by NTF-6.
  - **NAV-8.1** WHEN the app is opened through an intent filter THEN nothing is routed, because none is
    registered
  - **NAV-8.2** GIVEN iOS WHEN the registered URL schemes are read THEN the only one is the Google Sign-In
    redirect
- **NAV-9** Back from character details returns to the list, by the app bar button and by the
  system back button.
  - **NAV-9.1** GIVEN character details opened from the list WHEN the user taps the app bar back
    button THEN `/character-list` is shown with the opened character's tile
  - **NAV-9.2** GIVEN character details opened from the list WHEN the user presses the system back
    button THEN `/character-list` is shown with the opened character's tile
- **NAV-10** Tapping the active tab returns it to its top route.
  - **NAV-10.1** GIVEN character details are open in the Characters tab WHEN the user taps
    **Characters** THEN `/character-list` is shown
- **NAV-11** Changing the theme keeps the current location and the stack of every tab.
  - **NAV-11.1** GIVEN character details are open in the Characters tab and the user is on
    Settings WHEN the user selects Dark THEN `/settings` stays shown, and **Characters** then
    shows the character details

## Screens

### SCR-4 Home shell

- Route: `StatefulShellRoute` (`presentation/home_shell`), branches `/character-list`, `/profile`, `/settings`.
- States: one per selected tab (NAV-2, NAV-3).
- Design: doc/design/screen/navigation/phone/canvas/home-shell--characters.dc.html, doc/design/screen/navigation/phone/canvas/home-shell--characters--dark.dc.html, doc/design/screen/navigation/phone/canvas/home-shell--profile.dc.html, doc/design/screen/navigation/phone/canvas/home-shell--profile--dark.dc.html, doc/design/screen/navigation/phone/canvas/home-shell--settings.dc.html, doc/design/screen/navigation/phone/canvas/home-shell--settings--dark.dc.html

## Implementation notes

- NAV-6 is done by the route builder calling `ProfileRoute().go(context)`. The redirect cannot
  do this: go_router does not see a pushed route in the location it passes to a redirect.
- The redirect (`app/router/auth_redirect.dart`) and what it reads:
  [architecture.md](../architecture.md), Routing.

Retired: none
