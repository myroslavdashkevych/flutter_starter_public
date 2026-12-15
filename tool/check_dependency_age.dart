// Checks where the packages in pubspec.lock come from and their release age
// (doc/spec/security.md, Dependencies and CI). One rule:
// - age (only with --base): every package version in pubspec.lock, direct or
//   transitive, that the lock file of the base revision does not hold from
//   the same source, commit and folder comes from pub.dev, is listed there,
//   is not retracted and was published at least [_minAge] before the run,
//   unless a `Dependency-age:` trailer of a commit since the base names it as
//   `<name> <version>: <reason>`. SDK packages are skipped. Without a base,
//   nothing is new; a base without a lock file makes every version new.
// With --suggest, it prints for each direct dependency from pub.dev whose
// constraint in pubspec.yaml is not `any` the newest version at least
// [_minAge] old that is not a pre-release and not retracted, when it is newer
// than the locked one (doc/guide/ci.md, Dependency updates).
// Add new rules here with a unit test.
//
// It reads pub.dev, so agents never run it (doc/guide/ci.md, Dependency
// updates).
// Usage: dart run tool/check_dependency_age.dart [--base <rev>] | --suggest
// Exit codes: 0 without violations, 1 with violations, 2 on an argument, git,
// file or fetch error; --suggest exits 0 after its list.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'check_spec.dart' show Git, GitException;
import 'src/project.dart';

/// How long a version is public before it may enter pubspec.lock
/// (doc/spec/security.md, Dependencies and CI).
const _minAge = Duration(days: 14);

const _lockPath = 'pubspec.lock';
const _pubspecPath = 'pubspec.yaml';
const _trailerKey = 'Dependency-age';
const _recordFormat = '"$_trailerKey: <name> <version>: <reason>"';
const _timeout = Duration(seconds: 30);
const _pubDev = 'https://pub.dev';

final _topLevelKey = RegExp(r'^[^\s#]');
final _lockEntry = RegExp(r'^  ([^\s:]+):\s*$');
final _lockField = RegExp(r'^    (dependency|source|version):\s*(.*?)\s*$');
final _descriptionField = RegExp(
  r'^      (name|url|path|resolved-ref):\s*(.*?)\s*$',
);
final _anyDependency = RegExp(r'^  ([^\s:]+):\s*any\s*(?:#.*)?$');
final _record = RegExp(r'^(\S+) (\S+): *\S');
const _dependencySections = {
  'dependencies:',
  'dev_dependencies:',
  'dependency_overrides:',
};

/// A package in pubspec.lock that does not come from the SDK.
class LockedPackage {
  const LockedPackage({
    required this.name,
    required this.version,
    required this.source,
    required this.url,
    this.ref = '',
    this.path = '',
    required this.isDirect,
    required this.line,
  });

  final String name;
  final String version;

  /// `hosted`, `git` or `path`.
  final String source;

  /// The registry of a hosted package (`https://pub.dev`), the repository of
  /// a git package, or empty.
  final String url;

  /// The commit of a git package (`resolved-ref`), or empty.
  final String ref;

  /// The folder of a git or path package, or empty.
  final String path;

  /// A dependency of pubspec.yaml (`direct main`, `direct dev` or
  /// `direct overridden`).
  final bool isDirect;

  /// The 1-based line of the package's entry in the lock file.
  final int line;

  bool get isPubDev => source == 'hosted' && url == _pubDev;
}

/// A version as the registry lists it.
class PublishedVersion {
  const PublishedVersion(
    this.version,
    this.published, {
    this.retracted = false,
  });

  final String version;

  /// In UTC.
  final DateTime published;
  final bool retracted;
}

