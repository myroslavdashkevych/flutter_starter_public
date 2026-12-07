# CI

**Here:** what the GitHub Actions workflow runs and how to keep its settings, how to run
the red-first check locally, how Dependabot updates dependencies, and the repository
settings that make a CI result valid.

**Not here:** the checks themselves ([workflow.md](../workflow.md), Verification); the
security rules for CI ([spec/security.md](../spec/security.md), Dependencies and CI); the
project setup ([setup.md](setup.md)).

## Workflow

`.github/workflows/ci.yml` runs on every pull request and on pushes to `main` and
`develop`. It installs the Flutter version from `.fvmrc` with `subosito/flutter-action`,
which reads that file directly, generates code and localizations, and then runs the
command checks of [doc/workflow.md](../workflow.md), Verification: the format check,
analyze, the code checks (`tool/check_architecture.dart`, `tool/check_naming.dart`,
`tool/check_test_lint.dart`; [spec/architecture.md](../spec/architecture.md), Import rules),
the spec conventions (`tool/check_spec.dart`, [doc/workflow.md](../workflow.md),
Requirements), design and code in step (`tool/check_design.dart`,
[spec/design.md](../spec/design.md), Design and code in step), the setup warnings and
the tests. `tool/check_setup.dart` warns when the Flutter or Dart version in
[spec/tech-stack.md](../spec/tech-stack.md), Verified toolchain, differs from the SDK it runs
on, and when `config/prod.json` enables Google sign-in without Apple sign-in
([store-release.md](store-release.md), iOS); a warning appears as an annotation and never
fails the job. Its third warning, about a `.claude` folder below the repository root
([agent.md](agent.md), Agent sandbox), shows only locally: such a folder is never
committed. The tests run with `--coverage`, and the next step writes the line coverage to
the run summary, without a threshold. It counts only the hand-written files that
some test loads (generated files and `lib/app/config/firebase/` are left out), so a file that
no test imports, such as `lib/main.dart`, is not in the figure.

The spec check runs with `--base`: the target branch (`origin/<base_ref>`) on a pull request,
the previous tip (`github.event.before`) on a push, and no base on a branch's first push. It
fails when a requirement, scenario or screen ID of the base disappeared without being
retired, when a scenario is named by fewer tests than in the base, or when a file of a tests
commit changed later, without a record ([doc/workflow.md](../workflow.md), Changes). For
this the checkout uses `fetch-depth: 0`; a shallow clone has no base revision, and the step
would exit 2.

The red-first step runs on pull requests into `develop` only, after the tests and the
coverage summary, because it replaces `lib/`. A pull request into `main` brings only tests
that already passed the step in their own pull requests into `develop`, and compared with
`main` it would count every test added since the last release as new. `tool/red_first.dart
list` finds the new tests named by a scenario ID and the revision to run them on (the tests commit, else the target branch); the
step deletes `lib/`, checks out that revision's `lib/`, generates code and localizations
again, runs the new test files with `--file-reporter json`, and `tool/red_first.dart check`
fails when one of the new tests passed ([doc/workflow.md](../workflow.md), Changes, red
first). Without new tests it ends after the list. Test files of `test/tool/` are never
listed: they test the tools, not scenarios. A local run needs a git worktree, which the agent
sandbox denies, so agents never run it. To run it yourself after committing the tests (the
worktree holds only committed files), from the repository root:

```bash
git worktree add --detach ../red-first HEAD
cd ../red-first
fvm flutter pub get
fvm dart run tool/red_first.dart list --base develop red_first.json
```

`red_first.json` names the revision and the test files. When its `files` list is empty,
there is nothing to run; otherwise, with `<revision>` and `<files>` from it (`flutter test`
exits with an error when the new tests fail, as they should; `check` gives the result):

```bash
rm -rf lib
git checkout <revision> -- lib
fvm dart run build_runner build
fvm flutter gen-l10n
fvm flutter test --reporter silent --file-reporter json:results.json <files>
fvm dart run tool/red_first.dart check red_first.json results.json
cd -
git worktree remove --force ../red-first
```

