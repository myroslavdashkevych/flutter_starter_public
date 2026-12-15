# Architecture

Clean Architecture with three layers: `domain` split by kind, `data` by business area,
`presentation` by user flow (feature).

**Here:** the rules every change needs: principles and terms, the folder structure, import
rules, data flow, and one section per cross-cutting pattern (use cases, errors, entities, DI,
state, routing, networking, storage, time, logging, localization, testing).

**Not here:** how code is written inside a file and every naming rule
([code-style.md](code-style.md)); how one area or cross-cutting part is built
([implementation/](implementation/)); behavior
([behavior/](behavior/)); security rules ([security.md](security.md)); packages
([tech-stack.md](tech-stack.md)); the reasons behind a
project's own decisions ([ADRs](../decision/)).

## Principles

1. **Dependencies point inward.** `presentation` and `data` depend on `domain`; `domain`
   depends on nothing but pure Dart.
2. **The UI reaches the domain only through use cases.** Use cases combine business areas;
   each area has one repository, shared by any number of use cases.
3. **`app` is the only top-level folder that knows every layer.** It wires DI, routing and
   bootstrap.
4. **Shared code respects layer rules.** Code shared inside a layer lives in that layer's
   `_shared/` folder, so the layer's rules apply to it.
5. **Promote on second use.** Code moves to `_shared/` only when a second consumer needs it.
   A consumer is a feature or an area, `app`, or code in the same `_shared/`; the files of one
   feature or area are one consumer, and a widget that `app` passes to features through a
   builder counts once for each of them (the favorite toggle). Before writing an extension,
   search `lib/` for extensions on the same type (`on Failure`); before writing a helper,
   search `shared/utils/` and the `_shared/` of its layer. An extension or a helper found in
   another feature or area is the first use, and the new code promotes it instead of
   repeating it (a widget: step 3 below). Generated
   `…Patterns` extensions of freezed do not count. Before writing a widget, follow the reuse
   procedure:
   1. Search the element catalog ([design/element.md](../design/element.md)),
      `presentation/_shared/widget/`, `presentation/_shared/component/` and the `widget/`
      and `page/` folders of every feature, private classes included, for a widget that
      builds the same design element. A dialog, a SnackBar, a form field, or a loading,
      empty, message or failure view always has a match: the shared one.
   2. A match that does the job is used as it is. A close match, one that lacks something
      the job needs, is either extended with optional parameters that leave its current
      uses unchanged, or a new widget is written. The developer makes this choice every
      time. The design guides it: the same design element with a variant is extended, a
      different element gets a new widget.
   3. A match that is used or extended and lives in another feature is first promoted to
      `presentation/_shared/` (Inside `presentation/_shared`) and renamed by its role when
      its name carries the old feature. A new widget leaves the match where it is.
   4. The extend-or-new choice, and every other feature that an edited or promoted widget
      touches, are recorded in `change-plan.md`, Files to touch, on the line of the
      widget's file, or, for a change without a change folder, in the review prompt and
      then in the pull request description.

   Checked in review.
6. **One public type per file.** A file that declares public classes, enums, mixins or
   typedefs declares the one named after the file (PascalCase of the file name); its other
   public types are only its sealed variants or enums its fields use. Extensions are exempt
   from the name rule. Every public type and extension name is unique in `lib/`. The one
   exception is `app/router/routes.dart`: go_router_builder needs the route tree in one file.
   Checked by `tool/check_naming.dart`.
7. **Interfaces by default.** A type that others implement (a port or a base class) is an
   `abstract interface class`: a contract with no code. An `abstract class` is used only where
   a library requires it (freezed classes, injectable `@module` classes, retrofit clients) or
   where the class holds code its subclasses share. `tool/check_architecture.dart` checks the
   folders of ports and base classes in `domain` (`repository/`, `_shared/base/`) and
   `data/_shared/base/`; the rest is checked in review.

## Terms

Each term has one meaning in these docs and in the code.

- **Layer**: `domain`, `data` or `presentation`.
- **Top-level folder**: a folder directly under `lib/`: the three layers, `shared`, `l10n` and
  `app`. Import rules are set per top-level folder.
- **Business area** (area): a part of the app's data, or an external system the app sends
  data to (`analytics`, `crash_reporting`), with one repository contract
  (`domain/repository/<area>_repository.dart`) and one `data/<area>/` folder. `spec/implementation/`
  also has files for cross-cutting parts that are not business areas (`network`, and
  `observability`, which also covers the `analytics` and `crash_reporting` areas).
- **Feature**: a user flow in `presentation/<feature>/`.
- **Port**: an `abstract interface class` that its consumer declares and another layer or
  area implements: repository contracts and `TokenProvider`.
- **Repository**: the port that gives access to one business area.
- **Base class**: an `abstract interface class` in `<layer>/_shared/base/` (`domain` or `data`)
  that other classes of its layer implement (`UseCase`, `StreamUseCase`, `ExpiringCache`). It
  is not a port: no other layer implements it.
- **Wrapper**: a generic type in `domain/_shared/wrapper/` that wraps values of any area
  (`Result<T>`, `Paginated<T>`).
