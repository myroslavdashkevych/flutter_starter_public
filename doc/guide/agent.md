# AI agents

**Here:** what the Claude Code agents of `.claude/agents/` need to run, why each runs on its
model and without skills, and what each entry of the sandbox is for.

**Not here:** the rules agents follow (`CLAUDE.md`; `.claude/agents/`); the agent access
policy ([spec/security.md](../spec/security.md), Agent access); when each agent runs
([workflow.md](../workflow.md), Changes).

## Change reviewer (Claude Code)

Step 4 of the change workflow runs the `change-reviewer` agent
(`.claude/agents/change-reviewer.md`). Its limits are the agent access policy, as for every
session ([spec/security.md](../spec/security.md), Agent access), so it needs **workspace
trust** accepted for the project folder in Claude Code: until then Claude Code applies the
`deny` and `ask` rules of the project's `.claude/settings.json` but not its `allow` rules, so
every allowed command asks ([Claude Code docs,
Permissions](https://code.claude.com/docs/en/permissions), checked 2026-11-26).

## Test and code agents (Claude Code)

Step 3 of the change workflow runs the `test-writer` and `implementer` agents
(`.claude/agents/test-writer.md`, `.claude/agents/implementer.md`;
[workflow.md](../workflow.md), Changes). The workspace trust of Change reviewer applies to
them too. Both set `omitClaudeMd: true`, which needs Claude Code v2.1.271 or later
([Claude Code docs, Subagents](https://code.claude.com/docs/en/sub-agents), checked
2026-11-25). Claude Code ignores a field it does not recognize, so an older version loads
every `CLAUDE.md` without an error (same page). All three agents read
`.claude/agents/_rules.md`, which has no frontmatter, so Claude Code does not list it as an
agent. Continuing an agent that already ran (`CLAUDE.md`, Change workflow) needs v2.1.304 or
later: an older version can forget the agent's last work (same page, checked 2026-11-26).

A new run starts with an empty context. `change-reviewer` gets both `CLAUDE.md` files with
the documents the project's `CLAUDE.md` imports (checked on a run, 2026-11-25);
`test-writer` and `implementer` get no `CLAUDE.md` and read only what their Procedure
names. A continued agent keeps its whole history and does not reread the documents it
already read (same page, checked 2026-11-26).

The `model` field of each agent sets its model. `test-writer` runs on Opus: it writes tests
from the spec and the signatures alone, and `implementer` fits its code to them, so a wrong
test is caught only when the reviewer reads it or `implementer` reports it.
`implementer` and `change-reviewer` run on Sonnet: the tests check the implementer's code,
and the reviewer follows its checklist. A model changes only in a change of its own.

The three agents have no skills and no MCP tools: their `tools` lists hold neither the Skill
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

`git status` prints "Operation not permitted" for the Firebase configs inside the sandbox
and still works.

Claude Code can leave an empty `.claude/.cc-writes` folder in a subfolder of the project, such
as `lib/` (observed 2026-12-07). Git skips empty folders, so it never reaches a commit.
`tool/check_setup.dart` warns about every `.claude` folder below the repository root other
than the root's own, outside build and tool caches (`.git`, `.dart_tool`, `build`, `Pods`,
`.gradle`); the developer deletes it, or the agent after the developer's yes.

The format hook of `.claude/settings.json` is a shell command that needs `jq`; Claude Code
runs it with `sh` on macOS and Linux ([Claude Code docs,
Hooks](https://code.claude.com/docs/en/hooks), checked 2026-11-26). Without `jq` it formats
nothing and reports nothing, and the format check of CI fails.
