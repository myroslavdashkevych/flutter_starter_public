// Enforces the naming rules of doc/spec/code-style.md, Naming, and of
// doc/spec/architecture.md, Principles, One public type per file:
// - singular names (_pluralNames): no folder in lib/ or test/ with a name that
//   ends in "s", singular area names, no folder or file named with the plural
//   of an area, and route paths named after their screens;
// - ARB keys: every key of app_en.arb starts with its owner (checkArbKeys);
// - one public type per file, and unique public type names in lib/.
// It reads Dart code without its strings and comments (tool/dart_source.dart).
// Every violation names the rule; add new rules here with a unit test.
//
// Usage: fvm dart run tool/check_naming.dart
import 'dart:convert';
import 'dart:io';

import 'dart_source.dart';
import 'src/project.dart';

/// Every folder and file name is singular (doc/spec/code-style.md, Singular
/// names). The names that end in "s" and are allowed: plural by convention
/// (`settings`, `utils`, `prefs`) and an uncountable noun (`analytics`). A name
/// of a collection (`UserFavorites`) may be plural when the plural does not
/// start the name; it needs no entry, because only a name that starts with the
/// plural of an area is flagged. `settings` is the one area that stays plural.
const _namingDocs = 'doc/spec/code-style.md, Singular names';
const _pluralNames = {'settings', 'utils', 'prefs', 'analytics'};

/// A static route path segment is its screen name in kebab-case: the routes
/// name their screens through `_ScreenNames` in `app/router/routes.dart`.
final _namedRoute = RegExp(
  r"path:\s*'([^']*)',\s*name:\s*_ScreenNames\._?(\w+)",
);

/// Every ARB key starts with the screen, feature or area that shows its text,
/// or with one of the owners every project has.
const _arbDocs = 'doc/spec/code-style.md, ARB keys';
const _arbPath = 'lib/l10n/arb/app_en.arb';
const _fixedArbOwners = {'app', 'common', 'failure', 'nav'};
final _upperCase = RegExp('[A-Z]');

/// One public type per file (doc/spec/architecture.md, Principles).
const _typesDocs = 'doc/spec/architecture.md, Principles';
const _typesExempt = {routesPath};
final _typeDeclaration = RegExp(
  r'^[ \t]*(?:(?:abstract|sealed|final|base|interface)\s+)*'
  r'(class|enum|mixin|typedef|extension)\s+([A-Za-z_]\w*)',
  multiLine: true,
);

/// Checks one file with the given [content]: one public type per file.
List<Violation> checkFile(String path, String content) =>
    isGenerated(path) ? const [] : _checkTypes(path, content);

/// Checks [files] (path to content) as one project: every file on its own,
/// then the names across files.
List<Violation> checkFiles(Map<String, String> files) {
  final violations = [
    for (final MapEntry(key: path, value: content) in files.entries)
      ...checkFile(path, content),
    ..._checkUniqueTypes(files),
    ...checkFolderNames(files.keys),
    ..._checkSingularNames(files.keys),
    ..._checkRoutePaths(files[routesPath]),
  ];
  return violations..sort(
    (a, b) =>
        a.path == b.path ? a.line.compareTo(b.line) : a.path.compareTo(b.path),
  );
}

/// Every folder under lib/ and test/ has a singular name: a folder name that
/// ends in "s" must be in [_pluralNames]. Reports each such folder once.
List<Violation> checkFolderNames(Iterable<String> paths) {
  final folders = <String>{};
  for (final path in paths) {
    final segments = path.split('/');
    for (var i = 0; i < segments.length - 1; i++) {
      final name = segments[i];
      if (name.endsWith('s') && !_pluralNames.contains(name)) {
        folders.add(segments.sublist(0, i + 1).join('/'));
      }
    }
  }
  return [
    for (final folder in folders.toList()..sort())
      Violation(
        folder,
        1,
        '${folder.split('/').last} is plural: every folder name is singular; '
        'only ${_pluralNames.join(', ')} may end in "s" ($_namingDocs)',
      ),
  ];
}

