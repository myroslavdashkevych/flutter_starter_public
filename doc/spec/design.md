# Design

**Here:** the design tool, the layout of `doc/design/`, the rules that keep the design files
and the code in step, how screen mockups are named, sized per device, ordered and stored,
and the pictures rendered for people: the sheets and the README images.

**Not here:** the design files themselves (`doc/design/`); who owns the look and the token
values, the rule that design and code change together, and what to do on a conflict
([doc/workflow.md](../workflow.md), Source of truth); the `Design:` line of a screen
([doc/workflow.md](../workflow.md), Screens); finding a widget before writing one
([architecture.md](architecture.md), Principles); how widgets read the theme
([code-style.md](code-style.md), Widgets); how the theme is set up
([guide/setup.md](../guide/setup.md), Theme); how mockups are rendered
([guide/setup.md](../guide/setup.md), Design mockups).

## Status

The design system is approved (2026-12-05): `doc/design/system/tokens.json` holds its
tokens, style "precise tech" (one grotesque and a mono, cool grays, one indigo accent,
hairline borders, flat surfaces), and the theme in code mirrors it. Every screen entry and
dialog item in `doc/spec/behavior/` has approved mockups (navigation 2026-12-05, every other
area 2026-12-06), except SCR-10 Logs, a package screen ([doc/workflow.md](../workflow.md),
Screens). The Google and Apple sign-in buttons keep the look the providers' brand rules fix
([implementation/auth.md](implementation/auth.md), Sign-in buttons).

## Tool

Claude Design in Claude (checked 2026-12-05): a Design System artifact holds the tokens and a
preview of every design element, and one Design canvas per area and device holds the
mockups of the area's screens and dialogs on that device. Artifacts are private to the
Claude account that owns them, so an artifact is only the editing workspace and the
repository is the record: the tokens and element styles of the design system and the
sources of every canvas are stored in `doc/design/` (Layout), and a design that is not
there is not approved. Every developer, and a project made from the template, works in
artifacts of their own: a Design System artifact started from `tokens.json` and
`element.css` ([guide/setup.md](../guide/setup.md), Tokens), and a canvas into which they
upload a canvas's sources, edit them and import them back
([guide/setup.md](../guide/setup.md), Design mockups).

## Layout

| Path under `doc/design/` | Holds |
|---|---|
| `system/tokens.json` | The tokens of the design system, copied from the Design System artifact: colors of the light and the dark theme, type, spacing, radii and sizes |
| `system/tokens.css` | The tokens as the CSS variables that every artboard links as `tokens.css`, written from `tokens.json` by `tool/render_design.dart --tokens` |
| `system/element.css` | The element styles of the Design System artifact (its `components/bundle.css`), which every artboard links |
| `element.md` | The element catalog: every design element and the widget, function or component theme that builds it |
| `screen/<area>/<device>/canvas/` | The canvas of the area's mockups for one device, the files that go to Claude Design and back: its `canvas.json`, its cover `Main.dc.html` and one `.dc.html` source per mockup |
| `screen/<area>/<device>/sheet.webp` | The overview sheet of the area on that device, rendered from the sources (Screens) |
| `screen/<area>/<device>/render.json` | The fingerprints of the last render of the sheet (Screens) |

`<device>` is a device that [product.md](product.md), Devices declares: `phone` or
`tablet`. `screen/` holds nothing but area folders, an area folder nothing but device
folders, and a device folder nothing but these (a single mockup renders outside it,
Screens). An area with approved mockups has a device folder for every declared device. The
README images live in `doc/image/` (README images).

## Design and code in step

What each kind of change updates on both sides:

- A new screen or dialog, or a visual change of one, changes the `.dc.html` sources of its
  area on the canvas of each declared device, imports them into
  `doc/design/screen/<area>/<device>/canvas/`, which renders that device's sheet, and
  re-renders the README images when the showcase shows a changed
  mockup, all in the same pull request; its `Design:` line names the sources. A mockup
  added or removed is added to or removed from the cover of its canvas in the same change,
  and a new area starts each canvas with a cover.
- A device added to [product.md](product.md), Devices adds its canvas, its mockups of every
  state on every `Design:` line and its sheet to every area with approved mockups; a device
  removed takes its folders and sources with it.
- A token change is made in the Design System artifact first; its `tokens.json` is copied to
  `doc/design/system/`, `tokens.css` is written from it, every sheet and the README images
  are re-rendered, and the token classes in code are updated to match.