- **Data source**: the one class that wraps one SDK, client or storage for one repository.
- **Use case**: one business action in `domain/use_case/<group>/`.
- **Use case group**: the folder of a use case, named after the business area of its result.
  It orders the domain and limits no caller.
- **DI module**: an injectable `@module` class (`<name>_module.dart`) that provides objects
  that cannot carry an annotation: SDK instances, Dio clients, values from the flavor config.
- **Component**: a shared piece of UI with its own Bloc or page (Inside
  `presentation/_shared`).
- **Design element**: a UI part of the design system (a button, a field, a tile, a state
  view, a dialog, a SnackBar), listed in [design/element.md](../design/element.md) with the
  one widget, function or component theme of `ThemeData` that builds it. A design element is
  not always a component: most are built by plain widgets.

## Folder structure

```
lib/
  main.dart                     # entry point: calls bootstrap()
  app/                          # composition root: app.dart, bootstrap.dart, locale resolution
    di/                         # @InjectableInit
      config_module/            # DI modules that read AppConfig
    router/                     # GoRouter, typed route tree, auth redirect, screen views
    config/                     # AppConfig, AppInfo, Flavor
      firebase/                 # generated by flutterfire
    link/                       # opens a web page with url_launcher, with fallbacks
    observability/              # error handlers, Talker and Bloc observers, crash report user id, usage data sync
    notification/               # FCM background handler, wiring of subscriptions and taps
    auth/                       # triggers of the Apple credential check
    app_check/                  # App Check activation from the flavor config
  shared/                       # cross-layer only
    logging/                    # Talker factory and helpers
    utils/                      # pure Dart extensions and helpers; Clock
  domain/                       # layout: Inside domain
  data/
    _shared/                    # base/, data_source/ (network/, hive/, prefs/)
    analytics/                  # one folder per business area; layout: Inside a data area
    auth/
    character/
    crash_reporting/
    favorite/
    settings/
    notification/
  presentation/
    _shared/                    # layout: Inside presentation/_shared
    auth/                       # sign in, sign up, reset password
    character_list/
    character_detail/
    favorite_list/              # favorites list, removal of a missing favorite
    profile/                    # guest or account view, sign out, delete account
    settings/
    home_shell/                 # bottom navigation: Characters, Profile, Settings
  l10n/
    arb/                        # app_en.arb (template), app_uk.arb
    gen/                        # generated AppLocalizations

test/                           # mirrors lib/ (code-style.md, Files and types); not every file has a test
tool/                           # code, spec, design and setup checkers with their shared src/, dependency age check, red-first check and their Dart lexer (CI), new project init script, review diff tool, design renderer
config/                         # non-secret runtime config per flavor
```

A folder without tracked files keeps a `.gitkeep`; remove it once the folder has a file.
The README draws this structure from `doc/image/structure.html`
([design.md](design.md), README images).

### Inside `domain`

`domain` is split by kind and has no area folders: an area exists in `domain` only as the name
of its repository contract and of its use case group. No other folder exists.

```
_shared/                 # what describes the data of no business area, by role
  base/<subject>/        # base classes: use_case/ (UseCase, StreamUseCase)
  wrapper/<subject>/     # generic wrappers: result/ (Result, Failure), pagination/ (Paginated)
entity/                  # freezed classes, no JSON: the entities of the business areas
repository/              # <area>_repository.dart: repository contracts
use_case/                # one group folder per business area, one use case per file
  <area>/                # analytics/, auth/, character/, crash_reporting/, favorite/, notification/, settings/
```

- **`_shared`** has two roles, each with one folder per subject: `base` (classes that other
  domain classes implement) and `wrapper` (generic types that wrap values of any area). Nothing
  in `_shared` belongs to an area: an area's entity goes to `entity/`, a use case to its group.
  `AuthFailureReason` stays in `failure.dart` as part of `Failure`.
- **A use case group** is the area of the use case's result: the area whose data it returns or
  changes. A use case that combines areas goes to the area of its result
  (`auth/delete_account_use_case.dart` also clears the favorites). Any Bloc may call a use case
  of any group.
- **A repository** reads, stores and returns the entities of its area, or sends data to the
  area's external system (an analytics event, an error). Each has its own area in `data`.
  Analytics events are an `AnalyticsEvent` sealed class that names what happened in business
  terms; the event names and parameters sent to Firebase are set only by
  `mapper/analytics_event_mapper.dart` in `data/analytics`.
- **An entity** belongs to the area whose data it describes, or, when only a use case builds
  it, to that use case's area; the name says which (`user_favorites.dart`).

### Inside a data area (`data/<area>/`)

One area, one repository. Only these files and folders exist (names:
[code-style.md](code-style.md), Files and types):

```
<area>_repository_impl.dart   # implements domain/repository/<area>_repository.dart
data_source/                  # data sources, their exceptions and DI modules, one of each per type
model/                        # DTOs only: freezed + json
mapper/                       # DTO or SDK type -> entity; entity -> SDK call arguments
```

- **Data source types**, a closed list: `api` (retrofit client), `hive`, `prefs`
  (`SharedPreferencesAsync`), `fcm` (`FirebaseMessaging`), `notif`
  (`flutter_local_notifications`), `firebase` (a Firebase SDK without a type of its own:
  `FirebaseAuth`, `FirebaseAnalytics`, `FirebaseCrashlytics`), `google` (`GoogleSignIn`),
  `apple` (Apple's AuthenticationServices, through the app's own platform channel on iOS). A
  new type is added here and to `_dataSourceTypes` in `tool/check_architecture.dart`.
