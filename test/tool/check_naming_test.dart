import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_naming.dart';

void main() {
  group('singular names', () {
    const contract = 'lib/domain/repository/character_repository.dart';

    List<String> rules(Map<String, String> files) => [
      for (final violation in checkFiles(files))
        if (violation.rule.contains('Singular names')) violation.path,
    ];

    test('reports a plural area name on its contract', () {
      expect(rules({'lib/domain/repository/characters_repository.dart': ''}), [
        'lib/domain/repository/characters_repository.dart',
      ]);
    });

    test('accepts settings as a plural area by convention', () {
      expect(
        rules({
          'lib/domain/repository/settings_repository.dart': '',
          'lib/presentation/settings/page/settings_page.dart': '',
        }),
        isEmpty,
      );
    });

    test('reports folders and files that start with the plural of an area', () {
      expect(
        rules({
          contract: '',
          'lib/app/di/characters_module.dart': '',
          'lib/presentation/characters_list/page/character_list_page.dart': '',
          'lib/app/characters/character_wiring.dart': '',
        }),
        unorderedEquals([
          'lib/app/di/characters_module.dart',
          'lib/presentation/characters_list/page/character_list_page.dart',
          'lib/app/characters/character_wiring.dart',
          // The folder `characters` is also a plural folder name.
          'lib/app/characters',
        ]),
      );
    });

    test('reports the plural of a multi-word area', () {
      expect(
        rules({
          'lib/domain/repository/user_profile_repository.dart': '',
          'lib/presentation/user_profiles/page/a_page.dart': '',
          'lib/app/di/user_profiles_module.dart': '',
          'lib/app/di/user_profile_module.dart': '',
        }),
        unorderedEquals([
          'lib/presentation/user_profiles/page/a_page.dart',
          'lib/app/di/user_profiles_module.dart',
          // The folder `user_profiles` is also a plural folder name.
          'lib/presentation/user_profiles',
        ]),
      );
    });

    test('accepts singular names and a plural that names a collection', () {
      expect(
        rules({
          contract: '',
          'lib/app/di/character_module.dart': '',
          'lib/presentation/character_list/page/character_list_page.dart': '',
          'lib/domain/use_case/character/get_characters_page_use_case.dart': '',
          'lib/domain/entity/user_characters.dart': '',
          'lib/presentation/character_detail/page/character_detail_page.dart':
              '',
        }),
        isEmpty,
      );
    });
  });

  group('plural folder names', () {
    List<String> folders(Iterable<String> paths) => [
      for (final violation in checkFolderNames(paths)) violation.path,
    ];

    test('rejects a folder under lib/ that ends in "s"', () {
      expect(folders(['lib/domain/usecases/character/a.dart']), [
        'lib/domain/usecases',
      ]);
    });

    test('rejects a folder under test/ that ends in "s"', () {
      expect(folders(['test/helpers/a.dart']), ['test/helpers']);
    });

    test('reports every plural folder of a path, once per folder', () {
      expect(
        folders([
          'lib/data/character/models/a.dart',
          'lib/data/character/models/b.dart',
          'lib/data/character/mappers/c.dart',
        ]),
        ['lib/data/character/mappers', 'lib/data/character/models'],
      );
    });

    test('accepts every name on the list', () {
      expect(
        folders([
          'lib/data/settings/a.dart',
          'lib/shared/utils/a.dart',
          'lib/data/_shared/data_source/prefs/a.dart',
          'lib/data/analytics/a.dart',
          'test/data/settings/a.dart',
        ]),
        isEmpty,
      );
    });

    test('accepts singular folder names', () {
      expect(
        folders([
          'lib/domain/use_case/character/a.dart',
          'lib/presentation/_shared/component/favorite_toggle/a.dart',
          'test/helper/a.dart',
        ]),
        isEmpty,
      );
    });

    test('does not check the file name', () {
      expect(
        folders(['lib/app/router/routes.dart', 'test/mocks.dart']),
        isEmpty,
      );
    });

    test('rejects a name that only looks like one on the list', () {
      expect(folders(['lib/data/setting/status/a.dart']), [
        'lib/data/setting/status',
      ]);
      expect(folders(['lib/data/my_settings/a.dart']), [
        'lib/data/my_settings',
      ]);
    });

    test('checkFiles reports a plural folder in lib/', () {
      expect(
        checkFiles({'lib/domain/entities/a.dart': ''}).map((v) => v.rule),
        contains(startsWith('entities is plural')),
      );
    });
  });

  group('route paths', () {
    const routes = 'lib/app/router/routes.dart';

    List<String> rules(String content) => [
      for (final violation in checkFiles({routes: content}))
        if (violation.rule.startsWith('route path segment')) violation.rule,
    ];

    String routesWith(String route) =>
        '''
abstract final class _ScreenNames {
  static const signIn = 'sign_in';
  static const characterList = 'character_list';
  static const characterDetail = 'character_detail';
}

$route
''';

    test('accepts a path segment that is its screen name in kebab-case', () {
      expect(
        rules(
          routesWith(
            "@TypedGoRoute<SignInRoute>(path: '/sign-in', name: _ScreenNames.signIn)\n"
            "TypedGoRoute<CharacterListRoute>(\n  path: '/character-list',\n"
            '  name: _ScreenNames.characterList,\n)',
          ),
        ),
        isEmpty,
      );
    });

    test('reads private screen name constants', () {
      const content = '''
abstract final class _ScreenNames {
  static const _signIn = 'sign_in';
}

@TypedGoRoute<SignInRoute>(path: '/login', name: _ScreenNames._signIn)
''';

      final violations = rules(content);

      expect(violations, hasLength(1));
      expect(violations.single, contains('sign_in in kebab-case (sign-in)'));
    });

    test('reports a path segment that differs from its screen name', () {
      final violations = rules(
        routesWith(
          "TypedGoRoute<CharacterListRoute>(\n  path: '/characters',\n"
          '  name: _ScreenNames.characterList,\n)',
        ),
      );

      expect(violations, hasLength(1));
      expect(violations.single, contains('character-list'));
    });

    test('reports a one-line route and a nested segment', () {
      final violations = rules(
        routesWith(
          "@TypedGoRoute<SignInRoute>(path: '/login', name: _ScreenNames.signIn)\n"
          "TypedGoRoute<CharacterListRoute>(path: 'characters', name: _ScreenNames.characterList)",
        ),
      );

      expect(violations, hasLength(2));
      expect(violations[0], contains('sign-in'));
      expect(violations[1], contains('character-list'));
    });

    test('reports a route tree it cannot read', () {
      expect(
        checkFiles({
          routes: routesWith(
            "TypedGoRoute<CharacterListRoute>(name: _ScreenNames.characterList, path: '/x')",
          ),
        }).map((v) => v.rule),
        contains(startsWith('no route reads as')),
      );
    });

    test('needs no readable route for a TypedGoRoute in a comment', () {
      expect(
        checkFiles({
          routes: routesWith('// TypedGoRoute<A>(name: _ScreenNames.signIn)'),
        }).map((v) => v.rule),
        isNot(contains(startsWith('no route reads as'))),
      );
    });

    test('skips parameter-only paths', () {
      expect(
        rules(
          routesWith(
            "TypedGoRoute<CharacterDetailRoute>(path: ':id', name: _ScreenNames.characterDetail)",
          ),
        ),
        isEmpty,
      );
    });

    test('does not read a route in a comment', () {
      expect(
        rules(
          routesWith(
            "@TypedGoRoute<SignInRoute>(path: '/sign-in', name: _ScreenNames.signIn)\n"
            "// TypedGoRoute<SignInRoute>(path: '/login', name: _ScreenNames.signIn)",
          ),
        ),
        isEmpty,
      );
    });
  });

  group('ARB keys', () {
    const files = {
      'lib/app/router/routes.dart': '''
abstract final class _ScreenNames {
  static const signIn = 'sign_in';
}
''',
      'lib/presentation/character_list/page/character_list_page.dart': '',
      'lib/presentation/_shared/widget/state/failure_view.dart': '',
      'lib/domain/repository/crash_reporting_repository.dart': '',
    };

    String arbWith(List<String> keys) =>
        '{\n${[for (final key in keys) '  "$key": "Text"'].join(',\n')}\n}\n';

    List<String> unowned(String arb) => [
      for (final violation in checkArbKeys(arb, files)) violation.rule,
    ];

    test('accepts a key of each owner kind, and an owner alone', () {
      expect(
        unowned(
          arbWith([
            'signInTitle',
            'characterListEmpty',
            'crashReportingSent',
            'appTitle',
            'commonRetry',
            'failureNetwork',
            'navProfile',
            'common',
          ]),
        ),
        isEmpty,
      );
    });

    test('rejects a key without an owner', () {
      final violations = unowned(arbWith(['profileTitle']));

      expect(violations, hasLength(1));
      expect(violations.single, contains('profileTitle'));
    });

    test('rejects an owner that only starts a word', () {
      expect(unowned(arbWith(['appleCredentialSignedOut'])), hasLength(1));
    });

    test('rejects _shared as a feature', () {
      expect(unowned(arbWith(['_sharedTitle', 'sharedTitle'])), hasLength(2));
    });

    test('skips metadata keys', () {
      expect(
        unowned(
          '{\n  "@@locale": "en",\n  "appTitle": "A",\n  "@appTitle": {}\n}',
        ),
        isEmpty,
      );
    });

    test('reports the line of the key', () {
      final violations = checkArbKeys(
        arbWith(['appTitle', 'profileTitle']),
        files,
      );

      expect(violations.single.path, 'lib/l10n/arb/app_en.arb');
      expect(violations.single.line, 3);
    });

    test('reports a file that is not a JSON object', () {
      expect(unowned('["appTitle"]'), hasLength(1));
      expect(unowned('{'), hasLength(1));
    });

    test('checks nothing without the file', () {
      expect(checkArbKeys(null, files), isEmpty);
    });
  });

  group('types', () {
    const path = 'lib/domain/entity/character.dart';
    const failurePath = 'lib/domain/_shared/wrapper/result/failure.dart';

    test('a file with the one type named after it passes', () {
      expect(checkFile(path, 'class Character {}\n'), isEmpty);
      expect(
        checkFile(path, 'abstract interface class Character {}\n'),
        isEmpty,
      );
    });

    test('a file with only functions passes', () {
      expect(
        checkFile('lib/shared/utils/helpers.dart', 'int add(int a) => a;\n'),
        isEmpty,
      );
    });

    test('a file with only extensions passes', () {
      expect(
        checkFile(
          'lib/shared/utils/string_extensions.dart',
          'extension StringX on String {}\n',
        ),
        isEmpty,
      );
    });

    test('rejects a second unrelated public class', () {
      final violations = checkFile(
        path,
        'class Character {}\nclass Other {}\n',
      );

      expect(violations.map((v) => v.line), [2]);
      expect(
        violations.single.rule,
        startsWith('Other is a second public type in a file of Character'),
      );
    });

    test('allows enums next to the main type', () {
      expect(
        checkFile(path, 'class Character {}\nenum CharacterKind { a }\n'),
        isEmpty,
      );
    });

    test('allows sealed variants, directly and through another variant', () {
      expect(
        checkFile(failurePath, '''
sealed class Failure {}
final class NetworkFailure extends Failure {}
final class Closed implements Failure {}
'''),
        isEmpty,
      );
      expect(
        checkFile(failurePath, '''
final class BadCredentials extends AuthFailure {}
sealed class AuthFailure extends Failure {}
sealed class Failure {}
'''),
        isEmpty,
      );
    });

    test('ignores private classes', () {
      expect(
        checkFile(path, 'class Character {}\nclass _Helper {}\n'),
        isEmpty,
      );
    });

    test('exempts routes.dart', () {
      expect(
        checkFile('lib/app/router/routes.dart', 'class A {}\nclass B {}\n'),
        isEmpty,
      );
    });

    test('ignores generated files', () {
      for (final generated in [
        'lib/data/character/model/character_dto.g.dart',
        'lib/data/character/model/character_dto.freezed.dart',
        'lib/l10n/gen/app_localizations.dart',
        'lib/app/config/firebase/firebase_options_dev.dart',
      ]) {
        expect(
          checkFile(generated, 'class A {}\nclass B {}\n'),
          isEmpty,
          reason: generated,
        );
      }
    });

    test('rejects a file whose types do not include its own name', () {
      final violations = checkFile(path, 'class Other {}\n');

      expect(violations.map((v) => v.line), [1]);
      expect(
        violations.single.rule,
        startsWith('a file with public types declares the one named after it'),
      );
    });

    test('finds a type after a block comment on the same line', () {
      expect(
        checkFile(
          path,
          'class Character {}\n/* x */ class Other {}\n',
        ).map((v) => v.line),
        [2],
      );
    });

    test('ignores a type in a block comment or a string', () {
      expect(
        checkFile(
          path,
          "class Character {}\n/*\nclass Other {}\n*/\nconst a = '''\nclass Third {}\n''';\n",
        ),
        isEmpty,
      );
    });
  });

  group('unique types', () {
    test('reports the same class name in two files, in both', () {
      final violations = checkFiles({
        'lib/domain/entity/character.dart': 'class Character {}\n',
        'lib/presentation/character_list/widget/character.dart':
            'class Character {}\n',
      });

      expect(violations.map((v) => v.path), [
        'lib/domain/entity/character.dart',
        'lib/presentation/character_list/widget/character.dart',
      ]);
      expect(
        violations.first.rule,
        startsWith('Character is declared in 2 files'),
      );
    });

    test('reports the same extension name in two files', () {
      final violations = checkFiles({
        'lib/shared/utils/a.dart': 'extension StringX on String {}\n',
        'lib/shared/utils/b.dart': 'extension StringX on int {}\n',
      });

      expect(violations.map((v) => v.path), [
        'lib/shared/utils/a.dart',
        'lib/shared/utils/b.dart',
      ]);
    });

    test('accepts distinct names', () {
      expect(
        checkFiles({
          'lib/domain/entity/character.dart': 'class Character {}\n',
          'lib/domain/entity/other.dart': 'class Other {}\n',
        }),
        isEmpty,
      );
    });

    test('ignores generated files and routes.dart', () {
      expect(
        checkFiles({
          'lib/domain/entity/character.dart': 'class Character {}\n',
          'lib/l10n/gen/a.dart': 'class Character {}\n',
          'lib/app/router/routes.dart': 'class Character {}\n',
        }),
        isEmpty,
      );
    });
  });

  group('run', () {
    late Directory root;

    setUp(() => root = Directory.systemTemp.createTempSync('check_naming'));
    tearDown(() => root.deleteSync(recursive: true));

    void writeFile(String path, String content) {
      File('${root.path}/$path')
        ..createSync(recursive: true)
        ..writeAsStringSync(content);
    }

    test('returns 0 for a project without violations', () {
      writeFile('lib/domain/entity/character.dart', 'class Character {}\n');
      writeFile('lib/l10n/arb/app_en.arb', '{\n  "appTitle": "A"\n}\n');
      final out = StringBuffer();

      expect(run(root, out), 0);
      expect(out.toString(), contains('No naming violations.'));
    });

    test('reports an ARB key without an owner', () {
      writeFile('lib/main.dart', '');
      writeFile('lib/l10n/arb/app_en.arb', '{\n  "profileTitle": "A"\n}\n');
      final out = StringBuffer();

      expect(run(root, out), 1);
      expect(out.toString(), contains('ARB key profileTitle'));
    });

    test('reports a plural folder under test/', () {
      writeFile('lib/main.dart', '');
      writeFile('test/helpers/a_test.dart', '');
      final out = StringBuffer();

      expect(run(root, out), 1);
      expect(out.toString(), contains('test/helpers:1: helpers is plural'));
    });

    test('accepts the plural folders on the list under test/', () {
      writeFile('lib/main.dart', '');
      writeFile('test/data/settings/a_test.dart', '');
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
