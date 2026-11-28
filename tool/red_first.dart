// Red first (doc/workflow.md, Changes): a test that a branch adds, whose name
// starts with a scenario ID, fails before the code it checks exists. It runs
// on the `lib/` of the tests commit (the oldest commit with the trailer
// `Change-step: tests` since the base), or on the base's `lib/` without one.
// A compile or load error counts as a failure.
//
// - list: finds the new tests in the `*_test.dart` files under test/ (not
//   test/tool/) that changed since the base: names of string literals that
//   start with a scenario ID list, as tool/check_spec.dart reads them, and
//   that no changed file had in the base; a moved file counts at its old path
//   too, so its tests are not new. A test that a "Not red" section of
//   a change plan or a `Not-red:` trailer names is left out (records as in
//   tool/check_spec.dart).
// - check: reads the JSON reporter output of `flutter test` (CI writes it
//   with `--file-reporter json:<file>`) for those files on that `lib/`, and
//   fails when a listed test passed, or did not run in a file that loaded.
//   A listed name matches a test whose full name (groups and test) contains
//   it; `${…}` and `$name` in it match any text.
//
// The CI step (.github/workflows/ci.yml) runs both; doc/guide/ci.md,
// Workflow, has the commands for a local run. Add new rules here with a unit
// test.
//
// Usage:
//   dart run tool/red_first.dart list --base <rev> <list.json>
//   dart run tool/red_first.dart check <list.json> <results.json>
// list writes {"revision": <sha>, "files": [...], "tests": [{"file", "name"}]}.
// Exit codes: 0 clean, 1 violations, 2 usage, git or input error.
import 'dart:convert';
import 'dart:io';

import 'check_spec.dart'
    show Git, GitException, isRecorded, markdownSection, readChangePlans;
import 'dart_source.dart';
import 'review_diff.dart' show isNeverRead;

const _docs = 'doc/workflow.md, Changes';

/// A string literal that starts with a scenario ID list, as a test name.
final _scenarioName = RegExp(
  r'^[A-Z]+-[1-9]\d*\.[1-9]\d*(?:, [A-Z]+-[1-9]\d*\.[1-9]\d*)*: ',
);
final _interpolation = RegExp(r'\$\{[^}]*\}|\$[A-Za-z_]\w*');
const _escapes = {'n': '\n', 'r': '\r', 't': '\t'};

/// A new test, by its file and the source text of its name.
class NewTest {
  const NewTest(this.file, this.name);

  final String file;
  final String name;

  Map<String, String> toJson() => {'file': file, 'name': name};

  @override
  bool operator ==(Object other) =>
      other is NewTest && other.file == file && other.name == name;

  @override
  int get hashCode => Object.hash(file, name);

  @override
  String toString() => "$file: '$name'";
}

/// The names in [content] that start with a scenario ID list, in source
/// order; adjacent literals are joined.
List<String> scenarioTestNames(String content) => [
  for (final string in DartSource(content).strings)
    if (_scenarioName.hasMatch(string.value)) string.value,
];

/// The tests of [files] (changed test files, path to content) whose names no
/// file of [baseFiles] (their base versions) had, without those that one of
/// [records] names.
List<NewTest> findNewTests(
  Map<String, String> baseFiles,
  Map<String, String> files,
  List<String> records,
) {
  final before = {
    for (final content in baseFiles.values) ...scenarioTestNames(content),
  };
  final tests = <NewTest>{};
  for (final path in files.keys.toList()..sort()) {
    for (final name in scenarioTestNames(files[path]!)) {
      if (before.contains(name) || isRecorded(name, records)) continue;
      tests.add(NewTest(path, name));
    }
  }
  return tests.toList();
}

/// The violations of [tests] in [results], the JSON reporter output of
/// `flutter test` on [revision].
List<String> checkResults(
  List<NewTest> tests,
  String results,
  String revision,
) {
  final suites = _readResults(results);
  final violations = <String>[];
  for (final test in tests) {
    final suite = suites
        .where(
          (suite) =>
              suite.path == test.file || suite.path.endsWith('/${test.file}'),
        )
        .firstOrNull;
    if (suite == null) {
      violations.add('$test: ${test.file} is not in the test results');
      continue;
    }
    if (!suite.loaded) continue;
    final pattern = _namePattern(test.name);
    final matching = [
      for (final result in suite.tests)
        if (pattern.hasMatch(result.name)) result,
    ];
    if (matching.isEmpty) {
      violations.add(
        '$test did not run, though ${test.file} loaded: its name does not '
        'match a test of the results',
      );
    } else if (matching.any((result) => result.passed)) {
      violations.add(
        '$test passed on ${_short(revision)}: a new scenario test fails before '
        'its code exists, or "Not red" in change-plan.md or a Not-red: '
        'trailer says why ($_docs)',
      );
    }
  }
  return violations;
}