The last step warns, once per folder, while `doc/change/` holds anything besides
`_template`. A change may land in several pull requests, so its folder stays in `develop` until
the last one deletes it ([doc/workflow.md](../workflow.md), Changes). The warning keeps a
forgotten folder visible and never fails the job.

The runner may call `flutter`/`dart` directly: the FVM-only rule applies to work
on developer machines, and the runner installs exactly the version from `.fvmrc`.

The token settings (`permissions`, `persist-credentials`) and the SHA pins of actions
follow [spec/security.md](../spec/security.md), Dependencies and CI. Other settings in the
workflow; keep them when you change it:

- `concurrency`: a new push to a pull request cancels its previous run; runs for
  pushes to `main` and `develop` are never cancelled.
- `timeout-minutes: 30`: a hung run stops after half an hour instead of GitHub's
  default of six hours, which would use up Actions minutes. How to keep it right:
  - **Rule:** about three times the usual run time (Actions tab, duration of recent
    runs). The starter runs in roughly 5-10 minutes, so 30.
  - **When to raise it:** when the usual run time passes a third of the limit (here
    10 minutes). Growth comes from more tests, golden tests, longer code generation
    and new steps such as builds. Raise it in the same change that makes runs longer.
  - **When runs get long** (more than 15-20 minutes), split the job instead of only
    raising the limit: separate `analyze` and `test` jobs that run in parallel, each
    with its own `timeout-minutes`, and shard tests with
    `flutter test --total-shards=<n> --shard-index=<i>`.

Builds (APK/IPA) are not part of CI yet.

## Dependabot

`.github/dependabot.yml` checks `pub` packages and GitHub Actions once a month (on the first
day) and opens version update pull requests into `develop`
([spec/security.md](../spec/security.md), Dependencies and CI):

- Minor and patch updates of one ecosystem come in one grouped pull request; each major update
  comes in its own, because it may need code changes.
- Commits and titles start with `chore:` (`pub`) or `ci:` (actions). Branches are named
  `dependabot/<ecosystem>/...`, the exception to `<type>/<slug>`
  ([doc/workflow.md](../workflow.md), Changes).
- CI runs on them as on any pull request. A `pub` update changes `pubspec.yaml` and
  `pubspec.lock`; check its changelog, and merge it yourself once CI passes.
- `pub` uses `versioning-strategy: increase`: an update raises the lower bound in
  `pubspec.yaml` to the new version (`^5.8.0` becomes `^5.9.0`), so a project made from the
  starter resolves current versions even when its lock file is regenerated. Without the key,
  Dependabot guesses between `increase` (apps) and `widen` (libraries).
- `pub` has `open-pull-requests-limit: 3`: while three of its pull requests are open, no new
  one is opened, so unreviewed major updates do not pile up. Actions keep the default of 5.

Repository settings (Settings → Code security), once per repository; why:
[spec/security.md](../spec/security.md), Dependencies and CI.

- **Dependabot alerts:** on.
- **Dependabot security updates:** off.

After the first run, Insights → Dependency graph → Dependabot shows both ecosystems with a
successful last check.

## Branch protection

A pull request's CI result is only valid for the `develop` it ran against. When another pull
request merges first, an ID both changes added passes CI in each of them and collides in
`develop` ([doc/workflow.md](../workflow.md), Requirements). Which safeguard applies depends on
the GitHub plan:

- **If branch protection is available** (a public repository, or a private one on GitHub Pro,
  Team or Enterprise): in Settings → Branches, add a rule for `develop` (and `main`) with
  "Require status checks to pass before merging", the `verify` check, and "Require branches to
  be up to date before merging". GitHub then refuses to merge a stale pull request until it is
  updated from `develop` ("Update branch") and CI passes again.
- **If it is not** (a private repository on GitHub Free): nothing enforces it. Before merging,
  if `develop` has moved since the pull request's last CI run, re-run CI (a pull request run
  checks the merge with the current `develop`) or merge `develop` into the branch, and wait
  for CI to pass. If a collision slips through, CI fails on the push to `develop`; fix it
  right away by renumbering the second change's IDs.