/// Returns a violation for each key of the template ARB file [arb] that does
/// not start with an owner: a screen name of `_ScreenNames`, a feature folder
/// or an area of [files] (path to content) in camelCase, or one of
/// [_fixedArbOwners]. The owner ends at a word boundary: the key ends there or
/// goes on with an upper-case letter. Keys that start with `@` are metadata.
List<Violation> checkArbKeys(String? arb, Map<String, String> files) {
  if (arb == null) return const [];
  final decoded = _decodeJson(arb);
  if (decoded is! Map<String, Object?>) {
    return const [
      Violation(
        _arbPath,
        1,
        'app_en.arb is not a JSON object, so its keys cannot be checked '
        '($_arbDocs)',
      ),
    ];
  }
  final owners = {
    ..._fixedArbOwners,
    ...screenNames(files[routesPath] ?? '').keys,
    for (final path in files.keys)
      if (path.split('/') case ['lib', 'presentation', final feature, _, ...]
          when feature != '_shared')
        _camelCase(feature),
    for (final area in areaNames(files.keys)) _camelCase(area),
  };
  bool isOwned(String key) => owners.any(
    (owner) =>
        key == owner ||
        (key.startsWith(owner) && _upperCase.hasMatch(key[owner.length])),
  );
  return [
    for (final key in decoded.keys)
      if (!key.startsWith('@') && !isOwned(key))
        Violation(
          _arbPath,
          _lineOf(arb, RegExp('"${RegExp.escape(key)}"\\s*:')),
          'ARB key $key does not start with the screen, feature or area that '
          'shows it, or with ${_fixedArbOwners.join(', ')} ($_arbDocs)',
        ),
  ];
}

/// Checks the Dart files under `lib/` of [root], `app_en.arb` and the folder
/// names under `test/`.
List<Violation> checkProject(Directory root) {
  final libFiles = readLibFiles(root);
  final arbFile = File('${root.path}/$_arbPath');
  return [
    ...checkFiles(libFiles),
    ...checkArbKeys(
      arbFile.existsSync() ? arbFile.readAsStringSync() : null,
      libFiles,
    ),
    ...checkFolderNames(listTestPaths(root)),
  ];
}

/// Writes the report for [root] to [out] and returns the exit code.
int run(Directory root, StringSink out) =>
    report(checkProject(root), 'naming', out);

void main() {
  exitCode = run(Directory.current, stdout);
}

Object? _decodeJson(String content) {
  try {
    return jsonDecode(content);
  } on FormatException {
    return null;
  }
}

/// The line of the first match of [pattern] in [content], or 1 without one.
int _lineOf(String content, RegExp pattern) {
  final match = pattern.firstMatch(content);
  return match == null ? 1 : lineOf(content, match.start);
}

String _camelCase(String snake) {
  final parts = snake.split('_');
  return [
    parts.first,
    for (final part in parts.skip(1))
      if (part.isNotEmpty) part[0].toUpperCase() + part.substring(1),
  ].join();
}

/// An area name is singular unless it is in [_pluralNames], and no folder
/// or file in lib/ starts with the plural of an area: a name formed from an
/// area uses it in the singular. A plural later in a name (`user_favorites`,
/// `watch_favorites_use_case`) names a collection and passes.
List<Violation> _checkSingularNames(Iterable<String> paths) {
  final areas = areaNames(paths);
  final areaOfPlural = {
    for (final area in areas)
      if (!_pluralNames.contains(area)) '${area}s': area,
  };
  final violations = [
    for (final area in areas)
      if (area.endsWith('s') && !_pluralNames.contains(area))
        Violation(
          '$repositoriesDir$area$contractSuffix',
          1,
          'area $area is plural: an area name is singular unless it is '
              'listed in _pluralNames ($_namingDocs)',
        ),
  ];
  for (final path in paths) {
    final segments = libSegments(path);
    if (segments == null || isGenerated(path)) continue;
    for (final segment in segments) {
      final name = segment.endsWith('.dart')
          ? segment.substring(0, segment.length - '.dart'.length)
          : segment;
      final area = areaOfPlural.entries
          .where(
            (entry) => name == entry.key || name.startsWith('${entry.key}_'),
          )
          .firstOrNull
          ?.value;
      if (area == null) continue;
      violations.add(
        Violation(
          path,
          1,
          '$segment starts with the plural of area $area: a name formed '
          'from an area uses it in the singular ($_namingDocs)',
        ),
      );
      break;
    }
  }
  return violations;
}