/// The registry could not be read, or its answer is not usable.
class FetchException implements Exception {
  const FetchException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Reads the versions of the package [name] from the registry at [url].
/// Throws [FetchException] when it cannot.
typedef VersionFetcher = Future<List<PublishedVersion>> Function(
  String url,
  String name,
);

/// The packages of the lock file [content] that do not come from the SDK, in
/// its order. Reads the layout that pub writes: under the top-level
/// `packages:` key, a package name at two spaces, its `dependency`,
/// `description`, `source` and `version` keys at four, and the `name`, `url`,
/// `path` and `resolved-ref` of a description at six; values may be quoted.
List<LockedPackage> parseLock(String content) {
  final packages = <LockedPackage>[];
  var inPackages = false;
  String? key;
  var line = 0;
  var fields = <String, String>{};

  void flush() {
    final source = fields['source'];
    if (key != null &&
        source != null &&
        source != 'sdk' &&
        fields['version'] != null) {
      packages.add(
        LockedPackage(
          name: fields['name'] ?? key!,
          version: fields['version']!,
          source: source,
          url: fields['url'] ?? '',
          ref: fields['resolved-ref'] ?? '',
          path: fields['path'] ?? '',
          isDirect: fields['dependency']?.startsWith('direct ') ?? false,
          line: line,
        ),
      );
    }
    key = null;
    fields = {};
  }

  final lines = const LineSplitter().convert(content);
  for (var i = 0; i < lines.length; i++) {
    final text = lines[i];
    if (_topLevelKey.hasMatch(text)) {
      flush();
      inPackages = text.trimRight() == 'packages:';
      continue;
    }
    if (!inPackages) continue;
    if (_lockEntry.firstMatch(text) case final match?) {
      flush();
      key = match[1];
      line = i + 1;
    } else if (_lockField.firstMatch(text) case final match?) {
      fields[match[1]!] = _unquote(match[2]!);
    } else if (_descriptionField.firstMatch(text) case final match?) {
      fields[match[1]!] = _unquote(match[2]!);
    }
  }
  flush();
  return packages;
}

/// The versions in the body of a pub.dev package answer
/// (`GET <url>/api/packages/<name>`). Throws [FormatException] when the body
/// does not have that shape.
List<PublishedVersion> parseVersions(String body) {
  if (jsonDecode(body) case {'versions': final List<Object?> versions}) {
    return [
      for (final item in versions)
        if (item case {
          'version': final String version,
          'published': final String published,
        })
          PublishedVersion(
            version,
            DateTime.parse(published).toUtc(),
            retracted: item['retracted'] == true,
          )
        else
          throw const FormatException('a version without its date'),
    ];
  }
  throw const FormatException('no versions list');
}

/// Reads the versions of [name] from the pub.dev API of the registry at
/// [url], with a [timeout] for the request.
Future<List<PublishedVersion>> fetchVersions(
  String url,
  String name, {
  Duration timeout = _timeout,
}) async {
  final label = '$name from $url';
  final client = HttpClient()..connectionTimeout = timeout;
  try {
    final uri = Uri.parse('$url/api/packages/${Uri.encodeComponent(name)}');
    return await _get(client, uri).timeout(timeout);
  } on TimeoutException {
    throw FetchException('$label: no answer in ${timeout.inMilliseconds} ms');
  } on IOException catch (error) {
    throw FetchException('$label: $error');
  } on FormatException catch (error) {
    throw FetchException('$label: ${error.message}');
  } on ArgumentError catch (error) {
    // HttpClient rejects a URL that is not http or https.
    throw FetchException('$label: ${error.message}');
  } finally {
    client.close(force: true);
  }
}

/// The violations of the age rule for the lock file [head] against the lock
/// file [base] (null: no base). [records] are the values of the
/// `Dependency-age:` trailers; [now] is the time of the run, in UTC.
Future<List<Violation>> checkAge({
  required String head,
  required String? base,
  required List<String> records,
  required DateTime now,
  required VersionFetcher fetch,
}) async {
  if (base == null) return const [];
  final known = {for (final package in parseLock(base)) _id(package)};
  final named = {
    for (final record in records)
      if (_record.firstMatch(record.trim()) case final match?)
        '${match[1]} ${match[2]}',
  };
  final violations = <Violation>[];
  for (final package in parseLock(head)) {
    final name = '${package.name} ${package.version}';
    if (known.contains(_id(package)) || named.contains(name)) continue;
    final problem = package.isPubDev
        ? await _ageProblem(package, now, fetch)
        : 'comes from ${'${package.source} ${package.url}'.trimRight()}, '
              'not from $_pubDev';
    if (problem == null) continue;
    violations.add(
      Violation(
        _lockPath,
        package.line,
        'age: $name $problem, and no $_recordFormat trailer since the base '
        'names it',
      ),
    );
  }
  return violations;
}

/// Why the pub.dev [package] may not enter the lock file at [now], or null.
Future<String?> _ageProblem(
  LockedPackage package,
  DateTime now,
  VersionFetcher fetch,
) async {
  final versions = await fetch(package.url, package.name);
  final listed = versions
      .where((version) => version.version == package.version)
      .firstOrNull;
  return switch (listed) {
    null => 'is not listed by ${package.url}',
    PublishedVersion(retracted: true) => 'is retracted',
    PublishedVersion(:final published)
        when now.difference(published) < _minAge =>
      'was published on ${_date(published)}, less than ${_minAge.inDays} '
          'days ago; it may enter on ${_date(published.add(_minAge))}',
    _ => null,
  };
}

/// For each direct dependency of the lock file [head] not in [skipped], the
/// newest version at least [_minAge] old before [now] that is not a
/// pre-release and not retracted, when it is newer than the locked one:
/// `<name> <locked> -> <version> (<date>)`.
Future<List<String>> suggestUpdates({
  required String head,
  required Set<String> skipped,
  required DateTime now,
  required VersionFetcher fetch,
}) async {
  final suggestions = <String>[];
  for (final package in parseLock(head)) {
    if (!package.isDirect ||
        !package.isPubDev ||
        skipped.contains(package.name)) {
      continue;
    }
    final locked = _SemVer.parse(package.version);
    if (locked == null) continue;
    final newest = _newestEligible(await fetch(package.url, package.name), now);
    if (newest == null || newest.semVer.compareTo(locked) <= 0) continue;
    suggestions.add(
      '${package.name} ${package.version} -> ${newest.version.version} '
      '(${_date(newest.version.published)})',
    );
  }
  return suggestions;
}

/// The newest of [versions] by semver order that is not a pre-release, not
/// retracted and at least [_minAge] old before [now], or null.
({PublishedVersion version, _SemVer semVer})? _newestEligible(
  List<PublishedVersion> versions,
  DateTime now,
) {
  ({PublishedVersion version, _SemVer semVer})? newest;
  for (final version in versions) {
    final semVer = _SemVer.parse(version.version);
    if (semVer == null ||
        semVer.isPreRelease ||
        version.retracted ||
        now.difference(version.published) < _minAge) {
      continue;
    }
    if (newest == null || semVer.compareTo(newest.semVer) > 0) {
      newest = (version: version, semVer: semVer);
    }
  }
  return newest;
}

/// The dependencies of the pubspec [content] whose constraint is `any`.
Set<String> anyDependencies(String content) {
  final names = <String>{};
  var inDependencies = false;
  for (final text in const LineSplitter().convert(content)) {
    if (_topLevelKey.hasMatch(text)) {
      inDependencies = _dependencySections.contains(
        text.split('#').first.trim(),
      );
    } else if (inDependencies) {
      if (_anyDependency.firstMatch(text) case final match?) {
        names.add(match[1]!);
      }
    }
  }
  return names;
}

/// The options of [args], or null when they are not
/// `[--base <rev>] | --suggest`.
({String? base, bool suggest})? parseArgs(List<String> args) => switch (args) {
  [] => (base: null, suggest: false),
  ['--base', final base] => (base: base, suggest: false),
  ['--suggest'] => (base: null, suggest: true),
  _ => null,
};

/// Writes the report for [root] to [out] and returns the exit code. [now] is
/// the time of the run, in UTC.
Future<int> run(
  Directory root,
  StringSink out, {
  String? base,
  bool suggest = false,
  required DateTime now,
  VersionFetcher fetch = fetchVersions,
}) async {
  try {
    final head = File('${root.path}/$_lockPath').readAsStringSync();
    if (suggest) return await _printSuggestions(root, head, out, now, fetch);
    String? baseLock;
    var records = const <String>[];
    if (base != null) {
      final git = Git(root);
      final commit = git.commit(base);
      baseLock = git.files(commit, _lockPath).isEmpty
          ? ''
          : git.show(commit, _lockPath);
      records = git.trailers(commit, _trailerKey);
    }
    final violations = await checkAge(
      head: head,
      base: baseLock,
      records: records,
      now: now,
      fetch: fetch,
    );
    return report(violations, 'dependency age', out);
  } on GitException catch (error) {
    out.writeln('error: $error');
  } on FetchException catch (error) {
    out.writeln('error: $error');
  } on FileSystemException catch (error) {
    out.writeln('error: ${error.path}: ${error.message}');
  }
  return 2;
}

/// Writes the suggestions for the lock file [head] of [root] to [out] and
/// returns 0.
Future<int> _printSuggestions(
  Directory root,
  String head,
  StringSink out,
  DateTime now,
  VersionFetcher fetch,
) async {
  final pubspec = File('${root.path}/$_pubspecPath').readAsStringSync();
  final suggestions = await suggestUpdates(
    head: head,
    skipped: anyDependencies(pubspec),
    now: now,
    fetch: fetch,
  );
  if (suggestions.isEmpty) {
    out.writeln(
      'No direct dependency has a newer version at least '
      '${_minAge.inDays} days old.',
    );
  }
  suggestions.forEach(out.writeln);
  return 0;
}

Future<void> main(List<String> args) async {
  final options = parseArgs(args);
  if (options == null) {
    stderr.writeln(
      'usage: dart run tool/check_dependency_age.dart '
      '[--base <rev>] | --suggest',
    );
    exitCode = 2;
    return;
  }
  exitCode = await run(
    Directory.current,
    stdout,
    base: options.base,
    suggest: options.suggest,
    now: DateTime.now().toUtc(),
  );
}

Future<List<PublishedVersion>> _get(HttpClient client, Uri uri) async {
  final request = await client.getUrl(uri);
  request.headers.set(HttpHeaders.acceptHeader, 'application/vnd.pub.v2+json');
  final response = await request.close();
  final body = await response.transform(utf8.decoder).join();
  if (response.statusCode != HttpStatus.ok) {
    throw FetchException('$uri: HTTP ${response.statusCode}');
  }
  return parseVersions(body);
}

/// The name and version of [package] with its source, so a version that
/// moves to another source, commit or folder is new.
String _id(LockedPackage package) =>
    '${package.name} ${package.version} ${package.source} ${package.url} '
    '${package.ref} ${package.path}';

String _unquote(String value) =>
    value.length >= 2 && value.startsWith('"') && value.endsWith('"')
    ? value.substring(1, value.length - 1)
    : value;

String _date(DateTime time) => time.toIso8601String().substring(0, 10);

/// The `major.minor.patch` of a version; build metadata after `+` is ignored,
/// and a `-` before it marks a pre-release. Unlike pub's own order, versions
/// that differ only in build metadata are equal, so --suggest offers no
/// build-only update (`1.0.0+1` to `1.0.0+2`), and a locked pre-release is
/// not offered its release (`2.0.0-dev.1` to `2.0.0`).
class _SemVer implements Comparable<_SemVer> {
  const _SemVer(this.parts, {required this.isPreRelease});

  final List<int> parts;
  final bool isPreRelease;

  static _SemVer? parse(String version) {
    final core = version.split('+').first;
    final dash = core.indexOf('-');
    final numbers = (dash == -1 ? core : core.substring(0, dash)).split('.');
    if (numbers.length != 3) return null;
    final parts = numbers.map(int.tryParse).toList();
    if (parts.contains(null)) return null;
    return _SemVer(parts.cast<int>(), isPreRelease: dash != -1);
  }

  @override
  int compareTo(_SemVer other) {
    for (var i = 0; i < 3; i++) {
      final order = parts[i].compareTo(other.parts[i]);
      if (order != 0) return order;
    }
    return 0;
  }
}