- A change of the element styles copies the Design System artifact's `components/bundle.css`
  to `doc/design/system/element.css` and re-renders every sheet and the README images.
- A change of how `tool/render_design.dart` lays out a sheet or the showcase re-renders
  every sheet and the README images in the same pull request: `render.json` does not hold
  the tool's fingerprint.
- A new design element adds its row to `doc/design/element.md`, the record, and its preview
  to the developer's Design System artifact, which is not stored. A change that adds,
  renames, moves or removes the widget of an element, or a feature or `app` that uses it,
  updates its row.
- `Design: pending` stays on a screen entry or dialog item only until its area has approved
  mockups: the pull request that adds them replaces it on every entry of the area.

`tool/check_design.dart` checks the parts code can check: `tokens.json` and the token classes
hold the same names and values ([guide/setup.md](../guide/setup.md), Tokens); every row of
`element.md` names an existing file and what it declares or sets; every public widget under
`lib/presentation/_shared/` and every component theme of `AppTheme` has a row; the "Used by"
cell of every row but a component theme's lists the consumers whose files import the row's
file (the features after "for" are checked in review); every item on a `Design:` line is a
mockup source that exists in the canvas of a device folder, its source of the other theme
is on the same line, the line names the same states for every declared device and no
other device, and its light mockups, and its dark ones, come in the order of their
device folder's `canvas.json` (Screens; a `pending` or `package` line names none); no file of
`lib/presentation/` outside `_shared/theme/` holds a literal design value
([code-style.md](code-style.md), Widgets): a `Color` built from a number,
`Colors.<name>` other than `Colors.transparent` (it draws nothing), a number other than 0
in `EdgeInsets…`, `SizedBox…`, `BorderRadius.circular`, `BorderRadiusDirectional.circular`
or `Radius.circular`, or a literal `fontSize:` or `fontFamily:`; `tokens.css` is what
`--tokens` writes from `tokens.json`; `screen/`, every area folder and every device folder
hold only the files of Layout, a device folder only for a declared device, with mockups
only in the orientations its device has mockups for (Screens); the
`render.json` of every device folder holds the fingerprints of its `canvas.json`, every mockup
source, both stylesheets and the font files as they are, and of its sheet, so a source
changed without a re-render, or a sheet changed by hand, fails; `doc/image/render.json`
does the same for the README images (README images); every `canvas.json` is laid out by
the template (Screens); the cover of every canvas links each of its mockups and no other
artboard. Whether the code matches the sources, and literal values in other forms, are
checked in review.

## Screens

- Only approved versions are stored. A mockup is one artboard of a canvas, stored only as
  its source `doc/design/screen/<area>/<device>/canvas/<screen>--<state>.dc.html`, for
  example `doc/design/screen/favorite/phone/canvas/favorite-list--empty.dc.html`. `<area>` is the
  name of the behavior file that defines the screen entry (`SCR-n`) or the dialog item
  (`## Dialogs`). `<screen>` is the name of the screen's page file without `_page.dart`, or
  of the dialog's file without `.dart`, in kebab-case (`character_detail_page.dart` ->
  `character-detail`). A dialog, which has no States line, has one state, `default`.
- Every device that [product.md](product.md), Devices declares has a mockup of every state,
  drawn on an artboard of its size in CSS pixels: a phone 390×844, a tablet 834×1194 in
  portrait and 1194×834 in landscape (an iPhone 14 and an 11-inch iPad Pro, in points). A
  phone has portrait mockups only: in landscape it shows the portrait design, scrolled. A
  tablet has a mockup of each state for each orientation it declares; one drawn in
  landscape adds `--landscape` after the state
  (`doc/design/screen/favorite/tablet/canvas/favorite-list--empty--landscape.dc.html`).
- Every screen's states follow one template, so every area reads the same way:
  - **Base states** show what the page holds by its data and are named by it: waiting
    (`loading`, `unknown`), no content (`guest`, `empty`, `not-found`), content (`list`,
    `loaded`, `form`; a partial variant before the full one: `unverified`, `verified`), a
    failure of the whole page (`error`).
  - **States over a base state** show a dialog, a running action or its result, and are
    named by the action and their kind: `-dialog`, `-progress`, `-success` or `-failure`
    (`sign-out-dialog`, `next-page-failure`). A SnackBar or an inline message is
    `-success` or `-failure` by what it reports.
  - **Order:** the base states in the order above, then the states over them, by action,
    in the order of the action (`-dialog`, `-progress`, `-success`, `-failure`). The
    `Design:` line and the canvas follow it.
  - **Names** are kebab-case and as short as the template allows
    (`doc/design/screen/profile/phone/canvas/profile--sign-out-dialog.dc.html`); a state
    is never named `landscape` or `dark`, which are modifiers.
