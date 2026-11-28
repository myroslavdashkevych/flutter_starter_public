# Design

## Status

No approved designs yet. The demo app is theme-based: every screen uses theme tokens and shared
widgets only, and every screen entry in `doc/spec/behavior/` says `Design: pending`. The one
exception is the Google and Apple sign-in buttons, whose look the providers' brand rules fix
([spec/implementation/auth.md](../spec/implementation/auth.md), Sign-in buttons).

## Tool

Not chosen yet: Figma or Claude Design. Record the choice and the links to the files here
when a project starts designing.

## Source of truth

Who owns what (spec, design, theme tokens) and what to do on a conflict:
[doc/workflow.md](../workflow.md), Source of truth. For design work:

- The theme in `lib/presentation/_shared/theme` is Material 3, light and dark. How its
  colors, fonts and icons are set up: [guide/setup.md](../guide/setup.md), Theme.
- A design system's tokens are mapped into the theme, never hard-coded in widgets.

## Screens

- Only approved versions are stored, as WebP at 2x, under `screen/<area>/<screen>--<state>.webp`,
  for example `screen/favorite/favorite-list--empty.webp`. `<area>` is the name of the
  behavior file that defines the screen entry (`SCR-n`) or the dialog item (`## Dialogs`).
  `<screen>` is the name of the screen's page file without `_page.dart`, or of the dialog's
  file without `.dart`, in kebab-case (`character_detail_page.dart` -> `character-detail`).
  `<state>` names one state of the entry's States line in kebab-case, by the fewest words
  that tell it from the entry's other states: `empty` for "empty hint", `not-found` for "at
  `/profile/favorite-list/:id`, not found with Remove from favorites", the tab's name for a
  state of "one per selected tab". A dialog, which has no States line, uses `default`.
- The screen entry links the file and the Figma node or Claude Design link:
  `Design: doc/design/screen/favorite/favorite-list--empty.webp, <link>`.
- Source files (`.fig`) are not stored in the repository.
- A screen with an approved design is implemented from its files in `screen/`.
- A screen without an approved design: [doc/workflow.md](../workflow.md), Screens
  (`Design: pending`).

## Repository size

Git LFS is not set up. When the repository passes roughly 150 MB, move `doc/design/screen/**`
to Git LFS.
