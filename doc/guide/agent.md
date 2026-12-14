# AI agents

**Here:** what the Claude Code agents of `.claude/agents/` need to run, why each runs on its
model and effort level and without skills, and what each entry of the sandbox is for.

**Not here:** the rules agents follow (`CLAUDE.md`; `.claude/agents/`); the agent access
policy ([spec/security.md](../spec/security.md), Agent access); when each agent runs
([workflow.md](../workflow.md), Changes).

## Reviewers (Claude Code)

Step 4 of the change workflow runs the reviewers that the diff's paths call for:
`code-reviewer`, `conformance-reviewer`, `security-reviewer` and `design-reviewer`
([workflow.md](../workflow.md), Changes). `plan-reviewer` checks a change plan against its
proposal, the code and the rules. Each is a file in `.claude/agents/` with its checklist;
all five read `.claude/agents/_review.md`, which holds their parameters, finding format and
shared rules. Their limits are the agent access policy, as for every session
([spec/security.md](../spec/security.md), Agent access), so they need **workspace trust**
accepted for the project folder in Claude Code: until then Claude Code applies the `deny`
and `ask` rules of the project's `.claude/settings.json` but not its `allow` rules, so every
allowed command asks ([Claude Code docs,
Permissions](https://code.claude.com/docs/en/permissions), checked 2026-11-26).

## Test and code agents (Claude Code)

Step 3 of the change workflow runs the `test-writer` and `implementer` agents
(`.claude/agents/test-writer.md`, `.claude/agents/implementer.md`;
[workflow.md](../workflow.md), Changes). The workspace trust of Reviewers applies to
them too.

## Versions and context

Every agent sets `omitClaudeMd: true`, which needs Claude Code v2.1.271 or later
([Claude Code docs, Subagents](https://code.claude.com/docs/en/sub-agents), checked
2026-11-25). Claude Code ignores a field it does not recognize, so an older version loads
every `CLAUDE.md` without an error (same page). Every agent reads
`.claude/agents/_rules.md`, and the reviewers also `_review.md`; neither has frontmatter, so
Claude Code does not list them as agents. Continuing an agent that already ran
(`CLAUDE.md`, Change workflow) needs v2.1.304 or later: an older version can forget the
agent's last work (same page, checked 2026-11-26).

A new run starts with an empty context. No agent gets a `CLAUDE.md`; each reads only the
documents its definition names, and from the change folder only the files and sections it
names, so its context holds what its task needs. A continued agent keeps its whole history
and does not reread the documents it already read (same page, checked 2026-11-26).

## Models and effort

The `model` and `effort` fields of each agent set its model and effort level. Opus 5.5 and
Sonnet 5.5 default to `medium`, and Claude Code recommends `medium` for well-scoped work and
`high` where verification matters (Claude Code docs, Model configuration, checked
2026-12-13):

| Agent | Model, effort | Reason |
|---|---|---|
| `plan-reviewer` | Opus, `medium` | A small input; a plan error spreads to every pull request |
| `test-writer` | Opus, `high` | It writes tests from the spec, the signatures and the ARB texts, and `implementer` fits its code to them, so a wrong test is caught late |
| `implementer` | Sonnet, `medium` | A clear scope, checked by the tests |
| `code-reviewer`, `conformance-reviewer`, `security-reviewer` | Sonnet, `high` | Verification |
| `design-reviewer` | Sonnet, `medium` | A well-scoped comparison |

A model or an effort level changes only in a change of its own.

## Skills and tools

The agents have no Grep and no Glob tool, and search only with
`fvm dart run tool/review_diff.dart search`, which never searches the secret files
(`.claude/agents/_rules.md`, Access). Claude Code 2.1.310 in the desktop app gave neither a
session nor a subagent these two tools, although the agents' `tools` lists named them:
`grep`, `find` and `rg` were shell functions of Claude Code inside Bash (observed
2026-12-13). The lists hold only the tools every environment gives, so an agent works the
same everywhere.

The agents have no skills and no MCP tools: their `tools` lists hold neither the Skill
tool nor an MCP tool, and they set no `skills` field. Their rules live in `doc/`, and most
skills of the dart-flutter plugin contradict them: `dart-generate-test-mocks` uses mockito
(the project uses mocktail), `dart-run-static-analysis` runs `dart fix --apply` (a bulk
change), `flutter-apply-architecture-best-practices` describes another architecture (the
plugin's skill descriptions, checked 2026-11-26). Add a skill or an MCP tool to an agent
only in a change of its own that checks it against `doc/`.

## Agent sandbox

`.claude/settings.json` turns on the Claude Code sandbox. It runs on macOS (Seatbelt, nothing
to install) and on Linux and WSL2 with `bubblewrap` and `socat` installed; native Windows and
WSL1 have none. `/sandbox` in Claude Code shows what is missing; restart Claude Code after
installing it ([Claude Code docs, Sandboxing](https://code.claude.com/docs/en/sandboxing),
checked 2026-11-26). The policy rules: [spec/security.md](../spec/security.md), Agent
access. What each sandbox entry is for:

- `failIfUnavailable: true`: where the sandbox cannot run, Claude Code stops at startup
  instead of running commands without it (same page), so agents need macOS, Linux or WSL2.
- `allowUnsandboxedCommands: false`: a command that the sandbox stops is never retried
  outside it.
- `filesystem.allowWrite`: the caches Flutter, Dart and FVM write outside the project
  (`~/fvm`, `~/.pub-cache`, `~/.dartServer`, `~/.dart-tool`, `~/.flutter`,
  `~/.config/flutter`).
- `filesystem.allowRead`: `android/local.properties`, which the Flutter tool reads and rewrites
  on every command. Claude's file tools still cannot read it.
- `network.allowLocalBinding`: `flutter test` starts a local HTTP server. A sandboxed process
  can then listen on every interface, not only `localhost`.
- `network.deniedDomains`: GitHub, so no command can push.
- No `excludedCommands` ([spec/security.md](../spec/security.md), Agent access, `sandbox`).
  Inside the sandbox, `fvm flutter build` and `fvm flutter run` fail: Gradle needs the network
  and `~/.gradle`.

Inside the sandbox, git cannot read the Firebase configs: `git status` prints "Operation not
permitted" for them, and `git switch` and `git checkout -b` list them as deleted (`D`,
observed 2026-12-13). The files stay intact, and both commands still work.

Claude Code can leave an empty `.claude/.cc-writes` folder in a subfolder of the project, such
as `lib/` (observed 2026-12-07). Git skips empty folders, so it never reaches a commit.
`tool/check_setup.dart` warns about every `.claude` folder below the repository root other
than the root's own, outside build and tool caches (`.git`, `.dart_tool`, `build`, `Pods`,
`.gradle`); the developer deletes it, or the agent after the developer's yes.

The hooks of `.claude/settings.json` are shell commands that need `jq`; Claude Code runs
them with `sh` on macOS and Linux ([Claude Code docs,
Hooks](https://code.claude.com/docs/en/hooks), checked 2026-11-26). Without `jq` the format
hook formats nothing and reports nothing, and the format check of CI fails; the other hooks
refuse every edit and every Bash command until `jq` is installed, except the hook on the
files of `test-writer` and `implementer`, which passes every call: without `jq` it cannot
tell an agent from the main session, and refusing every Read would stop every session. So
without `jq` only a `test-writer` Read of `lib/` is left to the agent's own rules. The
hooks guard the workflow against mistakes; they match the text of a command or a path, so
they are no security boundary ([spec/security.md](../spec/security.md), Agent access). The
hooks:

- After `Edit` or `Write`: formats the edited `.dart` file, except generated files.
- Before `Edit` or `Write`: refuses an edit inside the repository and outside `doc/change/`
  while a change folder has no `change-plan.md` with an `Approved:` line
  ([workflow.md](../workflow.md), Changes). Files outside the repository stay editable.
- Before `Bash`: refuses a `git commit` that a subagent runs; one on `develop`, `main` or a
  detached HEAD; and one with `--amend`, `--no-verify`, `--no-gpg-sign` (or an abbreviation
  of them, which git accepts), `--all` or a short flag that holds `a` or `n` (`-a`, `-n`,
  `-am`). So the main session, which commits
  without asking, commits only its staged files on a change branch; those other commits
  are the developer's. The hook drops quoted text before it reads the command, so a
  commit message or a search for the phrase is never refused, and a `git commit` inside
  quotes (`sh -c "git commit …"`) is never seen.
- Before `Bash`, inside an agent of `.claude/agents/`: refuses a command that does not start
  with `fvm ` or that holds a shell operator or a line break. Which `fvm` commands an agent
  runs, this hook does not check; the agent keeps to its own list
  (`.claude/agents/_rules.md`, Access), and the next hook checks those of `test-writer`
  that run `tool/review_diff.dart`. The hooks know the agent by the `agent_type` field
  of their input (same page, checked 2026-12-13).
- Before `Bash`, inside `test-writer`: refuses a command that runs `tool/review_diff.dart`
  other than as `search` with `--` followed only by paths in `doc/`, `test/` or
  `lib/l10n/arb/`, and no path with `..`. It reads the command lower-cased and split at whitespace, so
  a quoted search text that holds ` -- ` is refused.
- Before `Read`, `Edit` or `Write`, inside `test-writer` or `implementer`: refuses a path
  with a `.` or `..` segment, a `//` or a leading `~`; for `test-writer`, a Read under
  `lib/` outside `lib/l10n/arb/` and an edit outside `test/`; for `implementer`, an edit in
  `test/`. It compares paths lower-cased, because the file system of macOS ignores case
  (`Lib/` reaches `lib/`).
