import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_spec.dart';

const _favPath = 'doc/spec/behavior/favorites.md';
const _chrPath = 'doc/spec/behavior/characters.md';

const _favorites = '''
# Favorites

## Requirements

- **FAV-1** A signed-in user can add a favorite.
  - **FAV-1.1** GIVEN a signed-in user WHEN the user taps the toggle THEN the
    character is a favorite
- **FAV-2** A guest sees no toggles (CHR-1).
  - **FAV-2.1** WHEN a guest opens the list
    THEN no toggle is shown

## Dialogs

- **Remove dialog**: **Remove** and **Cancel**. Design: pending

## Screens

### SCR-1 Favorites

- Route: `/favorites`.
- Design: pending

Retired: none
''';

const _characters = '''
# Characters

- **CHR-1** The list loads.
  - **CHR-1.1** WHEN the list opens THEN characters are shown

Retired: none
''';

const _fixtureTest = 'test/fixture_test.dart';
final _definition = RegExp(r'^  - \*\*([A-Z]+-\d+\.\d+)\*\* ', multiLine: true);

/// The fixture favorites with FAV-2 at line 8 and FAV-2.1 at line 9.
const _fav2 =
    '- **FAV-2** A guest sees no toggles (CHR-1).\n'
    '  - **FAV-2.1** WHEN a guest opens the list\n'
    '    THEN no toggle is shown\n';
const _fav1 =
    '- **FAV-1** A signed-in user can add a favorite.\n'
    '  - **FAV-1.1** GIVEN a signed-in user WHEN the user taps the toggle THEN '
    'the\n'
    '    character is a favorite\n';
const _fav22 = '  - **FAV-2.2** WHEN a guest taps a tile THEN details open\n';

/// [files] plus a test file named by every scenario they define, so the
/// coverage rule passes unless a test replaces that file.
Map<String, String> _withTests(Map<String, String> files) => {
  _fixtureTest: [
    for (final content in files.values)
      for (final match in _definition.allMatches(content))
        "test('${match[1]}: covered', () {});\n",
  ].join(),
  ...files,
};

Map<String, String> _project([Map<String, String> files = const {}]) =>
    _withTests({_favPath: _favorites, _chrPath: _characters, ...files});

/// [_favorites] with [from] replaced by [to].
Map<String, String> _favoritesWith(String from, String to) {
  expect(_favorites, contains(from));
  return _project({_favPath: _favorites.replaceFirst(from, to)});
}

/// [_favoritesWith] for a change that breaks FAV-2 or its scenario, with
/// tests of the other scenarios only.
Map<String, String> _brokenFav2(String from, String to) => {
  ..._favoritesWith(from, to),
  _fixtureTest: "test('FAV-1.1, CHR-1.1: covered', () {});\n",
};

/// The favorites with [_fav22] after FAV-2.1.
String _favoritesWithFav22() => _favorites.replaceFirst(_fav2, '$_fav2$_fav22');

List<String> _rules(Map<String, String> files) =>
    checkFiles(files).map((violation) => violation.rule).toList();

void _expectClean(Map<String, String> files) {
  expect(checkFiles(files), isEmpty);
}

/// At least one violation, and all of them break the rule [name].
void _expectOnly(Map<String, String> files, String name) {
  final rules = _rules(files);
  expect(rules, isNotEmpty);
  expect(rules, everyElement(startsWith('$name:')));
}