- A repository reaches an SDK, a client or storage only through its data sources. A data
  source translates the SDK exceptions the repository must tell apart into its own exception,
  so the repository imports no SDK.
- The DI module of a type provides the SDK that the data source of that type wraps
  (`auth_firebase_module.dart`: `FirebaseAuth`). A port of `data/_shared` is implemented
  by the data source of the area that owns the SDK: `AuthFirebaseDataSource` implements
  `TokenProvider`, bound in `auth_firebase_module.dart`.

`data/_shared` has only two folders, by role like `domain/_shared`:

- `base/<subject>/`: base classes of the data layer, in a folder named after the classes that
  implement them (`base/data_source/expiring_cache.dart`).
- `data_source/`: what the data sources of all areas share, one folder per technology
  (`network/`, `hive/`, `prefs/`). It has no data source of its own, so the naming rules of an
  area's `data_source/` do not apply to it.

The checker enforces the two folder names and that `base/` declares no plain
`abstract class`; the layout of `data_source/` is checked in review.

### Inside a feature (`presentation/<feature>/`)

```
bloc/              # *_bloc.dart, *_event.dart, *_state.dart, and pure Dart code the Blocs use
page/              # *_page.dart (one per route)
widget/            # feature-private widgets
```

Pure Dart code in `bloc/` is input validators (`auth/bloc/auth_validator.dart`) and their
error enums, which the states carry and the widgets read (`auth/bloc/auth_field_error.dart`).

### Inside `presentation/_shared`

```
theme/                  # AppTheme light/dark (Material 3), AppColorExtension (extra color roles), page scroll padding (context.pagePadding)
  const/                # design tokens, mirroring doc/design/system/tokens.json: app_color.dart (AppColor), app_font.dart (AppFont), app_type_scale.dart (AppTypeScale), app_spacing.dart (AppSpacing), app_radius.dart (AppRadius), app_size.dart (AppSize)
l10n/                   # context.l10n extension, failure -> message mapping, appLocalizationsDelegates
component/<subject>/    # components, by what they do: favorite_toggle/
widget/<type>/          # plain widgets, by widget type: button/, dialog/, field/, image/, snack_bar/, state/, tile/
```

A folder is created with its first file.

- **Widget or component**: shared UI with a Bloc or a page of its own is a component, in
  `component/`; any other is a plain widget, in `widget/`. A plain widget that gets a Bloc
  or a page moves to `component/`.
- **A component** has two or more consumers (Principles). It has the layout of a feature
  (`bloc/`, `page/`, `widget/`) but no route: `app` builds the route of a shared page. Its
  Bloc is a factory (Dependency injection), so every place that shows the component gets
  its own instance. State that several features must see together never goes through a
  component: each Bloc follows the same domain repository stream, as the favorite toggle
  does. Shared UI state that belongs to no domain area is not decided yet: ask before
  choosing.
- A widget of an area that has no feature of its own and is shown only by `app` lives here too
  (the notification permission dialog in `widget/dialog/`), so removing the area does not
  touch the screen that shows it.

## Import rules

Enforced by `tool/check_architecture.dart` in CI. The code checkers
(`tool/check_architecture.dart`, `tool/check_naming.dart`, `tool/check_test_lint.dart`) read
Dart code apart from its strings and comments (`tool/dart_source.dart`): a string or a comment
neither hides a violation nor fakes one. A check that reads a string literal (the URI of an
import, a route path) takes it only where it starts in code.

### Between top-level folders

| Folder | May import | Must not import |
|---|---|---|
| `shared/` | allowed packages (External packages) | any layer, `app`, `l10n` |
| `domain/**` | `shared/`, `domain/**` (Inside domain, below), allowed packages | `data`, `presentation`, `app`, `l10n`, Flutter, `dart:ui`, `dart:io`, `dart:ffi`, `dart:isolate`, `dart:html` |
| `data/**` | `shared/`, from `domain` only its own contract, entities and wrappers (Inside data), `data/_shared`, its own packages | `presentation`, `app`, `l10n`, presentation packages, Flutter UI |
| `presentation/**` | `shared/`, from `domain` only use cases (Bloc files), entities and wrappers (Inside presentation), `presentation/_shared`, `l10n`, its own packages | `data`, `app`, data packages |
| `l10n/` | `flutter`, `flutter_localizations`, `material_ui` (the generated code of gen-l10n imports it), `intl` | everything else |
| `app/` | `shared/`, `presentation/**`, `l10n/`, any package; `domain/**` and `data/**` within the limits in the next column | `domain/repository/`, `domain/_shared/base/` (Inside domain, below); `data/**` outside `app/di/` and `app/bootstrap.dart` (`_appDataWiring` in `tool/check_architecture.dart`) |

`main.dart` counts as `app`. Files outside these folders are rejected.

### Libraries and code

- `data` uses only `flutter/foundation.dart` and `flutter/services.dart` from Flutter.
- Bloc files (`*_bloc.dart`, `*_state.dart`, `*_event.dart`) use only
  `flutter/foundation.dart` from Flutter and none of the design packages (`material_ui`,
  `cupertino_ui`), so they never see a `BuildContext`.
