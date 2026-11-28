import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/red_first.dart';

const _file = 'test/a/a_test.dart';

/// The `flutter test --reporter json` events of one suite at [_file]:
/// [tests] maps a full test name to its result.
String _results(
  Map<String, String> tests, {
  String loading = 'success',
  bool skipped = false,
}) {
  var id = 0;
  return [
    {'type': 'start', 'protocolVersion': '0.1.1'},
    {
      'type': 'suite',
      'suite': {'id': 0, 'platform': 'vm', 'path': '/work/$_file'},
    },
    for (final MapEntry(key: name, value: result) in {
      'loading /work/$_file': loading,
      ...tests,
    }.entries) ...[
      {
        'type': 'testStart',
        'test': {'id': ++id, 'name': name, 'suiteID': 0, 'groupIDs': <int>[]},
        'time': 0,
      },
      {
        'type': 'testDone',
        'testID': id,
        'result': result,
        'skipped': skipped && !name.startsWith('loading '),
        'hidden': name.startsWith('loading '),
        'time': 1,
      },
    ],
    {'type': 'done', 'success': false},
  ].map(jsonEncode).join('\n');
}

void main() {
  group('scenarioTestNames', () {
    test('reads names that start with a scenario ID list', () {
      const content = '''
void main() {
  group('FAV-1.1, FAV-2.1: toggles', () {
    test('FAV-1.1: adds', () {});
  });
  test('FAV-1: a requirement', () {});
  test('adds FAV-1.1', () {});
  test('FAV-1.1 without a colon', () {});
}
''';

      expect(scenarioTestNames(content), [
        'FAV-1.1, FAV-2.1: toggles',
        'FAV-1.1: adds',
      ]);
    });

    test(r'joins adjacent literals and keeps ${…} as written', () {
      const content = r'''
void main() {
  test('FAV-1.1: a long '
      'name in ${theme.name}', () {});
}
''';

      expect(scenarioTestNames(content), [
        r'FAV-1.1: a long name in ${theme.name}',
      ]);
    });

    test('a name in a comment or nested in a string is not one', () {
      const content = '''
// test('FAV-1.1: commented', () {});
const fixture = "test('FAV-1.2: nested', () {});";
''';

      expect(scenarioTestNames(content), isEmpty);
    });
  });

  group('findNewTests', () {
    test('lists a name that no changed file had in the base', () {
      expect(
        findNewTests(
          {_file: "test('FAV-1.1: old', () {});"},
          {_file: "test('FAV-1.1: old', () {}); test('FAV-1.2: new', () {});"},
          const [],
        ),
        [const NewTest(_file, 'FAV-1.2: new')],
      );
    });

    test('a test moved to another file is not new', () {
      expect(
        findNewTests(
          {_file: "test('FAV-1.1: moved', () {});"},
          {_file: '', 'test/b_test.dart': "test('FAV-1.1: moved', () {});"},
          const [],
        ),
        isEmpty,
      );
    });

    test('a renamed test is new', () {
      expect(
        findNewTests(
          {_file: "test('FAV-1.1: old wording', () {});"},
          {_file: "test('FAV-1.1: new wording', () {});"},
          const [],
        ),
        [const NewTest(_file, 'FAV-1.1: new wording')],
      );
    });

    test('a test that a record names is left out', () {
      expect(
        findNewTests(
          const {},
          {_file: "test('FAV-1.1: covers existing code', () {});"},
          ["- `$_file`: 'FAV-1.1: covers\n  existing code': the code exists"],
        ),
        isEmpty,
      );
    });
  });

  group('checkResults', () {
    const tests = [NewTest(_file, 'FAV-1.1: adds')];

    test('passes when the test failed or had an error', () {
      expect(
        checkResults(tests, _results({'FAV-1.1: adds': 'failure'}), 'abc'),
        isEmpty,
      );
      expect(
        checkResults(tests, _results({'FAV-1.1: adds': 'error'}), 'abc'),
        isEmpty,
      );
    });

    test('a load or compile error counts as a failure', () {
      expect(
        checkResults(tests, _results({}, loading: 'error'), 'abc'),
        isEmpty,
      );
    });

    test('rejects a test that passed', () {
      expect(
        checkResults(
          tests,
          _results({'group FAV-1.1: adds': 'success'}),
          'abc1234def',
        ),
        [
          "$_file: 'FAV-1.1: adds' passed on abc1234: a new scenario test "
              'fails before its code exists, or "Not red" in change-plan.md or '
              'a Not-red: trailer says why (doc/workflow.md, Changes)',
        ],
      );
    });

    test('a skipped test does not count as passed', () {
      expect(
        checkResults(
          tests,
          _results({'FAV-1.1: adds': 'success'}, skipped: true),
          'abc',
        ),
        isEmpty,
        reason: 'a skipped test did not pass',
      );
    });

    test('rejects a group whose test passed', () {
      final violations = checkResults(
        const [NewTest(_file, 'FAV-1.1, FAV-1.2: both')],
        _results({
          'FAV-1.1, FAV-1.2: both first': 'failure',
          'FAV-1.1, FAV-1.2: both second': 'success',
        }),
        'abc',
      );

      expect(violations, [
        startsWith("$_file: 'FAV-1.1, FAV-1.2: both' passed"),
      ]);
    });

    test(r'matches ${…} and $name in a name to any text', () {
      final violations = checkResults(
        const [
          NewTest(_file, r'FAV-1.1: in the ${theme.name} theme'),
          NewTest(_file, r"FAV-1.2: in $locale, quoted \'x\'"),
        ],
        _results({
          'FAV-1.1: in the dark theme': 'success',
          "FAV-1.2: in en, quoted 'x'": 'success',
        }),
        'abc',
      );

      expect(violations, hasLength(2));
      expect(violations, everyElement(contains(' passed on abc')));
    });

    test(r'reads \n as a line break and \$ as a dollar sign', () {
      final violations = checkResults(
        const [NewTest(_file, r'FAV-1.1: costs \$5\nper item')],
        _results({'FAV-1.1: costs \$5\nper item': 'success'}),
        'abc',
      );

      expect(violations, [contains(' passed on abc')]);
    });

    test('rejects a test that did not run in a file that loaded', () {
      expect(checkResults(tests, _results({'other': 'failure'}), 'abc'), [
        "$_file: 'FAV-1.1: adds' did not run, though $_file loaded: its name "
            'does not match a test of the results',
      ]);
    });

    test('rejects a file that is not in the results', () {
      expect(checkResults(tests, '', 'abc'), [
        "$_file: 'FAV-1.1: adds': $_file is not in the test results",
      ]);
    });
  });

  group('run', () {
    late Directory root;

    setUp(() => root = Directory.systemTemp.createTempSync('red_first'));
    tearDown(() => root.deleteSync(recursive: true));

    void writeFiles(Map<String, String> files) {
      for (final MapEntry(key: path, value: content) in files.entries) {
        File('${root.path}/$path')
          ..createSync(recursive: true)
          ..writeAsStringSync(content);
      }
    }

    String git(List<String> args) {
      final result = Process.runSync('git', [
        '-c',
        'user.name=Test',
        '-c',
        'user.email=test@example.com',
        '-c',
        'commit.gpgsign=false',
        '-c',
        'core.hooksPath=/dev/null',
        ...args,
      ], workingDirectory: root.path);
      if (result.exitCode != 0) fail('git $args: ${result.stderr}');
      return (result.stdout as String).trim();
    }

    void commit(String subject, [List<String> trailers = const []]) {
      git(['add', '-A']);
      git([
        'commit',
        '-q',
        '-m',
        subject,
        for (final trailer in trailers) ...['-m', trailer],
      ]);
    }

    Map<String, Object?> list() {
      final output = '${root.path}/list.json';
      final out = StringBuffer();
      expect(run(['list', '--base', 'base', output], root, out), 0);
      return jsonDecode(File(output).readAsStringSync())
          as Map<String, Object?>;
    }

    setUp(() {
      git(['init', '-q']);
      writeFiles({
        'lib/a.dart': 'int a() => 0;\n',
        _file: "void main() { test('FAV-1.1: old', () {}); }\n",
      });
      commit('base');
      git(['branch', 'base']);
    });

    test('lists the new tests and the tests commit as the revision', () {
      writeFiles({'lib/a.dart': 'int a() => throw UnimplementedError();\n'});
      commit('feat: add a skeleton', ['Change-step: skeleton']);
      writeFiles({
        _file:
            "void main() { test('FAV-1.1: old', () {}); "
            "test('FAV-1.2: new', () {}); }\n",
        'test/tool/b_test.dart': "void main() { test('FAV-1.3: a', () {}); }\n",
        'test/helper/c.dart': "void c() { test('FAV-1.4: a', () {}); }\n",
      });
      commit('test: add tests', ['Change-step: tests']);
      final tests = git(['rev-parse', 'HEAD']);
      writeFiles({'lib/a.dart': 'int a() => 1;\n'});
      commit('feat: implement');

      expect(list(), {
        'revision': tests,
        'files': [_file],
        'tests': [
          {'file': _file, 'name': 'FAV-1.2: new'},
        ],
      });
    });

    test('without a tests commit, the revision is the base', () {
      writeFiles({_file: "void main() { test('FAV-1.2: new', () {}); }\n"});

      expect(list()['revision'], git(['rev-parse', 'base']));
      expect(list()['tests'], [
        {'file': _file, 'name': 'FAV-1.2: new'},
      ]);
    });

    test('a moved test file lists only the tests it gains', () {
      const moved = 'test/b/b_test.dart';
      writeFiles({moved: File('${root.path}/$_file').readAsStringSync()});
      File('${root.path}/$_file').deleteSync();
      commit('refactor: move a test');
      writeFiles({
        moved:
            "void main() { test('FAV-1.1: old', () {}); }\n"
            "void more() { test('FAV-1.2: new', () {}); }\n",
      });

      expect(list()['tests'], [
        {'file': moved, 'name': 'FAV-1.2: new'},
      ]);
    });

    test('a Not-red trailer leaves a test out', () {
      writeFiles({_file: "void main() { test('FAV-1.2: new', () {}); }\n"});
      commit('fix: a', ["Not-red: $_file: 'FAV-1.2: new' checks old code"]);

      expect(list()['tests'], isEmpty);
    });

    test('the Not red section of a change plan leaves a test out', () {
      writeFiles({
        _file: "void main() { test('FAV-1.2: new', () {}); }\n",
        'doc/change/2026-01-01-x/change-plan.md':
            "# Plan\n\n## Not red\n\n- 'FAV-1.2: new': the code exists\n",
      });

      expect(list()['tests'], isEmpty);
    });

    test('check reports a listed test that passed', () {
      final listPath = '${root.path}/list.json';
      final resultsPath = '${root.path}/results.json';
      File(listPath).writeAsStringSync(
        jsonEncode({
          'revision': 'abc1234',
          'files': [_file],
          'tests': [
            {'file': _file, 'name': 'FAV-1.1: adds'},
          ],
        }),
      );
      File(resultsPath)
          .writeAsStringSync(_results({'FAV-1.1: adds': 'success'}));
      final out = StringBuffer();

      expect(run(['check', listPath, resultsPath], root, out), 1);
      expect(out.toString(), contains('1 red-first violation(s).'));
    });

    test('check passes when every listed test failed', () {
      final listPath = '${root.path}/list.json';
      final resultsPath = '${root.path}/results.json';
      File(listPath).writeAsStringSync(
        jsonEncode({
          'revision': 'abc1234',
          'files': [_file],
          'tests': [
            {'file': _file, 'name': 'FAV-1.1: adds'},
          ],
        }),
      );
      File(resultsPath)
          .writeAsStringSync(_results({'FAV-1.1: adds': 'failure'}));
      final out = StringBuffer();

      expect(run(['check', listPath, resultsPath], root, out), 0);
      expect(out.toString(), contains('1 new scenario test(s) failed first.'));
    });

    test('returns 2 for a malformed list, an unknown base and bad usage', () {
      final listPath = '${root.path}/list.json';
      File(listPath).writeAsStringSync('{"tests": []}');

      expect(run(['check', listPath, listPath], root, StringBuffer()), 2);
      expect(
        run(['list', '--base', 'no-such', '$listPath.x'], root, StringBuffer()),
        2,
      );
      expect(run(['list'], root, StringBuffer()), 2);
    });
  });
}
