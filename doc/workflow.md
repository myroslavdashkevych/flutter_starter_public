# Workflow

The specification in `spec/` describes how the app works **now**. Every behavior change
updates it in the same pull request. Plans live only while a change is in flight.

**Here:** the map of the documentation, who owns what, the format of requirements and screens,
the change workflow with its verification, ADRs, where a rule lives, links and writing rules.

**Not here:** how a person finds their way around ([README.md](README.md)); rules for
agents and commands (`CLAUDE.md`); what an agent reads, and when
([agent-reading.md](agent-reading.md)); structure and patterns
([spec/architecture.md](spec/architecture.md)); code style
([spec/code-style.md](spec/code-style.md)); security rules
([spec/security.md](spec/security.md)); the CI workflows in `.github/workflows/`
([guide/ci.md](guide/ci.md), Workflow).

## Map

| Path | What it holds | Changes when |
|---|---|---|
| [README.md](README.md) | Onboarding for people: the mental model, one request through the code, reading order, how a change goes, where common things belong | The structure or a traced flow changes |
| [agent-reading.md](agent-reading.md) | Reading rules for agents: what to read for which change | A document is added, moved or split |
| [spec/product.md](spec/product.md) | Vision, users, scope, the supported devices and orientations, non-goals, localization | Scope or the supported devices change |
| [spec/behavior/](spec/behavior/) | One file per area or cross-cutting topic: requirements with IDs and scenarios, screens | Any behavior change |
| [spec/implementation/](spec/implementation/) | One file per area or cross-cutting part: how it is built (contracts, data sources, storage keys, wiring) | How a part is built changes |
| [spec/architecture.md](spec/architecture.md) | Rules every change needs: layers, folders, import rules, data flow, and one section per cross-cutting pattern (errors, DI, networking, storage, time, state, routing, logging, testing) | Structure or a pattern changes |
| [spec/code-style.md](spec/code-style.md) | How code is written inside a file: naming, class member order, methods, widgets, language usage, with the source of each rule | A style rule or a lint changes |
| [spec/design.md](spec/design.md) | The design tool, the layout of `design/`, the rules that keep design and code in step, how screen mockups are named, ordered and stored, the sheets and the README images | The design tool or a rule for the design files changes |
| [spec/security.md](spec/security.md) | Every security rule of the app and the repository: secrets, agent access, tokens, logs and reports, personal data, storage, release hardening, CI; decisions on protections not used, with their triggers | A security rule or decision changes |
| [spec/tech-stack.md](spec/tech-stack.md) | Approved dependencies, core choices with their reasons, the verified toolchain, compatibility notes | `pubspec.yaml` or a toolchain version changes |
| [decision/](decision/) | The project's ADRs (`ADR-nnn`): why a decision was made, what was rejected | A decision is made or replaced |
| [design/](design/) | The design files: the tokens and element styles of the design system (`system/`), the element catalog (`element.md`), per area and device the canvas with the sources of its approved screen mockups and the overview sheet rendered from them (`screen/<area>/<device>/`) | A design is approved, a token changes, or a design element or its widget changes |
| [image/](image/) | The images of the root `README.md`, each next to its source (the showcase of the demo app's mockups, `showcase.json`; the project structure, `structure.html`; the change workflow, `workflow.html`), and their `render.json` | The folder structure or the change workflow changes, or a mockup the showcase shows changes (a re-render) |
| [change/](change/) | One folder per change in flight; deleted by its last pull request | During a change |
| [guide/](guide/) | How-tos: [setup](guide/setup.md), [CI](guide/ci.md), [AI agents](guide/agent.md), [new project](guide/new-project.md), [store release](guide/store-release.md), [troubleshooting](guide/troubleshooting.md) | A procedure changes |

## Source of truth

- The **spec** owns behavior, states and navigation.
- The **ARB files** (`lib/l10n/arb`) own the wording of user-facing texts. The spec quotes a
  text only where a behavior depends on it.
- The **design** owns the look: the `.dc.html` sources of the mockups in `design/screen/`
  (each device folder's `sheet.webp` is rendered from them for people) and the token
  values of `design/system/tokens.json` (colors, typography, fonts, spacing, radii and
  sizes), which the **theme tokens in code** (`lib/presentation/_shared/theme`: `AppTheme`
  and `AppColorExtension`, and `AppColor`, `AppFont`, `AppTypeScale`, `AppSpacing`,
  `AppRadius` and `AppSize` in `theme/const/`) mirror. Design and code change together, in the same
  pull request: a change of the design brings the matching change of the code, and a
  change of the code that alters the look brings the matching change of the design. What
  each kind of change updates: [spec/design.md](spec/design.md), Design and code in
  step.

When two of them disagree, when the spec and the code disagree, or when a built screen differs
from its approved design, stop and ask the user. Never resolve a conflict silently.

## Requirements

- **IDs.** An area prefix and a number: `NAV`, `AUTH`, `CHR`, `PRF`, `SET`, `NTF`, `OBS`,
  `SPL`, `FAV`, `ACC`, `FDB`. Each requirement is one observable behavior. Each scenario has
  an ID of its own: the requirement ID, a dot and a number (`FAV-2.1`).
- **Never reused.** A removed requirement is deleted from the spec and its ID is added to the
  `Retired` line at the end of its file, and stays there for good. A removed scenario's ID goes
  to the same line; a retired requirement retires its scenarios with it. A new scenario takes
  the next free number of its requirement, wherever it stands in the list, and a scenario whose
  text changes keeps its ID, so the proposal lists it as MODIFIED and the review rereads every
  test that names it. When a prefix is renamed, the new file lists every ID of the old prefix
  on its `Retired` line. A new ID takes the next free number and is reserved in the change's
  `proposal.md`. Two changes in flight may reserve the same number; the review sees only its
  own branch and cannot notice. CI catches it with the unique-ID check, but only in a run made
  after the other change merged: a pull request's CI result must be newer than the last merge
  into `develop` ([guide/ci.md](guide/ci.md), Branch protection). The change that merges
  second renumbers its IDs, together with its test names and references, since no check
  notices a test that still names the old ID.
- **Format.** The ID in bold, one sentence of behavior in the present tense, and at least one
  scenario. Every item nested in a requirement is a scenario: its ID in bold, then
  `WHEN … THEN …`, with `GIVEN` first when there is a precondition, or `GIVEN … THEN …` for a
  state without an event:

  ```
  - **FAV-2** A guest sees no favorite toggles.
    - **FAV-2.1** WHEN a guest opens the characters list THEN no tile shows a favorite toggle
  ```

- **Vague spots** are marked inline: `[NEEDS CLARIFICATION: <question>]`. Before changing a
  requirement that carries a marker, ask the user.
- **Implementation notes** in a behavior file hold only facts that explain an observable
  behavior. Everything else about how an area works goes to `spec/implementation/<area>.md`.
- **Tests** name the scenario they check: `'FAV-2.1: guest sees no toggle'`; a test that
  checks several lists them: `'FAV-1.1, FAV-11.1: adding sends the event'`. A `group` name may
  carry the IDs for all its tests. A name never starts with a requirement ID alone. Every
  scenario has at least one such test, or its ID or its requirement's ID is on the `Manual`
  line of its behavior file. `check_spec` checks only the names; the review reads the tests of
  the scenarios in a change's delta and checks that each asserts its THEN.
- **Manual checks.** A requirement or scenario that no automated test can reasonably check is
  listed on one `Manual` line right before the `Retired` line of its behavior file
  (`Manual: SPL-1, PRF-25`; a requirement ID there covers all its scenarios, so a scenario ID
  is never listed next to its requirement; a file without such entries has no `Manual`
  line). The scenarios are the manual check; no separate steps are written. The change that
  adds an ID there says why it cannot be automated (in `change-plan.md`, or in the review
  prompt for a change without a folder). When a test for it appears, the ID leaves the line.
- **Checked** by `tool/check_spec.dart`, also in CI: requirement, scenario and screen format,
  unique IDs, the `Retired` line, no gaps in the numbering of requirements, screens and the
  scenarios of each requirement, ID references in docs and code, and test names; every
  scenario has a test or a `Manual` entry, and the `Manual` line is well formed. With
  `--base <rev>` (in CI: the target branch, or the previous tip on a push) it also checks that
  no ID, scenario IDs included, defined or retired in that revision disappeared or left the
  `Retired` line, that no scenario is named by fewer tests than in that revision, and that no
  file of a `Change-step: tests` commit changed since, unless a record covers it (Changes);
  locally: `fvm dart run tool/check_spec.dart --base develop`. Also the
  layout of `decision/`: file names, the heading with the ID of the file name, and unique IDs;
  and the Flutter pin of `.fvmrc` against [spec/tech-stack.md](spec/tech-stack.md), Verified
  toolchain ([spec/security.md](spec/security.md), Dependencies and CI).

## Screens

Each screen has a global ID `SCR-n`, defined in the behavior file that owns it, with its route,
its states and the requirement IDs they relate to, and a design line:

- `Design: pending`: no approved design; the screen uses theme tokens and shared widgets only.
- Approved: its mockup sources under `design/screen/` (names and order:
  [spec/design.md](spec/design.md), Screens), one per state and theme for every device that
  [spec/product.md](spec/product.md), Devices declares, separated by `, `:
  `Design: doc/design/screen/favorite/phone/canvas/favorite-list--loading.dc.html,
  doc/design/screen/favorite/phone/canvas/favorite-list--loading--dark.dc.html, …` (written
  on one line).
- `Design: package (<package>)`: a screen that a package builds whole, whose look the design
  cannot set (SCR-10, `TalkerScreen` of `talker_flutter`). It has no mockups.

A dialog that no screen lists among its states (one that `app` shows, such as the
notification permission dialog) has no `SCR-n`. It is an item under `## Dialogs` in the
behavior file that owns it: its name in bold, its folder, its actions with the requirement
IDs they relate to, and the same design line.

## Changes

Every change, of any size, goes on its own branch from `develop`, named `<type>/<slug>` with
the type of its commit prefix, and reaches `develop` through a pull request; a change in
several pull requests (step 3) has a branch for each, whose slug names its part
(`feat/design-auth`). A dependency update that changes only versions (`pubspec.yaml`,
`pubspec.lock`, the SHAs of actions, `.fvmrc`) and what its procedure updates (for Flutter,
the Verified toolchain table and the other values that name the verified version, the
re-rendered sheets and README images: [guide/setup.md](guide/setup.md), FVM) needs no
change folder and is reviewed like a size S change; any other edit of code or docs makes it
a change of the size that Scale by risk gives. Packages, actions and Flutter are updated apart: packages on a `chore/` branch,
actions on a `ci/` branch, Flutter on a `chore/` branch of its own, with the `pubspec.lock`
changes the new SDK brings ([guide/ci.md](guide/ci.md), Dependency updates).
`main` receives only merges from `develop`. Commit messages are Conventional Commits in
English: `feat:`, `fix:`, `refactor:`, `test:`, `docs:`, `chore:`, `ci:`. Below the subject
line, after a blank line, a body says what the commit changes and why.

The **main session** is the Claude Code session that makes a change, or one pull request of a
change in several pull requests; the session that coordinates such a change (step 3) is not
one.

1. **Proposal** (`change/<yyyy-mm-dd>-<slug>/proposal.md`, from
   [the template](change/_template/proposal.md)): why, the spec delta grouped by target file
   (ADDED / MODIFIED with the full new text / REMOVED), design delta, acceptance criteria, out
   of scope, open questions. It may be written outside Claude Code.
2. **Change plan** (`change-plan.md`, from [the template](change/_template/change-plan.md)):
   written by Claude Code in a planning session after reading the code. Discrepancies
   between the proposal and the code come first; deviations from the approved plan are
   recorded at the end. The planning session writes only `proposal.md` and `change-plan.md`:
   a hook refuses every edit in the repository outside `doc/change/` while a change folder
   has no approved plan ([guide/agent.md](guide/agent.md), Agent sandbox). It runs the
   `plan-reviewer` agent on the plan and fixes its findings as step 4 fixes a review's,
   with the limit of runs that step 4 sets, then asks the user to approve the plan. On
   approval it adds the line `Approved: <yyyy-mm-dd>` below the plan's title.
3. **Implement** with tests named by scenario IDs. In the same pull request, merge the delta
   into `spec/`, write ADRs for durable reasoning and update the other docs ("Before review" in
   [the change plan template](change/_template/change-plan.md)), so the review sees the final
   spec. A change may land in several pull requests, and an L change always does: each merges
   the part of the delta it implements, so `develop` keeps a spec that matches the code, and
   `change-plan.md` marks each step with the pull request that lands it (`(PR 1)`).

   After approval the planning session implements nothing. On the turn of the approval it
   commits the change folder on a new branch from `develop` for the first pull request.
   For a change in one pull request it then starts the main session in the Claude Code
   app; for a change in several, it gives the user the prompt of a coordinator session,
   and the user starts it. The coordinator implements nothing and starts the main session
   of each pull request in turn. Each pull request runs steps 3-5 in its own main session,
   which begins with a fresh context and gets only the change folder, so the plan holds
   everything the work needs. Its prompt names the change folder, the pull request
   (`PR 1`), its steps in the plan, its branch and when it is done: Verification passed,
   the review without open `blocker` or `should fix` findings, the description written,
   and in the last pull request the change folder deleted.

   A session starts another only on a turn that the user's message began, never on one
   that another session's message or an automated event began; and a session that another
   session started in the same folder cannot edit `.claude/` (both observed 2026-12-13,
   Claude Code 2.1.310). So the coordinator starts the first main session on its first
   turn and each later one when the user tells it that the previous pull request is
   merged. For a pull request that changes `.claude/`, the planning session or the
   coordinator gives the user the prompt instead, and the user starts the session.

   The first main session continues the branch with the change folder; a later one creates
   its branch, under the name in its prompt, from `develop` updated after the previous
   merge. A session records its deviations from the plan in `change-plan.md` on its
   branch. Before the user merges the pull request, the coordinator reads the branch's diff
   and the deviations against the plan. A problem in the pull request itself (a step left
   out, a deviation not recorded) goes back to its session, which the user continues: it
   fixes the problem, runs Verification again, and the review again when the diff changed.
   A deviation that changes a later pull request goes to the user for approval before the
   merge, and the session of that pull request writes the changed plan. The coordinator
   starts the next session only after the merge, so every branch holds the parts before
   it. The sessions run one after another in the same checkout.

   A change with a folder whose delta adds or modifies requirements is implemented in three
   steps per pull request, so a test is never fitted to code that already exists. A size S
   change and a change without a requirement delta skip them.

   - **Skeleton:** the main session writes the classes and signatures that `change-plan.md`
     names, with new bodies that throw `UnimplementedError`, keeps the existing tests
     compiling and merges the pull request's part of the spec delta into `spec/`, so
     `test-writer` reads the final requirements. It adds every new user-facing string of the
     pull request to both ARB files, so `test-writer` finds their texts: the English text
     from the spec's quote, else from the approved mockup, else from the user; the Ukrainian
     translation by the main session; then `fvm flutter gen-l10n`, so the skeleton and the
     tests compile with the new strings (`lib/l10n/gen/` is not committed). It also removes the tests of the scenarios
     the delta removes and lists them under "Test changes" (Records, below). Until the tests
     commit, `check_spec` reports the new scenarios as untested. Its commit has the trailer
     `Change-step: skeleton`.
   - **Tests:** the `test-writer` agent
     ([.claude/agents/test-writer.md](../.claude/agents/test-writer.md)) writes the tests of
     the pull request's scenarios from the spec and the signatures, without reading the
     code in `lib/` (of `lib/` it reads only the ARB files); each fails on the skeleton.
     Their commit has the trailer `Change-step: tests`.
   - **Implementation:** the `implementer` agent
     ([.claude/agents/implementer.md](../.claude/agents/implementer.md)) fills in the
     skeleton and never edits `test/`. It keeps the keys and English texts of the
     skeleton's strings and adds only a string the skeleton did not add. Hooks enforce the
     file limits of both agents ([guide/agent.md](guide/agent.md), Agent sandbox).

   Each agent runs once per pull request, with every scenario of it in one prompt; which
   runs wait for the user's yes: `CLAUDE.md`, Change workflow. The main session commits the
   skeleton when it is written, and the tests after it reads the `test-writer` report, each
   with its trailer; the implementation waits for the final commit (step 4).
   A trailer is a `Key: value` line in the last paragraph of the commit message; it stays
   when the subject is reworded.

   Tests never change silently, in any change:

   - **Red first.** A test that a pull request into `develop` adds, whose name starts with a
     scenario ID, fails on the `lib/` of the tests commit, or of the base without one; a
     compile error counts as a failure. The tests of `tool/` in `test/tool/` are not
     scenario tests and are left out. The CI step ([guide/ci.md](guide/ci.md), Workflow)
     checks it.
   - **Records.** A test removed (fewer tests name a scenario than in the base) and a file of
     the tests commit changed later are listed with the reason under "Test changes" in
     `change-plan.md`; a new test that cannot fail first (its code exists, or only its
     scenario's wording changed) under "Not red". A change without a folder writes the same
     in a `Test-change:` or `Not-red:` trailer of a commit on the branch. A record names
     what it covers by the name its check looks for: a removed test by its scenario ID, a
     changed file of the tests commit by its path, a test that is not red by its full name.
     `tool/check_spec.dart --base` checks the first two (Requirements), the CI step the
     third; both also read the change plan of a folder deleted on the branch.

   Then run Verification (below).
4. **Review** by the reviewer agents of `.claude/agents/`, each checking one part of the
   change (checklists there; parameters, finding format and shared rules in
   [.claude/agents/_review.md](../.claude/agents/_review.md)). The main session lists the
   changed files with `fvm dart run tool/review_diff.dart files` and runs every reviewer
   whose paths the diff touches:

   | Agent | Checks | Runs when the diff touches |
   |---|---|---|
   | `code-reviewer` | Correctness of the code and tests (the app, the repository tools, the native code, the hooks, the CI workflows), layers, code style | `lib/`, `test/`, `tool/`, `ios/`, `android/`, `.claude/settings.json`, `.github/workflows/` |
   | `conformance-reviewer` | The change against its proposal and plan; spec, scenario tests, docs (README images included), agent definitions, strings, guarded files | always |
   | `security-reviewer` | [spec/security.md](spec/security.md) | a file outside `doc/`, or `doc/spec/security.md` |
   | `design-reviewer` | The UI against its `.dc.html` sources, tokens, `element.md`, literal design values, the reuse procedure, accessibility | `lib/presentation/`, `doc/design/` |

   The reviewers report; the main session fixes. Each finding is marked `auto` (a written
   rule decides the fix, inside the approved plan) or `user`; the main session fixes an
   `auto` finding without asking and brings a `user` finding to the user (criteria:
   `_review.md`, Findings). A reviewer is a separate agent that starts without the author's
   reasoning, so it checks the change as written. Size S changes are reviewed too, without a
   change folder.

   A repeated review (a round) runs the reviewers whose findings need it and those whose
   paths the fixes touched. A finding is closed without a round when it is marked `auto`, or
   marked `user` and fixed as the user approved; when its fix changes only the text of a doc
   (a file in `doc/` or the root `README.md`) that holds the line the finding names (a
   paragraph, list item or table row, as Writing defines a text); and when none of these
   applies to the fix:

   - it fixes a `blocker`;
   - it fixes a `security-reviewer` finding and changes any file other than a doc;
   - it changes the behavior of code, or changes a test, a requirement or a scenario;
   - it changes a rule whose exact text the user did not approve;
   - it touches a path of a reviewer that has not run on the change.

   Every other finding is closed only by a round. The session that closes a finding without
   a round shows the user the finding and the diff of its fix, and says that it closed the
   finding without a round. The reviewers of a round read the whole diff, so they also check
   the fixes of the findings closed without one. The findings of `plan-reviewer` on a plan
   follow the same rule (step 2). The first review and one round run without asking; so do
   the first run of `plan-reviewer` on a plan and one repeated run (step 2). Before any
   further run, the session that runs it compares the reports and names the cause: the same
   finding again (the fix does not work), new findings from the fixes, a reviewer that
   contradicts itself or churns `nit` findings, or a finding in code the first review
   already saw. Each further run waits for the user's yes; a cause in a reviewer goes
   through the root cause loop below.

   **Root cause loop.** A bug found in code written in the change workflow (by an agent, or
   by the main session in a size S change) is not fixed in place. The main session names
   its cause: a spec gap; a rule missing or ambiguous; a rule not read (a gap in
   [agent-reading.md](agent-reading.md) or in a procedure); a rule read and not followed; a
   weak test. It asks the agent that wrote the code, continued so it keeps its context, why
   it did so and which rule would have prevented it, and treats the answer as evidence, not
   a verdict. The rule change is general, not fitted to the one bug; it waits for the user's
   yes and goes into the final commit. Then the work is redone in a fresh context. In a
   change implemented in three steps, with the user's yes, the files `implementer` changed go
   back to the tests commit and the files it created are deleted, while the docs and the
   records of `change-plan.md` stay; a regression test that a `test-writer` run writes for a
   missing one is committed with the trailer `Change-step: tests`; then `implementer` runs
   anew. In a size S change, the code goes back to the branch's base, the rule change and the
   records stay, and a new session redoes the code. The cause and the rule change are
   recorded under "Root causes" in `change-plan.md`, or, for a change without a folder, in a
   `Root-cause:` trailer of a commit on the branch.

   Once the review has no open `blocker` or `should fix` finding, the main session commits
   the pull request's work in one final commit: the implementation, the docs and every
   review fix.
5. **Before merge:** every pull request of the change ends with its description step of
   `change-plan.md`; the last one first deletes the change folder from disk, untracked
   files included, and commits the deletion on its own. Git history and the PRs keep the
   record; there is no archive folder. CI warns while a change folder exists, so a
   forgotten one stays visible.

**Commits.** The main session commits only where the steps above name a commit; every other
edit, review fixes included, waits for the final commit (step 4), so a branch holds no
commit per fix or review round. Two cases add a commit:

- A change without a folder that needs a `Test-change:` record commits its work with that
  trailer before Verification, because `tool/check_spec.dart --base` reads the trailer only
  from commits; its review fixes then go into one more commit after the review. A
  `Not-red:` trailer, which only the CI step reads, goes into the final commit.
- A fix after the final commit (a CI failure, a problem the coordinator finds) is one more
  commit, made once Verification passes again and, when the diff changed, the review, as
  step 3 says for a problem the coordinator finds; it is a commit of its own because the
  branch may already be pushed. An amend stays the developer's (`CLAUDE.md`, Safety).

### Verification

Before a change is called done:

1. If annotated classes or ARB files changed: `fvm dart run build_runner build` /
   `fvm flutter gen-l10n`
2. `fvm flutter analyze` (no issues)
3. `fvm dart run tool/check_architecture.dart`, `fvm dart run tool/check_naming.dart`,
   `fvm dart run tool/check_test_lint.dart`, `fvm dart run tool/check_spec.dart --base develop`,
   `fvm dart run tool/check_design.dart` and `fvm dart run tool/check_setup.dart` (warnings
   only: read them)
4. `fvm flutter test`
5. `fvm dart format` on changed files only
6. New user-facing strings exist in both `app_en.arb` and `app_uk.arb`
7. Docs match the change: the "Before review" list of
   [the change plan template](change/_template/change-plan.md)
8. A change of what a screen or dialog shows: the developer runs the app on Android and iOS
   and compares each changed screen and dialog with its mockups, light and dark: their tiles
   on the `sheet.webp` of its area and device, or a single mockup rendered on request
   ([guide/setup.md](guide/setup.md), Design mockups). Tests render text with a test font,
   and agents do not run the app ([spec/security.md](spec/security.md), Agent access), so
   no other step sees the result; the change is not done until the developer has checked
   it. A screen or dialog whose `Design:` line is `pending` or `package (…)` has no mockups
   (Screens) and is not compared. CI cannot run this step.

### Scale by risk

| Size | Examples | Process |
|---|---|---|
| S | Bug fix that restores specified behavior, typo, refactor without behavior change, docs change that changes no rule, requirement or screen (wording, links, structure) | No change folder; a bug fix adds a regression test named by the ID of the broken scenario that asserts its THEN; the "Before review" list of the change plan template still applies |
| M | Small behavior change, structural refactor | Short proposal and change plan |
| L | New feature, architecture, data model | Full proposal, research, ADRs |

Only the four kinds listed for S, and a dependency update (Changes), go without a change
folder; any behavior change is M or L.
Any behavior change updates the spec, whatever its size.

## ADRs

[decision/_template.md](decision/_template.md): context, decision, alternatives considered,
consequences, status (`Accepted` or `Superseded by <ID>`). An ADR is never rewritten; a new
decision supersedes it. Only its links may be fixed when their target moves.

ADRs are `ADR-nnn` in `decision/`, numbered from `ADR-001`. The starter has none: its rules
live in `spec/` and `guide/`. `tool/check_spec.dart` checks the layout (Requirements).

## Rule placement

Each rule lives in one place: one document, or `CLAUDE.md` for a rule that applies only to
agents. Every other place, code and config comments included, links to it (Links) instead of
repeating it. There are three exceptions. The comments of `pubspec.yaml` may restate a rule
(what a package is for, why a version is held back), so its reader does not look it up.
`.claude/agents/_rules.md` and `.claude/agents/_review.md` may restate rules of the project
`CLAUDE.md` and of the documents it imports, because an agent with `omitClaudeMd: true` does
not load them. The `description` field of each reviewer in `.claude/agents/` states when it
runs, which Changes, step 4, also holds, because Claude Code reads that field to choose an
agent.

## Links

Link to a file and name the heading ("`guide/setup.md`, Flavors"). Do not refer to
section numbers: they change when a document is reorganized. `tool/check_spec.dart` checks
that relative links point to an existing file and heading; links inside `change/` are not
checked.

## Writing

Every text that a change adds or edits in `doc/`, the root `README.md`, `CLAUDE.md` and
`.claude/agents/` meets four criteria. A text is the paragraph, list item or table row that
holds an added or changed line. Code comments follow
[spec/code-style.md](spec/code-style.md), Language usage.

- **Accurate.** Every fact (a version, a name, a path, a value, a command, a behavior)
  matches the code, the configs or the source it names. A fact from outside the repository
  names its source or the date it was checked.
- **Unambiguous.** A sentence has one reading. A term keeps its meaning
  ([spec/architecture.md](spec/architecture.md), Terms). A rule leaves no choice open:
  "should", "usually" and "if needed" appear only where the choice is the reader's, and then
  the text says what decides it.
- **Logical.** The text belongs to its section and to what its file holds: the **Here:**
  line, or the title and opening paragraph of a file without one. Steps come in the order
  they are done. A text never contradicts another document.
- **Concise.** Every sentence gives the reader a fact, a rule or a reason they need. Nothing
  is said twice in a file, a linked rule is not restated (Rule placement), and there is no
  filler.