- Widgets import Material from `package:material_ui/material_ui.dart`, never from the
  deprecated `package:flutter/material.dart` ([tech-stack.md](tech-stack.md), Compatibility
  notes). `flutter analyze` reports the old import; `tool/check_architecture.dart` does not.
- `getIt`, `GetIt` and `GetItHelper` appear only in `app/`. The checker searches for the names,
  because `injectable.dart` re-exports `GetItHelper`.

### File locations

- `*_dto.dart` and `*_repository_impl.dart` live in `data`, `*_use_case.dart` in a group folder
  of `domain/use_case`, `*_bloc.dart` in `presentation`.
- No `use_case` folder under `presentation/`.
- `domain` has only the folders of Inside `domain`; a data area only the files and folders of
  Inside a data area. A use case group is an area with a contract in `domain/repository/`.

### Inside domain

| Folder | May import from `domain` |
|---|---|
| `_shared/base/` | `_shared/base/`, `_shared/wrapper/` |
| `_shared/wrapper/` | `_shared/wrapper/` |
| `entity/` | `entity/` |
| `repository/` | `entity/`, `_shared/wrapper/`; never another contract |
| `use_case/` | everything except another use case |

Who imports a part of `domain` from outside it:

- `_shared/wrapper/` and `entity/`: every layer.
- `_shared/base/`: only use cases.
- `repository/`: only use cases and the data area of each contract (Inside data). Generated
  DI code (`injection.config.dart`) is exempt.
- `use_case/`: only Bloc files and `app`.

Areas are combined only in use cases: a use case may use the contracts of any area, a contract
never imports another contract. Data that belongs to a user takes the user id in every
repository call, and a use case supplies the current user (`WatchFavoritesUseCase`,
[implementation/favorite.md](implementation/favorite.md)).

### Inside data

- `data/<area>` imports from `domain` only `repository/<area>_repository.dart`, `entity/` and
  `_shared/wrapper/`.
- A repository implementation imports no external package other than `injectable`, `talker`,
  `stream_transform`, `meta` and `collection`.
- Areas do not import each other: `data/character` never imports `data/auth`.
- Each data source and API client belongs to the repository of its area.

### Inside presentation

- A Bloc file imports from `domain` only `use_case/` (any group), `entity/` and
  `_shared/wrapper/`; every other `presentation` file only `entity/` and `_shared/wrapper/`.
- Features do not import each other. A screen that needs data from several areas stays one
  feature with several Blocs, each depending on its own use cases.

### Shared folders

- `<layer>/<x>` may import `<layer>/_shared` (`data`, `presentation`).
- `<layer>/_shared` never imports an area or a feature of its layer.
- Inside `presentation/_shared`, all subfolders may import each other: the checker treats
  `_shared` as one area.

### Reserved names

`shared` and `_shared` cannot be area or feature names.

### External packages

- **Allow list** for `shared`, `domain` and `l10n` (`_allowedPackages` in
  `tool/check_architecture.dart`). `shared`: `injectable`, `talker`, `meta`, `collection`.
  `domain`: `freezed_annotation`, `meta`, `collection`, `stream_transform`, and from
  `injectable` only `package:injectable/injectable.dart`.
- **Package ownership** for `data` and `presentation`: each package belongs to one of them,
  and the other layer must not import it.
  - The layer that imports a package first owns it; a new package needs no checker change.
  - A package imported by both layers fails unless it is in `_sharedPackages`: `flutter`,
    `freezed_annotation`, `injectable`, `stream_transform`, `meta`, `collection`.
  - `_knownOwners` fixes the owner in advance, so a first import in the wrong layer fails too.
    Data: `dio`, `http`, `retrofit`, `hive_ce`, `hive_ce_flutter`, `shared_preferences`,
    `sqflite`, `drift`, `firebase_*`, `google_sign_in*`. Presentation: `flutter_bloc`, `bloc`,
    `bloc_concurrency`, `material_ui`, `cupertino_ui`.

Deciding the layer of a new package:

1. It reaches the network, storage, a platform SDK or Firebase: `data` (add it to
   `_knownOwners` if it is widely known).
2. It draws UI or holds UI state: `presentation`.
3. Both layers really need it (annotations, pure utilities): `_sharedPackages`. Keep this list
   short: every entry links the layers.
4. Only `app` uses it (startup, links, app info): no change.

## Data flow

```
Page -> Bloc -> UseCase -> Repository (domain, abstract)
                                ^
               RepositoryImpl (data) -> <area>_api_data_source (retrofit)
                                     -> <area>_hive_data_source, <area>_prefs_data_source, …
```

- A Bloc calls only use cases, also when a use case only passes the call to a repository
  (`SignOutUseCase`).
- `app` calls use cases for business actions, error reporting included (Logging and errors);
  where it may reach `data`: Import rules, Between top-level folders.
- A use case holds the logic: combining repositories, business rules and validation, analytics
  events. The format of form input (empty, email format, length, matching fields) is validated
  in the Bloc.

## Use cases

