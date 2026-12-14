# Change plan: <title>

<replace this line with `Approved: <yyyy-mm-dd>` when the user approves the plan; until
then the hook of `doc/guide/agent.md`, Agent sandbox, refuses edits outside `doc/change/`>

Written by Claude Code in a planning session after reading `proposal.md` and the code,
checked by `plan-reviewer`, then approved by the user. Deviations from the approved plan are
recorded at the end of this file.

## Discrepancies between the proposal and the code

- <what the proposal assumes and what the code actually does; "None" if nothing>

## Technical design (L changes only)

Approach, data model, alternatives considered. Reasoning that should outlive this change
becomes an ADR in `doc/decision/`.

## Files to touch

- `<path>`: <what changes>

## Steps

With several pull requests, start each step with the one that lands it: `(PR 1)`; each
pull request runs in a session of its own ([doc/workflow.md](../../workflow.md), Changes).
The steps of every pull request end with "Write the pull request description"; the last
pull request ends with the three steps below. A pull request with requirements in its
delta implements them in the three steps of [doc/workflow.md](../../workflow.md), Changes:
skeleton, tests, implementation.

1. <step> → verify: <check>
2. <step> → verify: <check>
3. Delete this change folder from disk, untracked files included → verify: `doc/change/`
   no longer holds it
4. Commit the deletion on its own (`docs: delete the <slug> change folder`)
5. Write the pull request description: the proposal and the steps this pull request covers

## Tests mapped to scenarios

| Scenario | Test (name starts with the ID), or `Manual` and why no test is possible |
|---|---|
| <PREFIX>-n.1 | `test/<path>_test.dart`: `'<PREFIX>-n.1: <behavior>'` |
| <PREFIX>-m.1 | `Manual`: <why an automated test is not possible> |

## Test changes

- `<test file>`: `'<test name>'` <removed, or changed after the tests commit>: <why>; "None"
  if nothing

## Not red

- `<test file>`: `'<test name>'`: <why it cannot fail before its code exists>; "None" if
  nothing

## Root causes

- `<file or test>`: <the bug, its cause by [doc/workflow.md](../../workflow.md), Changes,
  root cause loop, and the rule change>; "None" if nothing

## Before review

- [ ] Behavior changes merged into `doc/spec/behavior/`
- [ ] Implementation details updated in `doc/spec/implementation/`
- [ ] Structure or patterns updated in `doc/spec/architecture.md`
- [ ] Dependency changes recorded in `doc/spec/tech-stack.md`
- [ ] Changed procedures updated in `doc/guide/`
- [ ] Onboarding (`doc/README.md`) still matches the code and docs it traces
- [ ] New decisions written as ADRs in `doc/decision/`
- [ ] Every rule the change adds or moves lives in one place
      ([doc/workflow.md](../../workflow.md), Rule placement)
- [ ] Every text the change adds or edits meets [doc/workflow.md](../../workflow.md), Writing
- [ ] Design and code in step ([doc/spec/design.md](../../spec/design.md), Design and
      code in step): the `.dc.html` sources and their sheets, re-rendered in this pull
      request, the `Design:` lines, `tokens.json` and the theme tokens in code, the rows
      of `element.md`
- [ ] Every changed screen and dialog with mockups checked by the developer on Android
      and iOS against them, light and dark ([doc/workflow.md](../../workflow.md),
      Verification)
- [ ] Every extend-or-new choice of a widget, and every other feature that an edited or
      promoted widget touches, recorded under Files to touch
      ([doc/spec/architecture.md](../../spec/architecture.md), Principles)
- [ ] Every scenario in the delta has a test named by its ID that asserts its THEN, or it or
      its requirement is on the `Manual` line of its behavior file

## Before merge

- [ ] Review reports: no open `blocker` or `should fix` findings
- [ ] Every step of this pull request done

## Deviations from the approved plan

- <date>: <what changed and why>