void main() {
  test('the fixture project is clean', () {
    _expectClean(_project());
  });

  test('reads files with CRLF line endings', () {
    _expectClean({
      for (final MapEntry(key: path, value: content) in _project().entries)
        path: content.replaceAll('\n', '\r\n'),
    });
  });

  group('format', () {
    test('a bold item that is not an ID passes', () {
      _expectClean(_project());
    });

    test('rejects an ID without a sentence after it', () {
      _expectOnly(
        _brokenFav2('**FAV-2** A guest', '**FAV-2**A guest'),
        'format',
      );
    });

    test('rejects a lowercase ID and an ID without a hyphen', () {
      _expectOnly(_brokenFav2('**FAV-2**', '**fav-2**'), 'format');
      _expectOnly(_brokenFav2('**FAV-2**', '**FAV2**'), 'format');
    });

    test('rejects a number with a leading zero', () {
      _expectOnly(_brokenFav2('**FAV-2**', '**FAV-02**'), 'format');
    });

    test('rejects a scenario without an ID', () {
      _expectOnly(_brokenFav2('**FAV-2.1** WHEN', 'WHEN'), 'format');
    });

    test('rejects a scenario ID of another requirement', () {
      expect(_rules(_brokenFav2('**FAV-2.1**', '**FAV-1.2**')), [
        'format: FAV-1.2 is not a scenario of FAV-2',
      ]);
    });

    test('rejects a scenario number with a leading zero', () {
      _expectOnly(_brokenFav2('**FAV-2.1**', '**FAV-2.01**'), 'format');
    });
  });

  group('prefix', () {
    test('rejects a second prefix in one file', () {
      _expectOnly(
        _project({_favPath: _favorites.replaceAll('FAV-2', 'CHR-2')}),
        'prefix',
      );
    });

    test('rejects a prefix used by two files', () {
      final files = _project({
        _chrPath: _characters.replaceFirst('**CHR-1**', '**FAV-3**'),
      });
      expect(
        _rules(files),
        // Files are read in path order, and `characters.md` sorts first.
        contains('prefix: FAV is already used by $_chrPath'),
      );
    });

    test('rejects SCR as a requirement prefix', () {
      _expectOnly(
        _project({_chrPath: _characters.replaceAll('CHR-1', 'SCR-2')}),
        'prefix',
      );
    });
  });

  group('scenario', () {
    test('joins a scenario continued on the next line', () {
      _expectClean(_project());
    });

    test('rejects a requirement without nested items', () {
      _expectOnly(
        _project({
          _chrPath: _characters.replaceFirst(
            '  - **CHR-1.1** WHEN the list opens THEN characters are shown\n',
            '',
          ),
        }),
        'scenario',
      );
    });

    test('accepts GIVEN … THEN without WHEN', () {
      _expectClean(
        _project({
          _chrPath: _characters.replaceFirst(
            'WHEN the list opens THEN',
            'GIVEN an open list THEN',
          ),
        }),
      );
    });

    test('rejects a scenario that starts with neither WHEN nor GIVEN', () {
      expect(
        _rules(
          _project({
            _chrPath: _characters.replaceFirst(
              'WHEN the list',
              'When the list',
            ),
          }),
        ),
        [
          'scenario: CHR-1.1 starts with WHEN or GIVEN and has a THEN, after '
              'the WHEN when it has one',
        ],
      );
    });

    test('rejects an item without THEN, or with THEN before WHEN', () {
      _expectOnly(
        _project({
          _chrPath: _characters.replaceFirst(
            'THEN characters',
            'and characters',
          ),
        }),
        'scenario',
      );
      _expectOnly(
        _project({
          _chrPath: _characters.replaceFirst(
            'WHEN the list opens THEN characters are shown',
            'THEN characters are shown WHEN the list opens',
          ),
        }),
        'scenario',
      );
    });
  });

  group('screen', () {
    test('rejects a screen without a Design line', () {
      _expectOnly(_favoritesWith('- Design: pending\n', ''), 'screen');
    });

    test('rejects a screen heading at another level', () {
      _expectOnly(
        _favoritesWith('### SCR-1 Favorites', '## SCR-1 Favorites'),
        'screen',
      );
    });
  });

  group('duplicate', () {
    test('rejects a requirement ID defined twice', () {
      final files = _favoritesWith('**FAV-2**', '**FAV-1**');
      expect(
        _rules(files),
        contains('duplicate: FAV-1 is already defined at $_favPath:5'),
      );
    });

    test('rejects a screen defined in two files', () {
      final files = _project({
        _chrPath: _characters.replaceFirst(
          'Retired: none',
          '### SCR-1 Characters\n\n- Design: pending\n\nRetired: none',
        ),
      });
      _expectOnly(files, 'duplicate');
    });

    test('rejects a scenario ID defined twice', () {
      final files = _favoritesWith(
        _fav2,
        '$_fav2${_fav22.replaceFirst('2.2', '2.1')}',
      );
      expect(_rules(files), [
        'duplicate: FAV-2.1 is already defined at $_favPath:9',
      ]);
    });
  });

  group('retired', () {
    test('accepts retired IDs of the file and of screens', () {
      _expectClean(_favoritesWith('Retired: none', 'Retired: FAV-3, SCR-2'));
    });

    test('rejects a file without a Retired line', () {
      _expectOnly(_favoritesWith('Retired: none\n', ''), 'retired');
    });

    test('rejects a second Retired line and one that is not last', () {
      _expectOnly(
        _favoritesWith('## Dialogs', 'Retired: none\n\n## Dialogs'),
        'retired',
      );
      _expectOnly(
        _favoritesWith('Retired: none', 'Retired: none\n\nMore text.'),
        'retired',
      );
    });

    test('rejects a value that is not an ID', () {
      _expectOnly(
        _favoritesWith('Retired: none', 'Retired: FAV-3, old'),
        'retired',
      );
      _expectOnly(_favoritesWith('Retired: none', 'Retired:'), 'retired');
    });

    test('rejects a retired ID that is still defined', () {
      _expectOnly(_favoritesWith('Retired: none', 'Retired: FAV-2'), 'retired');
    });

    test('accepts a retired scenario ID of a defined requirement', () {
      _expectClean(_favoritesWith('Retired: none', 'Retired: FAV-2.2'));
    });

    test('rejects a retired scenario ID that is still defined', () {
      expect(_rules(_favoritesWith('Retired: none', 'Retired: FAV-2.1')), [
        startsWith('retired: FAV-2.1 is retired but defined at $_favPath:9'),
      ]);
    });

    test('rejects a retired scenario ID of an undefined requirement', () {
      expect(_rules(_favoritesWith('Retired: none', 'Retired: FAV-3.1')), [
        'retired: FAV-3.1: its requirement FAV-3 is not defined; a retired '
            'requirement retires its scenarios',
      ]);
    });

    test('a retired requirement retires its scenarios', () {
      final files = _favoritesWith(_fav2, '')
        ..[_favPath] = _favorites
            .replaceFirst(_fav2, '')
            .replaceFirst('Retired: none', 'Retired: FAV-2');
      expect(_rules({...files, 'README.md': 'See FAV-2.1.\n'}), [
        'reference: FAV-2.1 is retired',
      ]);
    });

    test('rejects a retired ID of another prefix', () {
      _expectOnly(_favoritesWith('Retired: none', 'Retired: CHR-2'), 'retired');
    });

    test('accepts retired IDs of a prefix that no file uses any more', () {
      _expectClean(
        _favoritesWith('Retired: none', 'Retired: FAV-3, OLD-1, OLD-2'),
      );
    });
  });

  group('gap', () {
    test('rejects a removed requirement that was not retired', () {
      final files = _favoritesWith(_fav1, '');
      expect(_rules(files), [
        'gap: FAV-1 is neither defined nor retired; a removed ID goes to the '
            'Retired line of its file',
      ]);
    });

    test('rejects a missing screen number', () {
      _expectOnly(_favoritesWith('### SCR-1', '### SCR-2'), 'gap');
    });

    test('rejects a missing scenario number', () {
      final files = _favoritesWith(
        _fav2,
        '$_fav2${_fav22.replaceFirst('2.2', '2.3')}',
      );
      expect(_rules(files), [
        'gap: FAV-2.2 is neither defined nor retired; a removed scenario ID '
            'goes to the Retired line of its file',
      ]);
    });

    test('accepts a removed scenario that was retired', () {
      _expectClean(
        _project({
          _favPath: _favorites
              .replaceFirst(_fav2, '$_fav2${_fav22.replaceFirst('2.2', '2.3')}')
              .replaceFirst('Retired: none', 'Retired: FAV-2.2'),
        }),
      );
    });

    test('accepts a removed requirement that was retired', () {
      _expectClean(
        _favoritesWith(_fav2, '').map(
          (path, content) => MapEntry(
            path,
            path == _favPath
                ? content.replaceFirst('Retired: none\n', 'Retired: FAV-2\n')
                : content,
          ),
        ),
      );
    });
  });

  group('removed', () {
    const fav2 = _fav2;
    const scr1 =
        '### SCR-1 Favorites\n\n- Route: `/favorites`.\n- Design: pending\n\n';
    const retiredNone = 'Retired: none';

    /// The fixture project with FAV-2 removed and retired.
    Map<String, String> fav2Retired() => _project({
      _favPath: _favorites
          .replaceFirst(fav2, '')
          .replaceFirst(retiredNone, 'Retired: FAV-2'),
    });

    List<String> removed(Map<String, String> base, Map<String, String> files) =>
        checkFiles(
          files,
          baseFiles: base,
          baseName: 'develop',
        ).map((violation) => violation.rule).toList();

    String definedMessage(String id) =>
        'removed: $id is defined in develop but neither defined nor retired; '
        'add it to the Retired line of its file';
    String retiredMessage(String id) =>
        'removed: $id is retired in develop; a retired ID stays on the '
        'Retired line and is never reused';

    test('passes when the base equals the current spec', () {
      expect(removed(_project(), _project()), isEmpty);
    });

    test('passes when a requirement is added', () {
      final files = _favoritesWith(
        '## Dialogs',
        '- **FAV-3** A user can share a favorite.\n'
            '  - **FAV-3.1** WHEN the user taps share THEN the share sheet '
            'opens\n\n'
            '## Dialogs',
      );
      expect(removed(_project(), files), isEmpty);
    });

    test('passes when a removed requirement is retired', () {
      expect(removed(_project(), fav2Retired()), isEmpty);
    });

    test('rejects the highest requirement removed without retiring it', () {
      final files = _favoritesWith(fav2, '');
      expect(checkFiles(files), isEmpty, reason: 'gap alone misses it');

      final violations = checkFiles(
        files,
        baseFiles: _project(),
        baseName: 'develop',
      );
      expect(violations.map((violation) => violation.rule), [
        definedMessage('FAV-2'),
        definedMessage('FAV-2.1'),
      ]);
      for (final violation in violations) {
        expect(violation.path, _favPath);
        expect(
          violation.line,
          files[_favPath]!.split('\n').indexOf(retiredNone) + 1,
        );
      }
    });

    test('rejects a middle requirement removed without retiring it', () {
      final files = _favoritesWith(_fav1, '');
      expect(removed(_project(), files), contains(definedMessage('FAV-1')));
    });

    test('rejects the highest scenario removed without retiring it', () {
      final base = _project({_favPath: _favoritesWithFav22()});
      expect(checkFiles(_project()), isEmpty, reason: 'gap alone misses it');

      expect(removed(base, _project()), [definedMessage('FAV-2.2')]);
    });

    test('passes when a removed scenario is retired', () {
      final base = _project({_favPath: _favoritesWithFav22()});
      final files = _favoritesWith(retiredNone, 'Retired: FAV-2.2');

      expect(removed(base, files), isEmpty);
    });

    test('rejects a retired scenario ID dropped from the Retired line', () {
      final base = _favoritesWith(retiredNone, 'Retired: FAV-2.2');

      expect(removed(base, _project()), [retiredMessage('FAV-2.2')]);
    });

    test('rejects a retired ID that is defined again', () {
      final violations = checkFiles(
        _project(),
        baseFiles: fav2Retired(),
        baseName: 'develop',
      );
      expect(violations.map((violation) => violation.rule), [
        retiredMessage('FAV-2'),
      ]);
      expect(violations.single.path, _favPath);
    });

    test('rejects a retired ID dropped from the Retired line', () {
      final base = _favoritesWith(retiredNone, 'Retired: FAV-3');
      expect(removed(base, _project()), [retiredMessage('FAV-3')]);
    });

    test('rejects a screen removed without retiring it', () {
      final files = _favoritesWith(scr1, '');
      expect(checkFiles(files), isEmpty, reason: 'gap alone misses it');
      final violations = checkFiles(
        files,
        baseFiles: _project(),
        baseName: 'develop',
      );
      expect(violations.map((violation) => violation.rule), [
        definedMessage('SCR-1'),
      ]);
      expect(violations.single.path, _favPath);
    });

    test('reports a screen of a deleted file at the first behavior file', () {
      final violations = checkFiles(
        _withTests({_chrPath: _characters}),
        baseFiles: _project(),
        baseName: 'develop',
      );
      expect(violations.map((violation) => violation.rule), [
        definedMessage('SCR-1'),
      ]);
      expect(violations.single.path, _chrPath);
    });

    test('rejects a retired screen that is defined again', () {
      final base = _favoritesWith(retiredNone, 'Retired: SCR-2');
      final files = _project({
        _chrPath: _characters.replaceFirst(
          retiredNone,
          '### SCR-2 Characters\n\n- Design: pending\n\n$retiredNone',
        ),
      });
      expect(removed(base, files), [retiredMessage('SCR-2')]);
    });

    test('ignores a prefix that no behavior file uses any more', () {
      expect(removed(_project(), _withTests({_favPath: _favorites})), isEmpty);
    });

    test('passes when a screen moves to another behavior file', () {
      final files = _favoritesWith(scr1, '');
      files[_chrPath] = _characters.replaceFirst(
        retiredNone,
        '$scr1$retiredNone',
      );
      expect(removed(_project(), files), isEmpty);
    });
  });

  group('test count', () {
    const extraTests =
        "test('FAV-1.1: adds', () {});\n"
        "test('FAV-1.1, FAV-2.1: both', () {});\n";

    List<String> counted(
      Map<String, String> base,
      Map<String, String> files, {
      List<String> records = const [],
    }) => checkFiles(
      files,
      baseFiles: base,
      baseName: 'develop',
      testRecords: records,
    ).map((violation) => violation.rule).toList();

    test('passes when a test moves to another file', () {
      expect(
        counted(
          _project({'test/a_test.dart': extraTests}),
          _project({'test/b_test.dart': extraTests}),
        ),
        isEmpty,
      );
    });

    test('rejects a removed test at its scenario', () {
      final violations = checkFiles(
        _project(),
        baseFiles: _project({'test/a_test.dart': extraTests}),
        baseName: 'develop',
      );

      expect(violations.map((violation) => violation.rule), [
        'test count: FAV-1.1 is named by 1 test(s) in test/ and by 3 in '
            'develop; record why under "Test changes" in change-plan.md, or '
            'in a Test-change: trailer (doc/workflow.md, Changes)',
        startsWith(
          'test count: FAV-2.1 is named by 1 test(s) in test/ and by '
          '2 in develop;',
        ),
      ]);
      expect(violations.first.path, _favPath);
      expect(violations.first.line, 6);
    });

    test('a record that names the scenario ID allows the drop', () {
      expect(
        counted(
          _project({'test/a_test.dart': extraTests}),
          _project(),
          records: [
            "- `test/a_test.dart`: 'FAV-1.1: adds' removed: a duplicate",
            'FAV-2.1 has one test left',
          ],
        ),
        isEmpty,
      );
    });

    test('ignores a scenario that is no longer defined', () {
      final files = _project({
        _favPath: _favorites
            .replaceFirst(_fav2, '')
            .replaceFirst('Retired: none', 'Retired: FAV-2'),
      });

      expect(
        counted(_project(), files),
        isNot(contains(startsWith('test count:'))),
      );
    });

    test('runs only with a base', () {
      _expectClean(_project());
    });
  });

  group('tests commit', () {
    test('rejects a changed file of the tests commit', () {
      final rules = checkFiles(
        _project(),
        testsCommitChanges: {'test/a_test.dart': 'abc1234'},
      ).map((violation) => violation.rule);

      expect(rules, [
        'tests commit: test/a_test.dart belongs to the tests commit abc1234 '
            'and changed since; record why under "Test changes" in '
            'change-plan.md, or in a Test-change: trailer (doc/workflow.md, '
            'Changes)',
      ]);
    });

    test('a record that names the path allows the change', () {
      expect(
        checkFiles(
          _project(),
          testsCommitChanges: {'test/a_test.dart': 'abc1234'},
          testRecords: ['- `test/a_test.dart`: the import of a moved helper'],
        ),
        isEmpty,
      );
    });
  });

  group('records', () {
    test('isRecorded matches a whole ID, not a longer one', () {
      expect(isRecorded('FAV-1.1', ['(FAV-1.1).']), isTrue);
      expect(isRecorded('FAV-1.1', ['FAV-1.10 moved']), isFalse);
      expect(isRecorded('FAV-1.1', ['XFAV-1.1 moved']), isFalse);
      expect(isRecorded('FAV-1.1', ['FAV-1.1.2']), isFalse);
    });

    test('isRecorded matches a path and a name across line breaks', () {
      expect(isRecorded('test/a_test.dart', ['`test/a_test.dart`:']), isTrue);
      expect(isRecorded('a_test.dart', ['test/b_a_test.dart']), isFalse);
      expect(
        isRecorded('FAV-1.1: a long name', ["'FAV-1.1: a long\n    name'"]),
        isTrue,
      );
    });

    test('markdownSection reads up to the next heading of its level', () {
      const plan =
          '# Plan\n\n## Test changes\n\n- one\n\n### Detail\n\ntwo\n\n'
          '## Not red\n\nthree\n';

      expect(
        markdownSection(plan, 'Test changes'),
        '\n- one\n\n### Detail\n\ntwo\n',
      );
      expect(markdownSection(plan, 'Not red'), '\nthree\n');
      expect(markdownSection(plan, 'Missing'), isNull);
    });
  });

  group('reference', () {
    test('accepts defined IDs and tokens of unknown prefixes', () {
      _expectClean(
        _project({
          'README.md': 'See FAV-2, FAV-2.1, SCR-1 and CHR-1. UTF-8, SHA-256.\n',
          'lib/a.dart': '/// Rule CHR-1.1.\n',
        }),
      );
    });

    test('rejects an undefined ID', () {
      expect(_rules(_project({'CLAUDE.md': 'Like FAV-9.\n'})), [
        'reference: FAV-9 is not defined in doc/spec/behavior',
      ]);
    });

    test('rejects an undefined scenario ID', () {
      expect(_rules(_project({'CLAUDE.md': 'Like FAV-2.9.\n'})), [
        'reference: FAV-2.9 is not defined in doc/spec/behavior',
      ]);
    });

    test('rejects a retired ID outside the Retired line', () {
      final files = _favoritesWith('Retired: none', 'Retired: FAV-3');
      expect(_rules({...files, 'lib/a.dart': '// FAV-3\n'}), [
        'reference: FAV-3 is retired',
      ]);
    });
  });

  group('test name', () {
    test('accepts "<scenario ID>: <behavior>"', () {
      _expectClean(
        _project({
          'test/a_test.dart': "test('FAV-2.1: guest sees no toggle', () {});\n",
        }),
      );
    });

    test('accepts several scenario IDs separated by ", "', () {
      _expectClean(
        _project({
          'test/a_test.dart':
              "test('FAV-1.1, FAV-2.1, CHR-1.1: toggles', () {});\n",
        }),
      );
    });

    test('rejects a malformed ID list', () {
      _expectOnly(
        _project({
          'test/a_test.dart':
              "test('FAV-1.1,FAV-2.1: x', () {});\n"
              "test('FAV-1.1 FAV-2.1: x', () {});\n"
              "test('FAV-1.1, toggles', () {});\n"
              "test('FAV-1.1, FAV-2: x', () {});\n",
        }),
        'test name',
      );
    });

    test('rejects an ID without ": " after it', () {
      _expectOnly(
        _project({
          'test/a_test.dart':
              "test('FAV-2.1 guest sees no toggle', () {});\n"
              'test("FAV-1.1 - adds", () {});\n',
        }),
        'test name',
      );
    });

    test('rejects a requirement ID in a test or group name', () {
      expect(
        _rules(
          _project({
            'test/a_test.dart':
                "test('FAV-2: guest sees no toggle', () {});\n"
                "group('FAV-1, FAV-2: toggles', () {});\n",
          }),
        ),
        [
          'test name: "FAV-2" is not a scenario ID; name the scenarios the '
              "test checks ('FAV-2.1: …')",
          'test name: "FAV-1" is not a scenario ID; name the scenarios the '
              "test checks ('FAV-1.1: …')",
        ],
      );
    });

    test('checks only test files', () {
      _expectClean(_project({'lib/a.dart': "const a = 'FAV-2 text';\n"}));
    });
  });

  group('coverage', () {
    const uncoveredFav2 =
        "coverage: FAV-2.1 has no test named by it; add one ('FAV-2.1: …') or "
        'put it or FAV-2 on the Manual line';
    const fav2Untested = "test('FAV-1.1, CHR-1.1: covered', () {});\n";

    /// The fixture project with [tests] as its only test file.
    Map<String, String> withTests(String tests) =>
        _project({_fixtureTest: tests});

    test('reports a scenario without a test at its definition', () {
      final violations = checkFiles(withTests(fav2Untested));
      expect(violations.map((violation) => violation.rule), [uncoveredFav2]);
      expect(violations.single.path, _favPath);
      expect(violations.single.line, 9);
    });

    test('a group name with an ID list covers each ID', () {
      _expectClean(
        withTests("group('FAV-1.1, FAV-2.1, CHR-1.1: all', () {});\n"),
      );
    });

    test('an ID inside a name or outside test/ does not cover', () {
      final files = withTests(
        "${fav2Untested}test('adds FAV-2.1: twice', () {});\n",
      );
      expect(_rules(files), [uncoveredFav2]);
      expect(_rules({...files, 'lib/a.dart': "const a = 'FAV-2.1: x';\n"}), [
        uncoveredFav2,
      ]);
    });

    test('a test named by the requirement does not cover its scenarios', () {
      expect(
        _rules(withTests("${fav2Untested}test('FAV-2: guest', () {});\n")),
        containsAll([uncoveredFav2, startsWith('test name: "FAV-2"')]),
      );
    });

    test('a requirement on the Manual line covers its scenarios', () {
      _expectClean({
        ..._favoritesWith('Retired: none', 'Manual: FAV-2\n\nRetired: none'),
        _fixtureTest: fav2Untested,
      });
    });

    test('a scenario on the Manual line covers that scenario only', () {
      expect(
        _rules({
          ..._project({
            _favPath: _favoritesWithFav22().replaceFirst(
              'Retired: none',
              'Manual: FAV-2.1\n\nRetired: none',
            ),
          }),
          _fixtureTest: fav2Untested,
        }),
        [
          "coverage: FAV-2.2 has no test named by it; add one ('FAV-2.2: …') "
              'or put it or FAV-2 on the Manual line',
        ],
      );
    });

    test('a screen needs no test', () {
      expect(_project()[_fixtureTest], isNot(contains('SCR-1')));
      _expectClean(_project());
    });
  });

  group('manual', () {
    const allTested = "test('FAV-1.1, FAV-2.1, CHR-1.1: covered', () {});\n";
    const fav2Untested = "test('FAV-1.1, CHR-1.1: covered', () {});\n";
    const chr1Tested = "test('CHR-1.1: covered', () {});\n";

    /// The fixture project with [manual] right before the Retired line of the
    /// favorites file, and [tests] as its only test file.
    Map<String, String> withManual(
      String manual, {
      String tests = fav2Untested,
      String retired = 'Retired: none',
    }) => {
      ..._favoritesWith('Retired: none', '$manual\n\n$retired'),
      _fixtureTest: tests,
    };

    test('accepts IDs of the file right before the Retired line', () {
      _expectClean(withManual('Manual: FAV-2'));
      _expectClean(withManual('Manual: FAV-1, FAV-2', tests: chr1Tested));
    });

    test('accepts a scenario ID', () {
      _expectClean(withManual('Manual: FAV-2.1'));
    });

    test('rejects a scenario ID next to its requirement', () {
      expect(_rules(withManual('Manual: FAV-2, FAV-2.1')), [
        'manual: FAV-2.1 is already covered by FAV-2 on this line',
      ]);
    });

    test('rejects a second Manual line', () {
      expect(
        _rules(withManual('Manual: FAV-1\nManual: FAV-2', tests: chr1Tested)),
        [
          'manual: the Manual line comes right before the Retired line',
          'manual: one Manual line per file',
        ],
      );
    });

    test('rejects a Manual line that is not right before Retired', () {
      expect(
        _rules({
          ..._favoritesWith('## Dialogs', 'Manual: FAV-2\n\n## Dialogs'),
          _fixtureTest: fav2Untested,
        }),
        ['manual: the Manual line comes right before the Retired line'],
      );
    });

    test('rejects an empty value, none and a token that is not an ID', () {
      const value =
          'manual: "Manual: <IDs>"; omit the line when there are none';
      expect(_rules(withManual('Manual:', tests: allTested)), [value]);
      expect(_rules(withManual('Manual: none', tests: allTested)), [value]);
      expect(_rules(withManual('Manual: FAV-2, later')), [
        'manual: "later" is not an ID',
      ]);
    });

    test('rejects an ID of another prefix', () {
      expect(_rules(withManual('Manual: FAV-2, CHR-1')), [
        'manual: CHR-1 does not belong to this file',
      ]);
    });

    test(
      'rejects an undefined or retired ID once, not also as a reference',
      () {
        expect(_rules(withManual('Manual: FAV-2, FAV-3')), [
          'manual: FAV-3 is not defined',
        ]);
        expect(
          _rules(withManual('Manual: FAV-2, FAV-3', retired: 'Retired: FAV-3')),
          ['manual: FAV-3 is retired'],
        );
      },
    );

    test('rejects an ID listed twice', () {
      expect(_rules(withManual('Manual: FAV-2, FAV-2')), [
        'manual: FAV-2 is listed twice',
      ]);
    });

    test('rejects a requirement with a test of one of its scenarios', () {
      expect(_rules(withManual('Manual: FAV-2', tests: allTested)), [
        'manual: FAV-2 has a test at $_fixtureTest:1; remove it from the '
            'Manual line',
      ]);
    });

    test('rejects a scenario ID that has a test', () {
      expect(_rules(withManual('Manual: FAV-2.1', tests: allTested)), [
        'manual: FAV-2.1 has a test at $_fixtureTest:1; remove it from the '
            'Manual line',
      ]);
    });
  });

  group('decision', () {
    const template = 'doc/decision/_template.md';
    const adr = 'doc/decision/ADR-001-first-choice.md';
    const adrText = '# ADR-001: First choice\n\n- Status: Accepted\n';

    Map<String, String> withDecisions(Map<String, String> decisions) =>
        _project({template: '# <ID>: <decision>\n', ...decisions});

    test('accepts the template and an ADR', () {
      _expectClean(withDecisions({adr: adrText}));
    });

    test('rejects a file with another name', () {
      _expectOnly(
        withDecisions({'doc/decision/notes.md': '# Notes\n'}),
        'decision',
      );
      _expectOnly(
        withDecisions({'doc/decision/ADR-001-First-Choice.md': adrText}),
        'decision',
      );
    });

    test('rejects an ID with another prefix', () {
      _expectOnly(
        withDecisions({
          'doc/decision/XADR-001-first-choice.md': '# XADR-001: First\n',
        }),
        'decision',
      );
    });

    test('rejects a file in another subfolder', () {
      _expectOnly(
        withDecisions({'doc/decision/other/ADR-001-first-choice.md': adrText}),
        'decision',
      );
    });

    test('rejects a number that is not three digits, or is zero', () {
      _expectOnly(
        withDecisions({'doc/decision/ADR-1-first-choice.md': adrText}),
        'decision',
      );
      _expectOnly(
        withDecisions({
          'doc/decision/ADR-0001-first-choice.md': '# ADR-0001: First\n',
        }),
        'decision',
      );
      _expectOnly(
        withDecisions({
          'doc/decision/ADR-000-first-choice.md': '# ADR-000: First\n',
        }),
        'decision',
      );
    });

    test('rejects a heading with another ID', () {
      _expectOnly(
        withDecisions({adr: adrText.replaceFirst('ADR-001', 'ADR-002')}),
        'decision',
      );
    });

    test('rejects a missing heading and a heading without text', () {
      _expectOnly(withDecisions({adr: 'Status: Accepted\n'}), 'decision');
      _expectOnly(withDecisions({adr: '# ADR-001: \n'}), 'decision');
      _expectOnly(withDecisions({adr: ''}), 'decision');
    });

    test('rejects an ID used by two files', () {
      const second = 'doc/decision/ADR-001-second-choice.md';
      expect(_rules(withDecisions({adr: adrText, second: adrText})), [
        'decision: ADR-001 is already used by $adr',
      ]);
    });
  });

  group('link', () {
    test('accepts existing files, folders and headings', () {
      _expectClean(
        _project({
          'README.md':
              '[a]($_chrPath) [b](doc/spec/behavior/) '
              '[c]($_favPath#scr-1-favorites) [d](#notes) [e](#notes-1)\n'
              '[f](doc/guide.md#2-rename-with-toolinit_projectdart)\n'
              '\n## Notes\n\n## Notes\n',
          'doc/guide.md':
              '# Guide\n\n## 2. Rename with `tool/init_project.dart`\n',
        }),
      );
    });

    test('skips external links, inline code and code blocks', () {
      _expectClean(
        _project({
          'README.md':
              '[a](https://example.com/x.md) [b](mailto:a@b.c)\n'
              '`[c](missing.md)`\n'
              '```\n[d](missing.md)\n```\n',
        }),
      );
    });

    test('rejects a missing file and a link out of the project', () {
      expect(_rules(_project({'doc/a.md': '[a](b.md) [c](../../x.md)\n'})), [
        'link: b.md does not exist',
        'link: ../../x.md does not exist',
      ]);
    });

    test('rejects a missing heading', () {
      expect(_rules(_project({'README.md': '[a]($_chrPath#nope)\n'})), [
        'link: $_chrPath has no heading #nope',
      ]);
    });
  });

  group('isChecked', () {
    test('reads docs, README, CLAUDE and own Dart code', () {
      for (final path in [
        'README.md',
        'CLAUDE.md',
        'doc/README.md',
        'doc/spec/behavior/characters.md',
        'lib/app/app.dart',
        'test/a_test.dart',
        'tool/check_architecture.dart',
      ]) {
        expect(isChecked(path), isTrue, reason: path);
      }
    });

    test('skips change folders, generated code and its own files', () {
      for (final path in [
        'doc/change/2026-01-01-x/proposal.md',
        'doc/design/screen/a.webp',
        'lib/a.g.dart',
        'lib/a.freezed.dart',
        'lib/a.config.dart',
        'test/a.mocks.dart',
        'lib/l10n/gen/app_localizations.dart',
        'tool/check_spec.dart',
        'test/tool/check_spec_test.dart',
        'android/app/a.dart',
      ]) {
        expect(isChecked(path), isFalse, reason: path);
      }
    });

    test('skips never-read files', () {
      for (final path in ['lib/app/config/.env.dart', 'doc/.env.md']) {
        expect(isChecked(path), isFalse, reason: path);
      }
    });
  });

  group('devices', () {
    const product = 'doc/spec/product.md';
    String table(String rows) =>
        '# Product\n\n## Devices\n\n| Device | Orientations |\n|---|---|\n'
        '$rows\n## Localization\n';
    final phone = table('| phone | portrait, landscape |\n');
    String pbxproj(String family) =>
        'a = {\n\tTARGETED_DEVICE_FAMILY = $family;\n};\n'
        'b = {\n\tTARGETED_DEVICE_FAMILY = $family;\n};\n';
    String plist(Map<String, List<String>> arrays) => [
      '<plist><dict>',
      for (final MapEntry(:key, :value) in arrays.entries) ...[
        '<key>$key</key>',
        '<array>',
        for (final orientation in value)
          '<string>UIInterfaceOrientation$orientation</string>',
        '</array>',
      ],
      '</dict></plist>',
      '',
    ].join('\n');
    const iphone = ['Portrait', 'LandscapeLeft', 'LandscapeRight'];
    const ipad = [
      'Portrait',
      'PortraitUpsideDown',
      'LandscapeLeft',
      'LandscapeRight',
    ];
    String manifest([String lock = '']) =>
        '<manifest>\n<activity android:name=".MainActivity"$lock>\n'
        '</activity>\n</manifest>\n';

    List<String> devices({
      String productMd = '',
      String family = '1',
      Map<String, List<String>> arrays = const {
        'UISupportedInterfaceOrientations': iphone,
      },
      String lock = '',
      Map<String, String> lib = const {},
      Map<String, String>? platform,
    }) => [
      for (final violation in checkFiles(
        _project({product: productMd.isEmpty ? phone : productMd, ...lib}),
        platformFiles:
            platform ??
            {
              'ios/Runner.xcodeproj/project.pbxproj': pbxproj(family),
              'ios/Runner/Info.plist': plist(arrays),
              'android/app/src/main/AndroidManifest.xml': manifest(lock),
            },
      ))
        '${violation.path}:${violation.line}: ${violation.rule}',
    ];

    test('is clean when the platform settings match a phone', () {
      expect(devices(), isEmpty);
    });

    test('is skipped without product.md', () {
      expect(checkFiles(_project()), isEmpty);
    });

    test('reports a malformed table and checks nothing else', () {
      expect(devices(productMd: table('| watch | portrait |\n'), family: '9'), [
        startsWith('doc/spec/product.md:7: devices: unknown device "watch"'),
      ]);
    });

    test('reports a device family of iPad on a phone', () {
      expect(devices(family: '"1,2"'), [
        startsWith(
          'ios/Runner.xcodeproj/project.pbxproj:2: devices: '
          'TARGETED_DEVICE_FAMILY is 1,2, the declared devices need 1',
        ),
        startsWith('ios/Runner.xcodeproj/project.pbxproj:5: devices:'),
      ]);
    });

    test('accepts phone and tablet with both lists and family 1,2', () {
      expect(
        devices(
          productMd: table(
            '| phone | portrait, landscape |\n| tablet | portrait, landscape |\n',
          ),
          family: '"1,2"',
          arrays: const {
            'UISupportedInterfaceOrientations': iphone,
            'UISupportedInterfaceOrientations~ipad': ipad,
          },
        ),
        isEmpty,
      );
    });

    test('reports an iPad list without a tablet and a missing iPhone list', () {
      expect(
        devices(arrays: const {'UISupportedInterfaceOrientations~ipad': ipad}),
        [
          startsWith(
            'ios/Runner/Info.plist:1: devices: no '
            'UISupportedInterfaceOrientations; list',
          ),
          startsWith(
            'ios/Runner/Info.plist:2: devices: '
            'UISupportedInterfaceOrientations~ipad lists orientations of a '
            'device that is not declared',
          ),
        ],
      );
    });

    test('reports an iPhone list that differs from the declaration', () {
      expect(
        devices(
          productMd: table('| phone | portrait |\n'),
          lock: ' android:screenOrientation="portrait"',
        ),
        [
          startsWith(
            'ios/Runner/Info.plist:2: devices: '
            'UISupportedInterfaceOrientations lists',
          ),
        ],
      );
    });

    test('needs the Android lock for one orientation and none for two', () {
      expect(
        devices(
          productMd: table('| phone | portrait |\n'),
          arrays: const {
            'UISupportedInterfaceOrientations': ['Portrait'],
          },
        ),
        [
          startsWith(
            'android/app/src/main/AndroidManifest.xml:1: devices: the '
            'activity needs android:screenOrientation="portrait"',
          ),
        ],
      );
      expect(devices(lock: ' android:screenOrientation="portrait"'), [
        startsWith(
          'android/app/src/main/AndroidManifest.xml:2: devices: '
          'android:screenOrientation locks an orientation',
        ),
      ]);
    });

    test('reports setPreferredOrientations in lib code only', () {
      expect(
        devices(
          lib: const {
            'lib/app/app.dart':
                '// setPreferredOrientations\nvoid f() {\n'
                '  SystemChrome.setPreferredOrientations([]);\n}\n',
          },
        ),
        [startsWith('lib/app/app.dart:3: devices: setPreferredOrientations')],
      );
    });

    test('reports missing platform files', () {
      expect(devices(platform: const {}), hasLength(3));
    });
  });

  group('pin', () {
    const techStackPath = 'doc/spec/tech-stack.md';

    const techStack =
        '# Tech Stack\n\n## 4. Verified toolchain\n\n'
        '| Tool | Version | Set by |\n|---|---|---|\n'
        '| Flutter | 3.50.2 | `.fvmrc` |\n| Dart | 3.14.2 | Flutter |\n\n'
        '## 5. Compatibility notes\n\n| Flutter | 3.0.0 | outside |\n';

    /// The pin violations for [fvmrc]; [doc] is the tech-stack.md of the
    /// project, or none when null.
    List<String> pin(String? fvmrc, {String? doc = techStack}) => [
      for (final violation in checkFiles(
        _project({techStackPath: ?doc}),
        readFvmrc: () => fvmrc,
      ))
        '${violation.path}:${violation.line}: ${violation.rule}',
    ];

    test('is clean when .fvmrc pins the version of the Flutter row', () {
      expect(pin('{"flutter": "3.50.2"}'), isEmpty);
    });

    test('runs only with a reader of .fvmrc', () {
      expect(checkFiles(_project({techStackPath: techStack})), isEmpty);
    });

    test('checks .fvmrc without tech-stack.md, but compares no table', () {
      expect(pin('{"flutter": "3.51.0"}', doc: null), isEmpty);
      expect(pin(null, doc: null), [startsWith('.fvmrc:1: pin: no .fvmrc;')]);
      expect(pin('{"flutter": "stable", "cachePath": "/x"}', doc: null), [
        startsWith('.fvmrc:1: pin: .fvmrc sets "cachePath"'),
        startsWith('.fvmrc:1: pin: .fvmrc names Flutter "stable"'),
      ]);
    });

    test('reports a missing .fvmrc', () {
      expect(pin(null), [startsWith('.fvmrc:1: pin: no .fvmrc;')]);
    });

    test('reports every key outside the allowed ones', () {
      expect(
        pin(
          '{\n  "flutter": "3.50.2",\n  "flavors": {"prod": "stable"},\n'
          '  "flutterUrl": "https://example.com/flutter.git",\n'
          '  "cachePath": "/tmp/fvm"\n}\n',
        ),
        [
          startsWith(
            '.fvmrc:3: pin: .fvmrc sets "flavors", which is not one of '
            'flutter, updateVscodeSettings,',
          ),
          startsWith('.fvmrc:4: pin: .fvmrc sets "flutterUrl", which is not'),
          startsWith('.fvmrc:5: pin: .fvmrc sets "cachePath", which is not'),
        ],
      );
    });

    test('reports a key outside the allowed ones next to a bad version', () {
      expect(pin('{"flavors": {}, "flutter": "stable"}'), [
        startsWith('.fvmrc:1: pin: .fvmrc sets "flavors"'),
        startsWith('.fvmrc:1: pin: .fvmrc names Flutter "stable"'),
      ]);
      expect(pin('{"flutterUrl": "https://example.com/flutter.git"}'), [
        startsWith('.fvmrc:1: pin: .fvmrc sets "flutterUrl"'),
        startsWith('.fvmrc:1: pin: .fvmrc has no "flutter" version'),
      ]);
    });

    test('accepts the FVM settings that do not touch the SDK', () {
      expect(
        pin(
          '{"flutter": "3.50.2", "updateVscodeSettings": false, '
          '"updateGitIgnore": false, "updateMelosSettings": false, '
          '"runPubGetOnSdkChanges": false}',
        ),
        isEmpty,
      );
    });

    test('reports a channel or a range instead of an exact release', () {
      for (final version in ['stable', 'beta', '3.50', '3.50.x', '^3.50.2']) {
        expect(pin('{\n  "flutter": "$version"\n}\n'), [
          startsWith(
            '.fvmrc:2: pin: .fvmrc names Flutter "$version", not an exact '
            'release',
          ),
        ], reason: version);
      }
    });

    test('reports a pin that differs from the Flutter row', () {
      expect(pin('{"flutter": "3.51.0"}'), [
        '.fvmrc:1: pin: .fvmrc pins Flutter 3.51.0, the Verified toolchain '
            'table of doc/spec/tech-stack.md lists 3.50.2: move both in the '
            'same change (doc/guide/setup.md, FVM)',
      ]);
    });

    test('reports a file that is not JSON or names no version', () {
      expect(pin('stable'), [startsWith('.fvmrc:1: pin: .fvmrc is not JSON')]);
      for (final fvmrc in ['{}', '{"flutter": 3}', '["3.50.2"]']) {
        expect(pin(fvmrc), [
          startsWith('.fvmrc:1: pin: .fvmrc has no "flutter" version'),
        ], reason: fvmrc);
      }
    });

    test('reports a missing section or Flutter row', () {
      expect(pin('{"flutter": "3.50.2"}', doc: '# Tech Stack\n'), [
        startsWith('doc/spec/tech-stack.md:1: pin: no "Verified toolchain"'),
      ]);
      expect(
        pin(
          '{"flutter": "3.50.2"}',
          doc: techStack.replaceFirst('| Flutter | 3.50.2 | `.fvmrc` |\n', ''),
        ),
        [
          'doc/spec/tech-stack.md:3: pin: the Verified toolchain table has no '
              'Flutter row',
        ],
      );
    });
  });

  group('run', () {
    late Directory root;

    // A project scan always runs the pin rule, so every project has a pin.
    setUp(() {
      root = Directory.systemTemp.createTempSync('check_spec');
      File('${root.path}/.fvmrc').writeAsStringSync('{"flutter": "3.50.2"}');
    });
    tearDown(() => root.deleteSync(recursive: true));

    void writeFiles(Map<String, String> files) {
      for (final MapEntry(key: path, value: content) in files.entries) {
        File('${root.path}/$path')
          ..createSync(recursive: true)
          ..writeAsStringSync(content);
      }
    }

    test('returns 0 for a project without violations', () {
      writeFiles(_project({'README.md': '[a]($_favPath)\n'}));
      final out = StringBuffer();

      expect(run(root, out), 0);
      expect(out.toString(), contains('No spec violations.'));
    });

    test('reads the platform files for the devices rule', () {
      writeFiles(
        _project({
          'doc/spec/product.md':
              '# Product\n\n## Devices\n\n| Device | Orientations |\n'
              '|---|---|\n| phone | portrait |\n',
          'ios/Runner.xcodeproj/project.pbxproj':
              'TARGETED_DEVICE_FAMILY = 1;\n',
          'ios/Runner/Info.plist':
              '<key>UISupportedInterfaceOrientations</key>\n<array>\n'
              '<string>UIInterfaceOrientationPortrait</string>\n</array>\n',
          'android/app/src/main/AndroidManifest.xml': '<activity>\n',
        }),
      );
      final out = StringBuffer();

      expect(run(root, out), 1);
      expect(
        out.toString(),
        contains(
          'android/app/src/main/AndroidManifest.xml:1: devices: the activity '
          'needs android:screenOrientation="portrait"',
        ),
      );
      expect(out.toString(), contains('1 spec violation(s).'));
    });

    test('reads .fvmrc for the pin rule', () {
      writeFiles(
        _project({
          '.fvmrc': '{"flutter": "stable"}',
          'doc/spec/tech-stack.md':
              '# Tech Stack\n\n## Verified toolchain\n\n'
              '| Tool | Version | Set by |\n|---|---|---|\n'
              '| Flutter | 3.50.2 | `.fvmrc` |\n',
        }),
      );
      final out = StringBuffer();

      expect(run(root, out), 1);
      expect(
        out.toString(),
        contains('.fvmrc:1: pin: .fvmrc names Flutter "stable"'),
      );
      expect(out.toString(), contains('1 spec violation(s).'));
    });

    test('reports a missing .fvmrc without tech-stack.md', () {
      File('${root.path}/.fvmrc').deleteSync();
      writeFiles(_project());
      final out = StringBuffer();

      expect(run(root, out), 1);
      expect(out.toString(), contains('.fvmrc:1: pin: no .fvmrc;'));
    });

    test('never opens a never-read file', () {
      writeFiles(_project({'README.md': '[a]($_favPath)\n'}));
      // Not valid UTF-8: reading it as a string would throw.
      File('${root.path}/lib/app/config/.env.dart')
        ..createSync(recursive: true)
        ..writeAsBytesSync([0xff, 0xfe, 0xfd]);
      final out = StringBuffer();

      expect(run(root, out), 0);
      expect(out.toString(), contains('No spec violations.'));
    });

    test('never opens a never-read link target to check its anchor', () {
      writeFiles(_project({'README.md': '[a](doc/.env.md#a)\n'}));
      // Not valid UTF-8: reading it as a string would throw.
      File('${root.path}/doc/.env.md')
        ..createSync(recursive: true)
        ..writeAsBytesSync([0xff, 0xfe, 0xfd]);
      final out = StringBuffer();

      expect(run(root, out), 0);
    });

    test('returns 1 and reports a deliberately broken spec', () {
      writeFiles(_project({'README.md': 'See FAV-7.\n'}));
      final out = StringBuffer();

      expect(run(root, out), 1);
      expect(
        out.toString(),
        contains('README.md:1: reference: FAV-7 is not defined'),
      );
      expect(out.toString(), contains('1 spec violation(s).'));
    });

    test('skips change folders', () {
      writeFiles(
        _project({'doc/change/2026-01-01-x/proposal.md': '**FAV-3** new\n'}),
      );

      expect(run(root, StringBuffer()), 0);
    });

    group('with a git base', () {
      void git(List<String> args) {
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
      }

      setUp(() {
        git(['init', '-q']);
        writeFiles(_project());
        git(['add', '.']);
        git(['commit', '-q', '-m', 'base']);
        git(['branch', 'base']);
      });

      test('with a base, returns 0 when nothing was removed', () {
        final out = StringBuffer();

        expect(run(root, out, base: 'base'), 0);
        expect(out.toString(), contains('No spec violations.'));
      });

      test('with a base, reports an ID removed since that revision', () {
        writeFiles({_favPath: _favorites.replaceFirst(_fav2, '')});
        final out = StringBuffer();

        expect(run(root, out, base: 'base'), 1);
        expect(out.toString(), contains('removed: FAV-2 is defined in base'));
      });

      group('test count', () {
        const extraPath = 'test/extra_test.dart';
        const planPath = 'doc/change/2026-01-01-x/change-plan.md';
        const plan =
            '# Change plan\n\n## Test changes\n\n'
            "- `$extraPath`: 'FAV-1.1: twice' removed: a duplicate\n";

        setUp(() {
          writeFiles({extraPath: "test('FAV-1.1: twice', () {});\n"});
          git(['add', '.']);
          git(['commit', '-q', '-m', 'test: add']);
          git(['branch', 'with-extra']);
          File('${root.path}/$extraPath').deleteSync();
        });

        test('reports a test removed since the base', () {
          final out = StringBuffer();

          expect(run(root, out, base: 'with-extra'), 1);
          expect(
            out.toString(),
            contains(
              'test count: FAV-1.1 is named by 1 test(s) in test/ and by 2 '
              'in with-extra',
            ),
          );
        });

        test('a Test-change trailer allows it', () {
          git(['add', '-A']);
          git([
            'commit',
            '-q',
            '-m',
            'test: drop a duplicate',
            '-m',
            'Test-change: FAV-1.1 had the same test twice',
          ]);

          expect(run(root, StringBuffer(), base: 'with-extra'), 0);
        });

        test('the Test changes section of a change plan allows it', () {
          writeFiles({planPath: plan});

          expect(run(root, StringBuffer(), base: 'with-extra'), 0);
        });

        test('a change plan deleted since the base still allows it', () {
          writeFiles({planPath: plan});
          git(['add', '-A']);
          git(['commit', '-q', '-m', 'test: drop a duplicate']);
          git(['rm', '-q', '-r', 'doc/change']);
          git(['commit', '-q', '-m', 'docs: delete the x change folder']);

          expect(run(root, StringBuffer(), base: 'with-extra'), 0);
        });

        // CI checks a pull request on a merge commit into a newer base. Its
        // doc/change/ equals the base's, so git log without --full-history
        // skips the branch and its deletion.
        test('a change plan deleted on a merged branch still allows it', () {
          writeFiles({planPath: plan});
          git(['add', '-A']);
          git(['commit', '-q', '-m', 'test: drop a duplicate']);
          git(['rm', '-q', '-r', 'doc/change']);
          git(['commit', '-q', '-m', 'docs: delete the x change folder']);
          git(['branch', 'change']);
          git(['checkout', '-q', 'with-extra']);
          writeFiles({'other.txt': 'another pull request\n'});
          git(['add', '.']);
          git(['commit', '-q', '-m', 'chore: another pull request']);
          git(['branch', 'newer-base']);
          git(['merge', '-q', '--no-ff', '--no-edit', 'change']);

          expect(run(root, StringBuffer(), base: 'newer-base'), 0);
        });
      });

      group('tests commit', () {
        const testsPath = 'test/new_test.dart';

        void commitTests(List<String> trailers) {
          writeFiles({testsPath: "test('FAV-1.1: new', () {});\n"});
          git(['add', '.']);
          git([
            'commit',
            '-q',
            '-m',
            'test: add',
            for (final trailer in trailers) ...['-m', trailer],
          ]);
          writeFiles({testsPath: "test('FAV-1.1: changed', () {});\n"});
        }

        test('reports a file of the tests commit changed since', () {
          commitTests(['Change-step: tests']);
          final out = StringBuffer();

          expect(run(root, out, base: 'base'), 1);
          expect(
            out.toString(),
            contains(
              'test/new_test.dart:1: tests commit: test/new_test.dart belongs '
              'to the tests commit',
            ),
          );
        });

        test('reports a file of the tests commit moved since', () {
          writeFiles({testsPath: "test('FAV-1.1: new', () {});\n"});
          git(['add', '.']);
          git(['commit', '-q', '-m', 'test: add', '-m', 'Change-step: tests']);
          git(['mv', testsPath, 'test/moved_test.dart']);
          git(['commit', '-q', '-m', 'refactor: move a test']);
          final out = StringBuffer();

          expect(run(root, out, base: 'base'), 1);
          expect(
            out.toString(),
            contains(
              'tests commit: test/new_test.dart belongs to the tests commit',
            ),
          );
        });

        test('a Test-change trailer that names the path allows it', () {
          commitTests(['Change-step: tests']);
          git(['add', '.']);
          git([
            'commit',
            '-q',
            '-m',
            'test: rename',
            '-m',
            'Test-change: test/new_test.dart: the name had a typo',
          ]);

          expect(run(root, StringBuffer(), base: 'base'), 0);
        });

        test('a change that came from the base needs no record', () {
          const fixture = _fixtureTest;
          final content = File('${root.path}/$fixture').readAsStringSync();
          writeFiles({fixture: "${content}test('FAV-2.1: extra', () {});\n"});
          git(['add', '.']);
          git(['commit', '-q', '-m', 'test: add', '-m', 'Change-step: tests']);
          git(['checkout', '-q', '-b', 'moved', 'base']);
          writeFiles({
            fixture: content.replaceFirst(
              "'FAV-1.1: covered'",
              "'FAV-1.1: covered again'",
            ),
          });
          git(['commit', '-q', '-a', '-m', 'test: another pull request']);
          git(['checkout', '-q', '-']);
          git(['merge', '-q', '--no-edit', 'moved']);

          expect(
            File('${root.path}/$fixture').readAsStringSync(),
            allOf(contains('covered again'), contains('FAV-2.1: extra')),
          );
          expect(run(root, StringBuffer(), base: 'moved'), 0);
        });

        test('a commit without the trailer freezes nothing', () {
          commitTests(['Change-step: skeleton']);

          expect(run(root, StringBuffer(), base: 'base'), 0);
        });
      });

      test('returns 2 for an unknown base revision', () {
        final out = StringBuffer();

        expect(run(root, out, base: 'no-such-branch'), 2);
        expect(out.toString(), startsWith('error: git rev-parse:'));
      });

      test('returns 2 for a base that looks like a flag', () {
        final out = StringBuffer();

        expect(run(root, out, base: '--output=x'), 2);
        expect(out.toString(), contains('not a revision: "--output=x"'));
      });
    });
  });
}