- One use case per file in its group folder, with one public method, `call`.
- Every use case implements one base class from `_shared/base/use_case/`: `UseCase<T, P>`
  (`Future<Result<T>> call(P params)`, never throws) or `StreamUseCase<T, P>`
  (`Stream<T> call(P params)`).
- `P` is always a record, also for one parameter (`({int id})`); without parameters it is
  `()`. A call reads `getCharacterDetail((id: 5))`, `watchFavorites(())`.
- A use case never imports another use case.
- **Analytics events are sent only from use cases.** A use case sends the event of the business
  outcome it produces (`AnalyticsEvent.signedIn()` in `SignInUseCase`); a fact only the UI
  knows is sent by a `Track<Event>UseCase` that the Bloc calls at the right moment (after the
  debounce, not on a retry: `TrackSearchUseCase`, CHR-17).

## Result and failure

`Result` and `Failure` live in `domain/_shared/wrapper/result`. `Result<T>` is a sealed class
with two variants: `Ok(value)` and `Err(failure)`.

`Failure` is a sealed hierarchy: `NetworkFailure`, `ServerFailure(statusCode)`,
`NotFoundFailure`, `CacheFailure`, `AuthFailure` (with an `AuthFailureReason` enum),
`UnexpectedFailure`.

- Every repository contract returns `Result<T>` or `Stream<T>`; repositories and use cases
  never throw.
- Exceptions become a `Failure` only in `data`: by `safeCall()` in
  `data/_shared/data_source/network` for network calls, and by the repository's own guard for
  its other sources. A data source translates the SDK exceptions the repository must tell
  apart into its own exception type (`AuthFirebaseException` with its `Failure`).
- Each error is logged once, where it is converted, and never swallowed silently.
- The analytics and crash reporting repositories return `Result<void>`: a failure is logged
  once in the repository and becomes `UnexpectedFailure`. A use case whose only action is that
  call (`TrackSearchUseCase`, `RecordErrorUseCase`) returns the repository's result; a use
  case that sends an event after another action (`SignInUseCase`) ignores it, so analytics
  never fails that action.
- A failure becomes a user message only in `presentation/_shared/l10n`.

## Entities and DTOs

| | Location | Tools | JSON |
|---|---|---|---|
| Entity | `domain/entity` | freezed | No |
| DTO | `data/<area>/model` | freezed + json_serializable | Yes |
| Mapper | `data/<area>/mapper` | extension `toEntity()` / `fromEntity()`, or `to<Sdk>()` (`toFirebase()`) | — |

freezed 4: classes are `sealed` or `abstract`; constructor parameters have no `final`.

## Paginated data

`Paginated<T>` in `domain/_shared/wrapper/pagination`: `items`, `page`, `hasMore`. Pagination
details of a specific API stay in `data`.

## Dependency injection

- Registration with annotations next to each class: repositories
  `@LazySingleton(as: XRepository)`, use cases and Blocs `@injectable` (factory).
- Blocs are created in the route builders in `app/router/routes.dart` with
  `BlocProvider(create: (_) => getIt<XBloc>())`.
- Global singletons: `AuthBloc`, `SettingsBloc` (`@lazySingleton`). `app` provides
  `SettingsBloc` above `MaterialApp` and passes `AuthBloc` to the router, its only reader.
  Other features depend on use cases instead.
- Classes receive dependencies through their constructors.
- Objects that cannot carry an annotation come from DI modules, next to the code that owns
  them. **In `data`, one module per SDK:** it provides the objects of one SDK and binds ports to
  the class that wraps it (`TokenProvider` in `auth_firebase_module.dart`):
  - `shared/logging/logging_module.dart`: Talker;
  - `data/_shared/data_source/hive/hive_module.dart`: Hive;
    `data/_shared/data_source/prefs/prefs_module.dart`: `SharedPreferencesAsync`;
  - `data/<area>/data_source/<area>_<type>_module.dart`: an SDK that one area uses
    (`FirebaseAuth` and `GoogleSignIn` in `data/auth`; `FirebaseMessaging` and the local
    notifications plugin in `data/notification`, one module each; `FirebaseAnalytics` in
    `data/analytics`; `FirebaseCrashlytics` in `data/crash_reporting`);
  - `app/di/config_module/`: everything that needs the flavor config (Dio clients, the
    character cache TTL, the usage data default).
- `getIt.init` receives the flavor name as the environment. No registration uses
  `@Environment` yet; add it when a class differs per flavor.

## State management

"Bloc" is the class, "flutter_bloc" the library.

- Every state holder in `presentation` is a `Bloc`; `Cubit` is not used. The one exception
  is view state of one widget that no other widget and no Bloc reads (a text controller,
  whether a password is shown): it lives in that widget's `State`. State that a Bloc event,
  a loading or error display, or another widget depends on stays in the Bloc.
- Events are a sealed class per Bloc with `final` subclasses and `const` constructors, without
  freezed. Events carry data only, never callbacks. Tests match an event with
  `isA<E>().having(...)`.
- An event that carries a secret overrides `toString()` to show the other fields only
  ([security.md](security.md), Logs and reports).
- States are freezed sealed classes or a single freezed class with a status enum.
- The state changes only through events: a Bloc has no public members besides its
  constructor, `close()` and constants (`CharacterListBloc.searchDebounce`, read by tests).