- A page whose content is taller than the device is drawn as one artboard as tall as its
  content, so its whole layout is in one file; when it shows several states of the States
  line at once (the sections of a long page), `<state>` names what they are
  (`doc/design/screen/settings/phone/canvas/settings--sections.dc.html`). A state that
  shows the page at one scroll position, such as a SnackBar, keeps the device's size.
- Every mockup has a light and a dark source: the dark one adds `--dark` to the name, last
  (`doc/design/screen/favorite/phone/canvas/favorite-list--empty--dark.dc.html`). Both are
  on the `Design:` line, light before dark. The line lists the sources of each declared
  device together, phone before tablet.
- Every canvas is laid out like its sheet: the cover, then one row per screen with its
  light mockups in the template's order, then the same rows with the dark mockups, each
  under its light pair; a note 300 px tall above each row names it (`<screen> · light`),
  80 px lie between artboards and rows, and the cover lies left of the first row. `render_design --canvas`
  lays the canvas out on import, so only the order of the light states is the designer's;
  the row notes replace any other note of the canvas, so a remark that should last goes to
  the cover.
- Every canvas opens on its cover, `doc/design/screen/<area>/<device>/canvas/Main.dc.html`,
  first in the `order` of its `canvas.json` (`render_design` refuses a canvas without it):
  the area's name, one line on what it holds and the states of each of its screens and
  dialogs, each linked to its light and dark artboard (`<a href="<screen>--<state>.dc.html">`). It is
  built from the tokens and element styles like the mockups, is not a mockup and is never
  rendered, so no mockup hides behind the name `Main.dc.html`.
- The sheet `doc/design/screen/<area>/<device>/sheet.webp` is the one picture of an area on
  a device, for people: at 1x, a "Light" block with one row per screen in canvas order and
  a "Dark" block below it with each dark mockup under its light pair, every mockup with its
  state name. What agents read: [doc/agent-reading.md](../agent-reading.md).
- A single mockup is rendered only on request, to show it in chat or compare it with a
  device: to `build/design/<area>/<device>/<name>.png` at 2x, which git ignores
  ([guide/setup.md](../guide/setup.md), Design mockups). It is never committed.
- The sheets, the README images and their `render.json` files are written only by
  `tool/render_design.dart`, from their sources, never by hand. The Material Icons font
  comes from the Flutter SDK and the icon code points from `material_ui`, both outside
  `render.json`: a Flutter or `material_ui` update re-renders every sheet and the README
  images, and an image that changes goes to review like any mockup change.
  `render.json` holds the font files the last render read from `pubspec.yaml`, so a font
  added to `fonts:` also re-renders them.

## README images

The images of the root `README.md` are rendered, never drawn, so they keep the design's
look. `doc/image/` holds each source next to its image and one record of them all,
`doc/image/render.json`, which `check_design` compares like a device folder's record:

- **Showcase** `screen.webp`: rendered from the phone mockups that `showcase.json` names.
  The file holds the title, the subtitle, the tags and the tiles: each a mockup of
  `screen/<area>/phone/` as `<area>/<name>`, a title and a caption. The render places the
  tiles at 1x on the dark theme, each cut to the phone's height.
- **Pages** `<name>.webp`: rendered from a static page `<name>.html` (the project structure,
  `structure.html`; the change workflow, `workflow.html`) that takes its colors and fonts
  from the tokens. Its `<html>` carries `data-width` and `data-height`, its size at 1x; it
  holds no script, link or file it would load. `structure.html` follows
  [architecture.md](architecture.md), Folder structure. `workflow.html` follows
  [doc/workflow.md](../workflow.md), Source of truth, Changes, Verification and Scale by
  risk; [the change plan template](../change/_template/change-plan.md);
  [CLAUDE.md](../../CLAUDE.md), Change workflow; the agents of `.claude/agents/`; and the
  checks and triggers of `.github/workflows/ci.yml` ([guide/ci.md](../guide/ci.md),
  Workflow). Each page changes with what it follows.

A change of a source updates the image's alt text in `README.md` when what it shows
changes.

## Repository size

Git LFS is not set up. A re-render adds the whole sheet of a device folder to git history
(about 30-240 KB), not only the changed mockup. When the repository passes roughly 150 MB, move
`doc/design/screen/**/sheet.webp` and the images of `doc/image/` to Git LFS.
