import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_test_lint.dart';

void main() {
  group('page tests', () {
    const page = 'lib/presentation/a/page/a_page.dart';
    const pageTest = 'test/presentation/a/page/a_page_test.dart';
    const calling =
        'void main() {\n  testAccessibility((tester, theme) {});\n}\n';

    List<String> rules(List<String> libPaths, Map<String, String> pageTests) =>
        [
          for (final violation in checkPageTests(libPaths, pageTests))
            '${violation.path}:${violation.line}: ${violation.rule}',
        ];

    test('reports a page without a page test', () {
      expect(rules([page], {}), [
        '$page:1: $pageTest is missing: every page test calls '
            'testAccessibility (doc/spec/architecture.md, Testing)',
      ]);
    });

    test('reports a page test that does not call testAccessibility', () {
      expect(rules([page], {pageTest: 'void main() {}\n'}), [
        '$page:1: $pageTest does not call testAccessibility '
            '(doc/spec/architecture.md, Testing)',
      ]);
    });

    test('does not count a commented call', () {
      expect(
        rules(
          [page],
          {pageTest: '// testAccessibility((tester, theme) {});\n'},
        ),
        hasLength(1),
      );
    });

    test('does not count a call in a block comment or a string', () {
      expect(
        rules(
          [page],
          {
            pageTest:
                '/* testAccessibility((tester, theme) {}); */\n'
                "const a = 'testAccessibility(';\n",
          },
        ),
        hasLength(1),
      );
    });

    test('accepts a page test that calls testAccessibility', () {
      expect(rules([page], {pageTest: calling}), isEmpty);
    });

    test('checks the page of a shared component too', () {
      expect(
        rules(['lib/presentation/_shared/component/b/page/b_page.dart'], {}),
        hasLength(1),
      );
    });

    test('checks a page outside a page folder too', () {
      expect(rules(['lib/presentation/a/widget/a_page.dart'], {}), [
        'lib/presentation/a/widget/a_page.dart:1: '
            'test/presentation/a/widget/a_page_test.dart is missing: every '
            'page test calls testAccessibility (doc/spec/architecture.md, '
            'Testing)',
      ]);
    });

    test('ignores files that are not pages', () {
      expect(
        rules([
          'lib/presentation/a/widget/a_tile.dart',
          'lib/presentation/a/bloc/a_bloc.dart',
          'lib/app/router/a_page.dart',
        ], {}),
        isEmpty,
      );
    });
  });

  group('test lints', () {
    const path = 'test/a_test.dart';
    const assertsMessage =
        'a test asserts: it calls expect, expectLater, a verify function of '
        'mocktail or a helper whose name starts with expect or _expect '
        '(doc/spec/architecture.md, Testing)';

    List<String> rules(String content) => [
      for (final violation in checkTestFile(path, content))
        '${violation.line}: ${violation.rule}',
    ];

    test('accepts tests that assert, in every accepted form', () {
      const content = '''
void main() {
  test('a', () => expect(1, 1));
  test('b', () async => expectLater(f(), completes));
  testWidgets('c', (tester) async { verify(() => m.a()).called(1); });
  test('d', () { verifyNever(() => m.a()); });
  test('e', () { verifyInOrder([m.a, m.b]); });
  test('f', () { verifyNoMoreInteractions(m); verifyZeroInteractions(n); });
  test('g', () { expectState(bloc, 1); });
  test('h', () { _expectClean(files); });
  test<void>('i', () => expect(1, 1));
  blocTest<B, S>('j', build: B.new, expect: () => []);
  blocTest<B, S>('k', build: B.new, verify: (_) {});
  blocTest<B, S>('l', build: B.new, errors: () => [isA<StateError>()]);
}
''';

      expect(rules(content), isEmpty);
    });

    test('rejects a test, a testWidgets and a blocTest without one', () {
      const content = '''
void main() {
  test('a', () { m.a(); });
  testWidgets('b', (tester) async {
    await tester.pump();
  });
  blocTest<B, S>('c', build: B.new, act: (b) => b.add(E()));
}
''';

      expect(rules(content), [
        '2: $assertsMessage',
        '3: a testWidgets asserts: it calls expect, expectLater, a verify '
            'function of mocktail or a helper whose name starts with expect '
            'or _expect (doc/spec/architecture.md, Testing)',
        '6: a blocTest asserts: it passes expect:, verify: or errors: '
            '(doc/spec/architecture.md, Testing)',
      ]);
    });

    test('does not count an assertion in a string or a comment', () {
      const content = r'''
void main() {
  test('a', () {
    // expect(1, 1);
    print('expect(1, 1) ${'verify(m)'}');
  });
}
''';

      expect(rules(content), ['2: $assertsMessage']);
    });

    test('does not count a method or a longer name as an assertion', () {
      const content = '''
void main() {
  test('a', () { m.expect(1); verifyDownloads(1); unexpected(1); });
}
''';

      expect(rules(content), ['2: $assertsMessage']);
    });

    test('rejects skip: on a test, a testWidgets and a group', () {
      const content = '''
void main() {
  group('a', () {
    test('b', () => expect(1, 1), skip: true);
    testWidgets('c', (t) async => expect(1, 1), skip: 'flaky');
  }, skip: true);
}
''';

      expect(rules(content), [
        '2: group has no skip:: a test that cannot pass is fixed, or removed '
            'with a record (doc/spec/architecture.md, Testing)',
        '3: test has no skip:: a test that cannot pass is fixed, or removed '
            'with a record (doc/spec/architecture.md, Testing)',
        '4: testWidgets has no skip:: a test that cannot pass is fixed, or '
            'removed with a record (doc/spec/architecture.md, Testing)',
      ]);
    });

    test('accepts skip: of blocTest and a nested skip:', () {
      const content = '''
void main() {
  blocTest<B, S>('a', build: B.new, skip: 1, expect: () => []);
  test('b', () => expect(f(skip: true), 1));
}
''';

      expect(rules(content), isEmpty);
    });

    test('rejects // ignore and // ignore_for_file comments', () {
      const content = '''
// ignore_for_file: unused_import
void main() {
  // ignore: avoid_print
  print(1);
  /* ignore: a block comment is not an analyzer directive */
}
''';

      expect(rules(content), [
        '1: tests have no // ignore comment: fix what the analyzer reports '
            '(doc/spec/architecture.md, Testing)',
        '3: tests have no // ignore comment: fix what the analyzer reports '
            '(doc/spec/architecture.md, Testing)',
      ]);
    });

    test('ignores tests, skip: and // ignore inside strings', () {
      const content = '''
void main() {
  const fixture = "test('a', () {}, skip: true); // ignore: x";
  test('b', () => expect(fixture, isNotEmpty));
}
''';

      expect(rules(content), isEmpty);
    });

    test('ignores declarations and fields named like a test function', () {
      const content = '''
void test(String name, void Function() body) {}
Future<void> test() async {}
Future<void>? testWidgets() => null;
void main() {
  final a = b.test(1);
  return test('a', () => expect(1, 1));
}
''';

      expect(rules(content), isEmpty);
    });

    test('checks a call after =>, a keyword or a conditional ?', () {
      const content = '''
void main() => group('a', () {}, skip: true);
void b() => test('b', () {});
void c() {
  if (x) {} else test('c', () {});
  x ? test('d', () {}) : null;
}
''';

      expect(rules(content), [
        startsWith('1: group has no skip::'),
        '2: $assertsMessage',
        '4: $assertsMessage',
        '5: $assertsMessage',
      ]);
    });
  });

  group('run', () {
    late Directory root;

    setUp(() => root = Directory.systemTemp.createTempSync('check_test_lint'));
    tearDown(() => root.deleteSync(recursive: true));

    void writeFile(String path, String content) {
      File('${root.path}/$path')
        ..createSync(recursive: true)
        ..writeAsStringSync(content);
    }

    test('reads the page tests under test/', () {
      writeFile('lib/main.dart', '');
      writeFile('lib/presentation/a/page/a_page.dart', 'class APage {}\n');
      writeFile(
        'test/presentation/a/page/a_page_test.dart',
        'void main() {\n  testAccessibility((tester, theme) {});\n}\n',
      );
      final out = StringBuffer();

      expect(run(root, out), 0);
      expect(out.toString(), contains('No test lint violations.'));
    });

    test('runs the test lints on every test file', () {
      writeFile('lib/main.dart', '');
      writeFile('test/app/a_test.dart', "void main() { test('a', () {}); }\n");
      final out = StringBuffer();

      expect(run(root, out), 1);
      expect(
        out.toString(),
        contains('test/app/a_test.dart:1: a test asserts'),
      );
    });

    test('reports a page whose test is missing', () {
      writeFile('lib/main.dart', '');
      writeFile('lib/presentation/a/page/a_page.dart', 'class APage {}\n');
      final out = StringBuffer();

      expect(run(root, out), 1);
      expect(
        out.toString(),
        contains('test/presentation/a/page/a_page_test.dart is missing'),
      );
    });

    test('never opens a never-read test file', () {
      writeFile('lib/main.dart', '');
      // Not valid UTF-8: reading it as a string would throw.
      File('${root.path}/test/.env.dart')
        ..createSync(recursive: true)
        ..writeAsBytesSync([0xff, 0xfe, 0xfd]);
      final out = StringBuffer();

      expect(run(root, out), 0);
    });

    test('fails when lib does not exist', () {
      expect(
        () => run(root, StringBuffer()),
        throwsA(isA<FileSystemException>()),
      );
    });
  });
}