- **Every `on<E>` passes `transformer:`**, also for synchronous handlers (`bloc_concurrency`):
  - `droppable()`: a repeat is ignored while one runs (submit, toggle, sign-out);
  - `sequential()`: every event runs, in order (saving settings);
  - `restartable()`: the newest event cancels the running one (loading, subscriptions);
  - `concurrent()`: only with a comment saying why overlapping runs are safe;
  - a custom transformer (debounce for search) is defined next to its Bloc and moves to
    `presentation/_shared` on second use.
- **Events that conflict across types** (they change the same part of the state and can
  overlap) go through one handler for their sealed group with one transformer
  (`ProfileAction`, `SettingsEvent`). When that does not fit, the handler keeps a generation
  counter in the state and drops a result whose counter is no longer current
  (`CharacterListBloc`, CHR-5).
- **External streams** are followed with `emit.forEach` or `emit.onEach` in a `restartable()`
  handler, never with `listen` or a `StreamSubscription`. A Bloc whose stream needs no argument
  adds its start event in its constructor (`AuthBloc`); otherwise its creator adds it
  (`FavoriteToggleStarted(characterId)` in the route builder).
- A handler cancelled by its transformer or by `close()` emits nothing more, so handlers need
  no `isClosed` checks.
- Checked by `tool/check_architecture.dart` in all of `lib/`: no `Cubit` class and no
  `*_cubit.dart` file, a `transformer:` on every `on<E>`, no `listen` or `StreamSubscription`
  in `*_bloc.dart` (how it reads code: Import rules). The rest is checked in review.

## Routing

go_router with go_router_builder. Route map and redirects:
[behavior/navigation.md](behavior/navigation.md).

- **Features never navigate by themselves.** A page receives navigation callbacks in its
  constructor (`onCharacterSelected(int id)`), and its route builder in
  `app/router/routes.dart` implements them with typed routes
  (`CharacterDetailRoute(id: id).go(context)`). Features stay free of `app` and of each other.
- Routes and navigation callbacks take ids, never domain objects.
- A page that shows a widget with its own Bloc (the favorite toggle on each tile) takes a
  builder in its constructor, and an optional builder for an action from another feature; the
  route builder implements it with `BlocProvider(create: (_) => getIt<...>())`.
- `AuthBloc` is read by the top-level redirect on each navigation, only to keep signed-in
  users off the auth routes. The router has no `refreshListenable`: auth changes do not
  navigate; the Profile page follows them through `ProfileBloc`.
- A route builder that must react to a Bloc state once (the notification permission after the
  first loaded character, NTF-1) wraps the page in a small widget with a `BlocListener`.
- Screen views are sent by `ScreenViewObserver` in `app/router` through
  `TrackScreenViewUseCase`, with route names
  ([implementation/observability.md](implementation/observability.md), Screen views; what a name may carry:
  [security.md](security.md), Personal data).

## Networking

- Two Dio clients, created in `data/_shared/data_source/network`: `publicDio` for third-party
  public APIs, without `AuthInterceptor`, and `backendDio` for the app's own backend, with
  `AuthInterceptor`. Where the token may go and what the logs may hold:
  [security.md](security.md), Tokens; Logs and reports.
- Both have connect and receive timeouts (`dio_factory.dart`); a timeout becomes
  `NetworkFailure`. A slow request overrides them through its own `Options`.
- A 401 from the own backend refreshes the token once and retries; a second 401 signs the
  user out.
- Only GET and HEAD are retried, only for transient errors, with a short bounded backoff.
- **One remote call, one place** (retrofit methods and Firebase calls). Before adding one,
  search the data sources in `data/*/data_source/` for a call that fetches or sends the same
  data. If there is one, a use case reaches it through its area's repository (add a repository
  method if none exposes it); never copy the call into another area. A new call goes into the
  data source of the area that owns the data; a new data source is created only for an area
  that has none of that type. Checked in review.
- `TokenProvider` is a port in `data/_shared/data_source/network`; `AuthFirebaseDataSource`
  implements it with Firebase Auth.
- Interceptor steps, retried statuses, numbers and chain order:
  [implementation/network.md](implementation/network.md).

## Local storage

| Data | Kind | Storage | Why |
|---|---|---|---|
| Settings (theme, locale, usage data sharing) | Settings | `SharedPreferencesAsync` | Few scalar values, needed at startup |
| Notification permission flag (`notification.permission_requested`) | Settings | `SharedPreferencesAsync` | One boolean |
| Characters (API responses) | Cache | hive_ce `LazyBox`, JSON strings ([implementation/character.md](implementation/character.md)) | Many records, TTL, keyed by request |
| Favorites | User data | hive_ce `LazyBox` per user, JSON strings ([implementation/favorite.md](implementation/favorite.md)) | Persistent snapshots of characters, separated by user |

- Each storage is wrapped by a data source of its type (`<area>_hive_data_source.dart`,
  `<area>_prefs_data_source.dart`); nothing outside `data` knows about Hive or
  SharedPreferences.
