import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../../tool/dart_source.dart';
import '../../../tool/src/project.dart';

void main() {
  group('codeMatches', () {
    List<String> matches(String content, String pattern) => [
      for (final match in codeMatches(DartSource(content), RegExp(pattern)))
        match[0]!,
    ];

    test('keeps a match in code', () {
      expect(matches('final a = getIt();\n', r'getIt'), ['getIt']);
    });

    test('drops a match in a string or a comment', () {
      expect(
        matches(
          "final a = 'getIt';\n// getIt\n/* getIt */\nfinal b = '\${getIt}';\n",
          r'getIt',
        ),
        isEmpty,
      );
    });

    test('keeps a match after a block comment on the same line', () {
      expect(matches('/* note */ getIt();\n', r'getIt'), ['getIt']);
    });

    test('skips whitespace at the start of a match', () {
      expect(
        matches(
          "  import 'a.dart';\n/*\n  import 'b.dart';\n*/\n",
          r"^[ \t]*import '([^']*)'",
        ).map((match) => match.trim()),
        ["import 'a.dart'"],
      );
    });
  });

  group('names', () {
    test('screenNames reads _ScreenNames, not a commented entry', () {
      expect(
        screenNames('''
abstract final class _ScreenNames {
  static const signIn = 'sign_in';
  // static const old = 'old';
  static const characterList = 'character_list';
}
'''),
        {'signIn': 'sign_in', 'characterList': 'character_list'},
      );
    });

    test('screenNames reads private constants without the underscore', () {
      expect(
        screenNames('''
abstract final class _ScreenNames {
  static const _signIn = 'sign_in';
}
'''),
        {'signIn': 'sign_in'},
      );
    });

    test('areaNames reads the contracts directly in domain/repository', () {
      expect(
        areaNames([
          'lib/domain/repository/crash_reporting_repository.dart',
          'lib/domain/repository/x/nested_repository.dart',
          'lib/domain/entity/character.dart',
        ]),
        {'crash_reporting'},
      );
    });

    test('libSegments, isGenerated, sourceName and pascalCase', () {
      expect(libSegments('lib/app/app.dart'), ['app', 'app.dart']);
      expect(libSegments('test/app_test.dart'), isNull);
      expect(isGenerated('lib/a/b.freezed.dart'), isTrue);
      expect(isGenerated('lib/l10n/gen/app_localizations.dart'), isTrue);
      expect(isGenerated('lib/a/b.dart'), isFalse);
      expect(sourceName('character_dto.g.dart'), 'character_dto.dart');
      expect(pascalCase('sign_in_page.dart'), 'SignInPage');
    });
  });

  group('project files', () {
    late Directory root;

    setUp(() => root = Directory.systemTemp.createTempSync('project'));
    tearDown(() => root.deleteSync(recursive: true));

    void writeFile(String path, List<int> bytes) {
      File('${root.path}/$path')
        ..createSync(recursive: true)
        ..writeAsBytesSync(bytes);
    }

    test('readLibFiles reads Dart files and never opens a never-read one', () {
      writeFile('lib/main.dart', 'void main() {}\n'.codeUnits);
      writeFile('lib/a.txt', 'x'.codeUnits);
      // Not valid UTF-8: reading it as a string would throw.
      writeFile('lib/app/config/.env.dart', [0xff, 0xfe, 0xfd]);

      expect(readLibFiles(root), {'lib/main.dart': 'void main() {}\n'});
    });

    test('readLibFiles throws without lib/', () {
      expect(() => readLibFiles(root), throwsA(isA<FileSystemException>()));
    });

    test('listTestPaths lists every file under test/, none without it', () {
      expect(listTestPaths(root), isEmpty);
      writeFile('test/a/b_test.dart', []);
      writeFile('test/c.json', []);

      expect(listTestPaths(root).toSet(), {
        'test/a/b_test.dart',
        'test/c.json',
      });
    });
  });

  group('report', () {
    test('returns 0 and says so without violations', () {
      final out = StringBuffer();

      expect(report(const [], 'naming', out), 0);
      expect(out.toString(), 'No naming violations.\n');
    });

    test('returns 1 and lists every violation with the count', () {
      final out = StringBuffer();

      expect(report(const [Violation('lib/a.dart', 3, 'rule')], 'x', out), 1);
      expect(out.toString(), 'lib/a.dart:3: rule\n1 x violation(s).\n');
    });
  });
}