/// The revision to test on and the new tests, for the repository at [root]
/// and the revision [base]. Throws [GitException].
({String revision, List<NewTest> tests}) readNewTests(
  Directory root,
  String base,
) {
  final git = Git(root);
  final sha = git.commit(base);
  final inBase = git.files(sha, 'test/').toSet();
  final files = <String, String>{};
  final baseFiles = <String, String>{};
  for (final path in git.changedSince(sha, paths: ['test/'])) {
    if (!_isScanned(path)) continue;
    final file = File('${root.path}/$path');
    if (file.existsSync()) files[path] = file.readAsStringSync();
    if (inBase.contains(path)) baseFiles[path] = git.show(sha, path);
  }
  final records = [
    for (final plan in readChangePlans(root, sha))
      ?markdownSection(plan, 'Not red'),
    ...git.trailers(sha, 'Not-red'),
  ];
  return (
    revision: git.testsCommits(sha).firstOrNull ?? sha,
    tests: findNewTests(baseFiles, files, records),
  );
}

/// Runs the command in [args] for the repository at [root], writes the report
/// to [out] and returns the exit code.
int run(List<String> args, Directory root, StringSink out) {
  try {
    switch (args) {
      case ['list', '--base', final base, final output]:
        final (:revision, :tests) = readNewTests(root, base);
        final files = {for (final test in tests) test.file}.toList();
        File(output).writeAsStringSync(
          jsonEncode({
            'revision': revision,
            'files': files,
            'tests': [for (final test in tests) test.toJson()],
          }),
        );
        out.writeln(
          '${tests.length} new scenario test(s) in ${files.length} file(s), '
          'to run on ${_short(revision)}.',
        );
        return 0;
      case ['check', final listPath, final resultsPath]:
        final list = jsonDecode(File(listPath).readAsStringSync());
        if (list case {
          'revision': final String revision,
          'tests': final List<Object?> entries,
        }) {
          final tests = [
            for (final entry in entries)
              if (entry case {
                'file': final String file,
                'name': final String name,
              })
                NewTest(file, name)
              else
                throw const FormatException('a test is not {file, name}'),
          ];
          final violations = checkResults(
            tests,
            File(resultsPath).readAsStringSync(),
            revision,
          );
          if (violations.isEmpty) {
            out.writeln('${tests.length} new scenario test(s) failed first.');
            return 0;
          }
          violations.forEach(out.writeln);
          out.writeln('${violations.length} red-first violation(s).');
          return 1;
        }
        throw const FormatException('the list is not {revision, tests}');
    }
  } on GitException catch (error) {
    out.writeln('error: $error');
    return 2;
  } on FileSystemException catch (error) {
    out.writeln('error: ${error.path}: ${error.message}');
    return 2;
  } on FormatException catch (error) {
    out.writeln('error: ${error.message}');
    return 2;
  }
  out.writeln(
    'usage: dart run tool/red_first.dart list --base <rev> <list.json>\n'
    '       dart run tool/red_first.dart check <list.json> <results.json>',
  );
  return 2;
}

void main(List<String> args) {
  exitCode = run(args, Directory.current, stdout);
}

bool _isScanned(String path) =>
    path.startsWith('test/') &&
    !path.startsWith('test/tool/') &&
    path.endsWith('_test.dart') &&
    !isNeverRead(path);

String _short(String revision) =>
    revision.length > 7 ? revision.substring(0, 7) : revision;

/// A test name as written in the source, as a pattern for the full name of a
/// test in the results: an escape stands for its character, an interpolation
/// for any text.
RegExp _namePattern(String name) {
  final pattern = StringBuffer();
  var i = 0;
  while (i < name.length) {
    final char = name[i];
    if (char == r'\' && i + 1 < name.length) {
      final escaped = name[i + 1];
      pattern.write(RegExp.escape(_escapes[escaped] ?? escaped));
      i += 2;
    } else if (_interpolation.matchAsPrefix(name, i) case final match?) {
      pattern.write('.*');
      i = match.end;
    } else {
      pattern.write(RegExp.escape(char));
      i++;
    }
  }
  return RegExp(pattern.toString());
}

class _Suite {
  _Suite(this.path);

  final String path;
  final tests = <({String name, bool passed})>[];
  var loaded = true;
}

/// The suites of [results], one JSON event per line; other lines are skipped.
List<_Suite> _readResults(String results) {
  final suites = <int, _Suite>{};
  final starts = <int, ({int suite, String name})>{};
  for (final line in const LineSplitter().convert(results)) {
    final Object? event;
    try {
      event = jsonDecode(line);
    } on FormatException {
      continue;
    }
    switch (event) {
      case {
        'type': 'suite',
        'suite': {'id': final int id, 'path': final String path},
      }:
        suites[id] = _Suite(path);
      case {
        'type': 'testStart',
        'test': {
          'id': final int id,
          'name': final String name,
          'suiteID': final int suite,
        },
      }:
        starts[id] = (suite: suite, name: name);
      case {
        'type': 'testDone',
        'testID': final int id,
        'result': final String result,
        'hidden': final bool hidden,
        'skipped': final bool skipped,
      }:
        final start = starts[id];
        final suite = suites[start?.suite];
        if (start == null || suite == null) continue;
        if (start.name.startsWith('loading ')) {
          if (result != 'success') suite.loaded = false;
          continue;
        }
        if (hidden) continue;
        suite.tests.add((
          name: start.name,
          passed: result == 'success' && !skipped,
        ));
    }
  }
  return suites.values.toList();
}
