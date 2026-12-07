# Proposal: <title>

Size: M | L (see "Scale by risk" in [doc/workflow.md](../../workflow.md)).
Folder: `doc/change/<yyyy-mm-dd>-<slug>/`. May be written outside Claude Code. Its content
goes into the PR description, and the last PR of the change deletes the folder.

## Why

The problem or need, and who has it.

## Spec delta

Grouped by target spec file. A new requirement or screen takes the next free number of its
prefix, and a new scenario the next free number of its requirement; the number is reserved
here. IDs are never reused.

### `doc/spec/behavior/<area>.md`

#### ADDED

- **<PREFIX>-n** <one sentence of observable behavior, present tense>
  - **<PREFIX>-n.1** WHEN … THEN …

#### MODIFIED

Full new text of the requirement with all its scenarios, not a diff. A scenario keeps its ID
when its text changes.

- **<PREFIX>-n** <new text>
  - **<PREFIX>-n.1** WHEN … THEN …

#### REMOVED

- **<PREFIX>-n** or **<PREFIX>-n.m**: <reason>. The ID is added to the file's `Retired` line.

### `doc/spec/implementation/<area>.md`, `doc/spec/architecture.md`, `doc/spec/tech-stack.md`

What changes in the implementation details, structure or dependencies. "None" if nothing.

## Design delta

What changes in `doc/design/` ([doc/spec/design.md](../../spec/design.md)). "None" if
the change has no visual part.

- Mockups to add or replace: their sources
  `doc/design/screen/<area>/<device>/canvas/<screen>--<state>.dc.html` and their `--dark`
  files, for every declared device, named and ordered by the template of
  [doc/spec/design.md](../../spec/design.md), Screens; the device folder's sheet and, when
  the showcase shows one of them, the README images are re-rendered.
- Tokens to add or change in `doc/design/system/tokens.json`.
- Design elements to add or change in `doc/design/element.md`.

## Acceptance criteria

- [ ] <checkable statement, referring to requirement IDs>

## Out of scope

- <what this change does not do>

## Open questions

- <question, and who answers it>