- Hive values are JSON **strings** (`jsonEncode` of a DTO's `toJson()`), never maps, with no
  type adapters and no `hive_ce_generator`.
- Every stored value is wrapped in an envelope DTO with `schemaVersion` (`CachedRecordDto<T>`,
  `FavoriteRecordDto`); the data source checks `schemaVersion` on the decoded map before
  `fromJson`.
- Hive lower-cases box names, so a case-sensitive part of a name (a user id) is stored in hex.
- What may be stored, and encryption: [security.md](security.md), Local storage.

### Cache or user data

Every Hive store is one of two kinds. Decide before writing the data source: **if this data is
lost, can it be fetched again?** Yes: a cache. No: user data. When unsure: user data.

| | Cache (example: characters) | User data (example: favorites) |
|---|---|---|
| Origin | A copy of server data | Created by the user; no other copy |
| Marker in code | Data source `implements ExpiringCache` | Doc comment "User data"; never `ExpiringCache` |
| Box | Its own, named `<area>_cache` | Its own; never shared with a cache |
| Storage failure | Logged; the record counts as missing | Reaches the caller |
| Automatic deletion | Yes: records older than the cache's `maxAge` (set in its implementation file), with another `schemaVersion` or unreadable, after startup | **Never** |
| Who deletes | The app | Only a user action (remove a favorite, delete the account) |
| DTO change | Bump `schemaVersion`; old records are ignored, then evicted | Stay backward compatible (`@JsonKey(defaultValue: ...)`) or ship a migration; an unreadable record is skipped, logged and kept |

- Every cache is listed in `_evictExpiredCaches` in `app/bootstrap.dart`, which runs
  `evictExpired()` after the first frame. `tool/check_architecture.dart` rejects a class in `data`
  that implements `ExpiringCache` and is missing from that list. Freshness is a separate,
  much shorter TTL in the repository; `maxAge` only limits how long stale data can still be
  shown offline.
- User data of a signed-in user is deleted with the account: add its cleanup to
  `DeleteAccountUseCase` ([implementation/profile.md](implementation/profile.md)).

## Time

- The current time comes only from `Clock.now()`, in UTC. Tests create
  `Clock.from(() => time)`.
- Times are stored and sent in UTC: `build.yaml` sets json_serializable's `date_time_utc`, so
  every `DateTime` in a DTO, also inside a collection, is written with a `Z` suffix. Local
  time is only for display, in `presentation`.
- Checked by `tool/check_architecture.dart`: no `DateTime.now` or `DateTime.timestamp` outside
  `Clock` (how it reads code: Import rules).

## Logging and errors

- One `Talker` instance from `shared/logging`, registered in DI.
- Crash reporting and analytics sit behind `CrashReportingRepository` and
  `AnalyticsRepository`; `FirebaseCrashlytics` and `FirebaseAnalytics` are used only by the
  data sources of `data/crash_reporting` and `data/analytics`, so tests never reach them.
- Errors reach crash reporting through `RecordErrorUseCase`, which the error handlers and the
  Talker observer in `app` call; each error is reported once.
- What logs, crash reports and analytics may hold, and when usage data is collected:
  [security.md](security.md), Logs and reports; Personal data; Usage data consent.
- Error handlers, observers and how collection is switched:
  [implementation/observability.md](implementation/observability.md).

## Localization

- gen-l10n with ARB files in `lib/l10n/arb` and generated code in `lib/l10n/gen` (not a
  synthetic package).
- `domain` and `data` never produce user-facing text.

## Testing

| Layer | What to test | Tools |
|---|---|---|
| domain | every use case that sends an analytics event, every other use case that does more than pass its parameters to one repository method and return its result (one that only does that is covered by the Bloc and app tests that build it), entity logic | `test`, mocktail, fakes of repositories |
| data | repositories (mapping, caching, failures), mappers, interceptors, the code data sources add to their SDK (exception translation, mapping, platform checks; a member that only returns an SDK call or stream needs no test), reading stored records of the current format | mocktail, Dio mock adapter |
| presentation | Blocs: each state transition and the concurrency policy of each handler (a repeated event while one runs, or two events in quick succession); widget tests for critical flows (sign-in validation, list states) | bloc_test, `flutter_test` widget tests |

- Timers, debounces and delays run on fake time: `fakeAsync` in unit and Bloc tests,
  `tester.pump(duration)` in widget tests. A test never waits in real time.

- A Bloc test builds the real use cases over mocked or fake repositories, so it
  also checks what the use case sends. A requirement about an analytics event has a use case
  test that the event is sent and a Bloc test that it is sent only when the requirement says
  so.
- Mocks are created with mocktail; `registerFallbackValue` lives in shared helpers under
  `test/helper/`.
- Firebase is never called in tests; it sits behind repositories and ports.
- Each screen's page test calls `testAccessibility` (`test/helper/accessibility.dart`), which
  checks ACC-1 to ACC-4 ([behavior/accessibility.md](behavior/accessibility.md)) in the
  screen's main state, ACC-4 once per supported locale. `tool/check_test_lint.dart` checks that
  every `*_page.dart` in `lib/presentation/` has its page test at the mirrored path and that
  it calls `testAccessibility` (how it reads code: Import rules).
- Test names carry scenario IDs ([doc/workflow.md](../workflow.md), Requirements); test file
  paths: [code-style.md](code-style.md), Files and types. A new test named by a scenario ID
  fails before its code exists ([doc/workflow.md](../workflow.md), Changes, red first).
- Every `test` and `testWidgets` asserts: it calls `expect`, `expectLater`, a verify
  function of mocktail or a helper whose name starts with `expect` or `_expect`; every
  `blocTest` passes `expect:`, `verify:` or `errors:`. No `skip:` on a `test`, `testWidgets`
  or `group` (the `skip:` of `blocTest` skips states) and no `// ignore` comment: a test
  that cannot pass is fixed, or removed with a record ([doc/workflow.md](../workflow.md),
  Changes).
  `tool/check_test_lint.dart` checks it in `test/`.

### Repository tools

Tests of `tool/`, with `flutter_test`, cover:

- the architecture, naming and test lint checkers: every rule, with code in strings and
  comments, and their shared `tool/src/project.dart`;
- the spec linter: every rule (format through coverage and manual; devices: each
  platform setting against the Devices table, read from a temp folder too; pin: only with
  a reader of `.fvmrc`, a missing `.fvmrc`, one that is not JSON or names no version, a
  channel or a range, every key outside the allowed ones, the allowed FVM settings, a
  version that differs from the Verified toolchain table, a table without its section or
  Flutter row, and no comparison without `tech-stack.md`, with `.fvmrc` read from a temp
  folder too), and its `--base` runs on a temp git repository, test counts and the tests
  commit included, also across a deleted change folder;
- the Devices table reader shared by the spec linter and the design checker
  (`tool/src/devices.dart`): every format error and the section's end;
- the Verified toolchain reader shared by the spec linter and the setup checker
  (`tool/src/toolchain.dart`): the heading with or without a number, the first Flutter and
  Dart rows and the section's end;
- the setup checker: every warning, the toolchain one with SDK version files and the
  stray `.claude` one with folders on a temp folder;
- the design checker: every rule, a token changed on either side of each family, color
  aliases and theme fallback, record fields, comments in the token classes, literal values
  in strings and comments, imports in strings and comments, `Design:` items that are not
  mockup sources and their order against the canvas (a `canvas.json` that is not JSON
  left to the render rule), the devices of a `Design:` line (one not declared, a missing
  state or orientation, the order), each changed or missing input or image of a device
  folder's render record and of the README images' (the showcase and the pages), a file
  that does not belong in `doc/design/screen/`, an area folder, a device folder or its
  `canvas/`, a device folder not declared, a mockup in an orientation its device has no
  mockups for, a canvas off the template, a missing cover and its links, and its exit
  codes on a temp folder, the Devices table of `product.md` included;
- the design files shared by the renderer and the design checker
  (`tool/src/design_files.dart`): the fingerprint against FNV-1a test vectors, the token
  stylesheet with aliases and themes, the CSS variables it reads, the render record, the
  mockup names with their modifiers, and the canvas template's order, positions and notes,
  a dark artboard without its light pair included;
- the dependency age check: the lock file and pubspec readers, the pub.dev answer, the
  fetcher against a local `HttpServer` (its header, a failed answer, a closed connection,
  its timeout, an answer of another shape, a URL that is not http), every rule with a fake
  fetcher (age and its day boundary, a version not listed or retracted, a source other
  than pub.dev, the `Dependency-age:` record, no base, a base without a lock file), the
  suggestions in semver order, and its exit codes and arguments on a temp git repository;
- the Dart lexer: raw strings, triple quotes, interpolations with nested quotes, line and
  block comments;
- the red-first tool: the list on a temp git repository, a moved test file included, and the
  check on reporter output;
- the init script: renames on fixtures and argument validation;
- the review diff tool: arguments, the never-read matcher (the policy's patterns, every glob
  form and near misses) and output on a temp git repository with a secret fixture;
- the design renderer: the canvas index, the showcase file, fonts, package root, icon code
  points and PNG size it reads, the browser it finds, the pages it builds (a mockup, a
  sheet with its size, its area and device, and each dark tile under its light one, the
  showcase with escaped texts, a README page with its size; the Content Security Policy
  included) and everything it rejects, the process timeout on fake time, and its runs on a
  temp folder with a fake browser and cwebp: the import of a canvas into `canvas/` (the
  cover and its place in the order, names, removed mockups, the layout, design system
  copies that differ), the sheet from the repository, the render record, `--mockup` into
  `build/design/`, `--images`, `--all` over every device folder, `--tokens`, failures and
  arguments.

## Adding a feature

The order of work; each step points to its rule.

1. Change workflow: [doc/workflow.md](../workflow.md), Changes.
2. Remote call: Networking, One remote call, one place.
3. New area: Inside `domain`, Inside a data area.
4. Feature folder: Inside a feature.
5. Design: the mockups of every new screen and dialog and their `Design:` lines
   ([design.md](design.md), Design and code in step); every widget through the reuse
   procedure (Principles).
6. Use cases and analytics: Use cases.
7. Local data: Local storage, Cache or user data.
8. Personal data, tokens and secrets: [security.md](security.md).
9. New package: External packages.
10. Routes: Routing.
11. Strings: both ARB files (Localization).
12. Tests: Testing.
13. Implementation details: `spec/implementation/<area>.md`.
14. [doc/workflow.md](../workflow.md), Verification, then the review.
