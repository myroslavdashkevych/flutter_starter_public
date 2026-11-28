# Accessibility

Screen reader labels, tap target sizes, text contrast, large text and the keyboard on every
screen. Applies to SCR-1 to SCR-9 and SCR-11; SCR-10 (Logs) is a package screen and is not
covered, except ACC-5, which applies to every text field of the app.

## Requirements

- **ACC-1** Every interactive element on a screen has a label that a screen reader announces.
  - **ACC-1.1** WHEN a screen opens THEN every tappable element has a semantic label
  - **ACC-1.2** WHEN a screen reader focuses the favorite toggle THEN it announces "Add to favorites"
- **ACC-2** Every tap target meets the Android minimum of 48×48 dp and the iOS minimum of
  44×44 pt.
  - **ACC-2.1** WHEN a screen opens THEN every tappable element meets the Android (48×48) and iOS (44×44)
    minimum sizes
- **ACC-3** Text contrast meets WCAG AA in the light and the dark theme.
  - **ACC-3.1** WHEN a screen opens in the light or the dark theme THEN its text meets the minimum
    contrast
- **ACC-4** At a text scale of 200% no screen overflows, in every supported language.
  - **ACC-4.1** GIVEN a text scale of 200% and any supported language WHEN a screen opens THEN no layout
    overflow is reported
- **ACC-5** On Android and iOS, a tap outside a focused text field hides the keyboard; a touch
  that moves, such as a scroll or a drag, is not a tap.
  - **ACC-5.1** GIVEN a text field has focus WHEN the user taps outside it THEN the field loses focus and
    the keyboard hides
  - **ACC-5.2** GIVEN a text field has focus WHEN the user taps a button outside it THEN the button's
    action runs and the keyboard hides
  - **ACC-5.3** GIVEN a text field has focus WHEN the user drags on the app bar THEN the field keeps focus
    and the keyboard stays open

## Implementation notes

- An icon-only button gets a `tooltip`, which is also its screen reader label (ACC-1).
- An image that repeats text shown next to it gets no label: the character image always sits
  next to the character's name (ACC-1).
- Colors come only from the theme: its `colorScheme` and its extra color roles (ACC-3). The
  on-colors of the extra roles keep a contrast of at least 4.5:1 in both themes, checked by
  `app_color_extension_test.dart`.
- A row that holds text uses `Flexible` or `Expanded` and lets the text wrap; nothing that
  holds text has a fixed height (ACC-4).
- A screen body and a dialog scroll when their text is taller than the space left, as on a
  phone in landscape: `MessageView` scrolls inside its bounds and `AlertDialog` sets
  `scrollable: true` (ACC-4).
- The tap-outside behavior is set once for the whole app in `app/app.dart`, dialogs included,
  so a new field needs no code for it. A touch counts as a tap when the same finger lifts
  outside the field within the device's touch slop of where it went down, the distance after
  which scrolling starts (ACC-5).
- The character list hides the keyboard when it scrolls (`keyboardDismissBehavior: onDrag`); a
  scroll on other screens keeps it (ACC-5).

Retired: none
