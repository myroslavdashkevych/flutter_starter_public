# Onboarding

**Here:** how to find your way around the starter as a person: the mental model, one request
traced through the code, the order to read the docs in, how a change goes, and where common
things belong.

**Not here:** rules (each lives in one document, linked below; the map of the documentation
and the change workflow: [workflow.md](workflow.md)); running the app, tools and Firebase
([guide/setup.md](guide/setup.md)).

New here? Run the app first ([guide/setup.md](guide/setup.md), Quick start). When building,
running or analyzing fails: [guide/troubleshooting.md](guide/troubleshooting.md).

## The mental model

The app has three layers, and dependencies point inward:

```
presentation  ──>  domain  <──  data
 (UI, Blocs)     (pure Dart)   (APIs, storage)
```

- **domain** says what the app can do: entities, repository contracts and use cases. It knows
  no Flutter, no HTTP and no storage, so it is the easiest part to read first.
- **data** implements the contracts: it calls APIs and storage and turns their answers into
  entities and `Result` values. Nothing above it ever sees an exception or a DTO.
- **presentation** shows state and sends events. A Bloc reaches data only through a use
  case, never directly.
- **app** wires everything together: dependency injection, routes and startup.

The rules behind this picture: [architecture.md](spec/architecture.md), Principles and
Terms.

## One request, end to end

Opening the Characters tab, from the route to the screen:

1. `app/router/routes.dart`: `CharacterListRoute` creates `CharacterListBloc` through DI,
   adds `CharacterListLoadRequested` and builds `CharacterListPage`. The page gets
   `onCharacterSelected` as a callback, so it never navigates by itself.
2. `presentation/character_list/bloc/character_list_bloc.dart`: the handler calls
   `GetCharacterPageUseCase` and emits a new `CharacterListState`.
3. `domain/use_case/character/get_character_page_use_case.dart`: trims the search query and
   calls `CharacterRepository.getPage`, a contract in `domain/repository/`.
4. `data/character/character_repository_impl.dart`: returns a fresh cached page from
   `CharacterHiveDataSource`, or asks `CharacterApiDataSource` (retrofit), stores the answer
   and returns it. A network or server failure falls back to a stale cached page, if there is
   one.
5. Back up: the result arrives as `Ok` or `Err`, the Bloc emits it, and the page rebuilds.
   A tap on a tile calls `onCharacterSelected(id)`, and the route builder opens
   `CharacterDetailRoute`.

What this flow must do is in [behavior/character.md](spec/behavior/character.md); how the
cache works is in [implementation/character.md](spec/implementation/character.md).

## Reading order

1. [product.md](spec/product.md): what the app is and what it is not.
2. One behavior file, for example [behavior/character.md](spec/behavior/character.md):
   requirements with IDs (`CHR-1`) and their scenarios, each with an ID of its own
   (`CHR-1.1`). Tests carry the scenario IDs in their names, so a search for an ID finds its
   tests.
3. The matching implementation file, for example
   [implementation/character.md](spec/implementation/character.md): the
   contracts, data sources and storage behind that behavior.
4. [architecture.md](spec/architecture.md) when you write code, and
   [code-style.md](spec/code-style.md) when you review it.
5. [design.md](spec/design.md) and [design/element.md](design/element.md) when you build
   UI: how the mockups and the code stay in step, and which widget builds each design
   element.
6. [security.md](spec/security.md): what must never reach the repository, logs, crash
   reports or analytics, and the protections the starter decided not to use.

[agent-reading.md](agent-reading.md) is written for AI agents: it tells them which
documents to read for which files. You can skip it.

## How a change goes

Every change has a size, and the size sets how much process it needs
([workflow.md](workflow.md), Scale by risk).

When a change adds or modifies requirements, an agent writes their tests before the code
exists, and another agent writes the code without touching the tests
([workflow.md](workflow.md), Changes).

Every change gets its own branch and pull request, or several: an L change always, an M
change sometimes, each pull request run by a Claude Code session of its own
([workflow.md](workflow.md), Changes). Before the pull request, the checks of [workflow.md](workflow.md), Verification,
run, and then the reviewer agents review it; CI runs those checks again, all but
the developer's check on a device ([guide/ci.md](guide/ci.md), Workflow).

Dependency updates are made by hand and follow a rule of their own
([workflow.md](workflow.md), Changes; [guide/ci.md](guide/ci.md), Dependency updates).

## Where does it go?

| You want to add | Start here |
|---|---|
| A screen | [architecture.md](spec/architecture.md), Adding a feature, which lists the steps in order; the screen entry: [workflow.md](workflow.md), Screens |
| A mockup, a token or a design element | [design.md](spec/design.md), Design and code in step; a widget: [architecture.md](spec/architecture.md), Principles |
| A call to an API | [architecture.md](spec/architecture.md), Networking: search the data sources first, since every remote call has one place; where the auth token may go: [security.md](spec/security.md), Tokens |
| A secret, an API key or a config value | [security.md](spec/security.md), Secrets and the repository |
| Stored data | [architecture.md](spec/architecture.md), Local storage: decide first whether it is a cache or user data |
| Logging, storing or sending personal data | [security.md](spec/security.md), Personal data and Local storage |
| A package | [tech-stack.md](spec/tech-stack.md) and [architecture.md](spec/architecture.md), External packages; a `pubspec.yaml` change needs approval. Updating an existing package: [guide/ci.md](guide/ci.md), Dependency updates |
| A text on screen | [architecture.md](spec/architecture.md), Localization, and [workflow.md](workflow.md), Verification |
| A decision worth explaining later | An ADR in `doc/decision/` ([workflow.md](workflow.md), ADRs) |

## Working with an AI agent

`CLAUDE.md` holds the rules for Claude Code, and `.claude/` holds its settings and hooks.
What to expect:

- A planning session writes the plan (`change-plan.md`) of an M or L change, has
  `plan-reviewer` check it and waits for your approval; until then a hook stops every edit
  outside the change folder. Fresh sessions then implement it, one per pull request
  ([workflow.md](workflow.md), Changes).
- What it may do alone, only after your click, or never is one policy,
  `.claude/settings.json`, with its shell commands in a sandbox
  ([spec/security.md](spec/security.md), Agent access).
- You approve the plan, answer the agents' questions and decide the findings marked
  `user`. The session runs the agents of the workflow's steps and commits on the change
  branch without asking, only where the workflow says; any other subagent run, a run of a
  reviewer, `plan-reviewer` included, beyond those the workflow runs without asking, and
  the deletion of the change folder wait for your yes (`CLAUDE.md`, Change workflow;
  [workflow.md](workflow.md), Changes).
- The reviewer agents only report; the session that made the change fixes the findings,
  brings you those marked `user` and shows you each fix it closes without a review round
  ([guide/agent.md](guide/agent.md), Reviewers; [workflow.md](workflow.md), Changes).
- The session brings you every test the `implementer` agent thinks wrong, and every rule
  change of the root cause loop ([workflow.md](workflow.md), Changes).