/// Each route in `app/router/routes.dart` whose path ends in a static segment
/// uses its screen name in kebab-case there (`/sign-in` for `sign_in`).
/// Parameter segments (`:id`) are skipped.
List<Violation> _checkRoutePaths(String? content) {
  if (content == null) return const [];
  final names = screenNames(content);
  final source = DartSource(content);
  final routes = codeMatches(source, _namedRoute).toList();
  final violations = <Violation>[];
  for (final match in routes) {
    final segment = match[1]!.split('/').last;
    if (segment.isEmpty || segment.startsWith(':')) continue;
    final screen = names[match[2]] ?? match[2]!;
    final expected = screen.replaceAll('_', '-');
    if (segment == expected) continue;
    violations.add(
      Violation(
        routesPath,
        lineOf(content, match.start),
        'route path segment $segment is not its screen name $screen in '
        'kebab-case ($expected) ($_namingDocs)',
      ),
    );
  }
  // A route tree the pattern no longer reads would pass silently.
  if (source.masked.contains('TypedGoRoute<') && routes.isEmpty) {
    violations.add(
      const Violation(
        routesPath,
        1,
        "no route reads as path: '...', name: _ScreenNames._x, so route "
        'paths cannot be checked against their screen names ($_namingDocs)',
      ),
    );
  }
  return violations;
}

/// A file with public types declares the one named after it; its other
/// public types are its sealed variants (directly or through one another) or
/// enums. Extensions are exempt from the name rule.
List<Violation> _checkTypes(String path, String content) {
  if (_typesExempt.contains(path)) return const [];
  final declarations = _publicDeclarations(content);
  final types = [
    for (final declaration in declarations)
      if (declaration.kind != 'extension') declaration,
  ];
  if (types.isEmpty) return const [];

  final expected = pascalCase(sourceName(path.split('/').last));
  final main = types.where((type) => type.name == expected).firstOrNull;
  if (main == null) {
    return [
      Violation(
        path,
        types.first.line,
        'a file with public types declares the one named after it, '
        '$expected ($_typesDocs)',
      ),
    ];
  }
  final allowed = {expected};
  final pending = [
    for (final type in types)
      if (type.name != expected && type.kind != 'enum') type,
  ];
  var changed = true;
  while (changed) {
    changed = false;
    for (final type in [...pending]) {
      final supertype = RegExp(r'\b(?:extends|implements)\s+([^{;]*)')
          .firstMatch(type.header)
          ?.group(1);
      final names = RegExp(r'\b[A-Z]\w*').allMatches(supertype ?? '');
      if (names.any((name) => allowed.contains(name[0]))) {
        allowed.add(type.name);
        pending.remove(type);
        changed = true;
      }
    }
  }
  return [
    for (final type in pending)
      Violation(
        path,
        type.line,
        '${type.name} is a second public type in a file of $expected: only its '
        'sealed variants and enums may join it ($_typesDocs)',
      ),
  ];
}

/// Every public type and extension name is unique in lib/.
List<Violation> _checkUniqueTypes(Map<String, String> files) {
  final byName = <String, List<({String path, int line})>>{};
  for (final MapEntry(key: path, value: content) in files.entries) {
    if (isGenerated(path) || _typesExempt.contains(path)) continue;
    for (final declaration in _publicDeclarations(content)) {
      (byName[declaration.name] ??= []).add((
        path: path,
        line: declaration.line,
      ));
    }
  }
  return [
    for (final MapEntry(key: name, value: places) in byName.entries)
      if (places.length > 1)
        for (final place in places)
          Violation(
            place.path,
            place.line,
            '$name is declared in ${places.length} files: every public type '
            'and extension name is unique in lib/ ($_typesDocs)',
          ),
  ];
}

List<({String kind, String name, String header, int line})> _publicDeclarations(
  String content,
) {
  final code = DartSource(content).masked;
  return [
    for (final match in _typeDeclaration.allMatches(code))
      if (!match[2]!.startsWith('_') && match[2] != 'on')
        (
          kind: match[1]!,
          name: match[2]!,
          header: code.substring(match.start, _headerEnd(code, match.end)),
          line: lineOf(code, match.start),
        ),
  ];
}

int _headerEnd(String code, int start) {
  final brace = code.indexOf('{', start);
  final semicolon = code.indexOf(';', start);
  final ends = [brace, semicolon].where((index) => index >= 0);
  return ends.isEmpty ? code.length : ends.reduce((a, b) => a < b ? a : b);
}
