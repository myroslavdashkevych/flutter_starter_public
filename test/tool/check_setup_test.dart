import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_setup.dart';

/// The Flutter row is on line 7 and the Dart row on line 8. The row below the
/// next heading is outside the section.
const _techStack = '''
# Tech Stack

## 3. Verified toolchain

| Tool | Version | Set by |
|---|---|---|
| Flutter | 3.50.0 | `.fvmrc` |
| Dart | 3.14.0 | Flutter |

## 4. Compatibility notes

| Dart | 1.0.0 | outside the section |
''';

void main() {
  group('store-login', () {
    test('warns at the Google flag when Google is on and Apple off', () {
      const config =
          '{\n'
          '  "AUTH_GOOGLE_ENABLED": true,\n'
          '  "AUTH_APPLE_ENABLED": false\n'
          '}\n';

      expect(
        [for (final warning in checkStoreLogin(config)) '$warning'],
        [
          startsWith(
            'config/prod.json:2: store-login: Google sign-in is on and Apple '
            'sign-in is off',
          ),
        ],
      );
    });

    test('warns when the Apple flag is missing', () {
      expect(checkStoreLogin('{"AUTH_GOOGLE_ENABLED": true}'), hasLength(1));
    });

    test('is clean with both on, with Google off, or without the flags', () {
      for (final config in [
        '{"AUTH_GOOGLE_ENABLED": true, "AUTH_APPLE_ENABLED": true}',
        '{"AUTH_GOOGLE_ENABLED": false, "AUTH_APPLE_ENABLED": false}',
        '{}',
      ]) {
        expect(checkStoreLogin(config), isEmpty, reason: config);
      }
    });

    test('ignores a file that is not a JSON object', () {
      expect(checkStoreLogin('not json'), isEmpty);
      expect(checkStoreLogin('[true]'), isEmpty);
    });
  });

  group('toolchain', () {
    const sdk = (flutter: '3.50.0', dart: '3.14.0');

    List<String> warnings(String techStack, SdkVersions? used) => [
      for (final warning in checkToolchain(techStack, used)) '$warning',
    ];

    test('is clean when the table names the running versions', () {
      expect(checkToolchain(_techStack, sdk), isEmpty);
    });

    test('finds the section without a number in its heading', () {
      final techStack = _techStack.replaceFirst('## 3. ', '## ');

      expect(checkToolchain(techStack, sdk), isEmpty);
    });

    test('warns at the Flutter row when Flutter differs', () {
      expect(warnings(_techStack, (flutter: '3.51.0', dart: '3.14.0')), [
        'doc/spec/tech-stack.md:7: toolchain: the table lists Flutter 3.50.0, '
            'this run uses 3.51.0: run the Verification on it and update the '
            'table',
      ]);
    });

    test('warns at the Dart row when Dart differs', () {
      expect(warnings(_techStack, (flutter: '3.50.0', dart: '3.15.0')), [
        startsWith(
          'doc/spec/tech-stack.md:8: toolchain: the table lists '
          'Dart 3.14.0, this run uses 3.15.0',
        ),
      ]);
    });

    test('reads rows only inside the section', () {
      final techStack = _techStack.replaceFirst(
        '| Dart | 3.14.0 | Flutter |\n',
        '',
      );

      expect(warnings(techStack, sdk), [
        'doc/spec/tech-stack.md:3: toolchain: no Dart row',
      ]);
    });

    test('warns when the section is missing', () {
      expect(warnings('# Tech Stack\n', sdk), [
        'doc/spec/tech-stack.md:1: toolchain: no "Verified toolchain" section',
      ]);
    });

    test('warns at both rows when both differ', () {
      expect(warnings(_techStack, (flutter: '3.51.0', dart: '3.15.0')), [
        startsWith(
          'doc/spec/tech-stack.md:7: toolchain: the table lists '
          'Flutter 3.50.0',
        ),
        startsWith(
          'doc/spec/tech-stack.md:8: toolchain: the table lists '
          'Dart 3.14.0',
        ),
      ]);
    });

    test('warns when the Flutter row is missing', () {
      final techStack = _techStack.replaceFirst(
        '| Flutter | 3.50.0 | `.fvmrc` |\n',
        '',
      );

      expect(warnings(techStack, sdk), [
        'doc/spec/tech-stack.md:3: toolchain: no Flutter row',
      ]);
    });

    test('reads a file with CRLF line endings', () {
      final techStack = _techStack.replaceAll('\n', '\r\n');

      expect(warnings(techStack, (flutter: '3.51.0', dart: '3.14.0')), [
        startsWith(
          'doc/spec/tech-stack.md:7: toolchain: the table lists '
          'Flutter 3.50.0, this run uses 3.51.0:',
        ),
      ]);
    });

    test('reads the rows of a section that ends the file', () {
      final techStack = _techStack.substring(0, _techStack.indexOf('## 4. '));

      expect(checkToolchain(techStack, sdk), isEmpty);
    });

    test('reads the rows below a subsection of the section', () {
      final techStack = _techStack.replaceFirst(
        '| Tool |',
        '### Versions\n\n| Tool |',
      );

      expect(checkToolchain(techStack, sdk), isEmpty);
    });

    test('warns when the running versions are unknown', () {
      expect(warnings(_techStack, null), [
        startsWith(
          'doc/spec/tech-stack.md:3: toolchain: the Flutter version '
          'of this run is unknown',
        ),
      ]);
    });

    group('readSdkVersions', () {
      late Directory sdkRoot;
      late String dart;

      setUp(() {
        sdkRoot = Directory.systemTemp.createTempSync('flutter_sdk');
        dart = '${sdkRoot.path}/bin/cache/dart-sdk/bin/dart';
      });
      tearDown(() => sdkRoot.deleteSync(recursive: true));

      void writeVersionFile(String content) {
        File('${sdkRoot.path}/bin/cache/flutter.version.json')
          ..createSync(recursive: true)
          ..writeAsStringSync(content);
      }

      test('reads the version file of the SDK of the Dart executable', () {
        writeVersionFile(
          '{"frameworkVersion": "3.50.0", "dartSdkVersion": "3.14.0", '
          '"channel": "stable"}',
        );

        expect(readSdkVersions(dartExecutable: dart), (
          flutter: '3.50.0',
          dart: '3.14.0',
        ));
      });

      test('returns null without a version file', () {
        expect(readSdkVersions(dartExecutable: dart), isNull);
      });

      test('returns null for a malformed version file', () {
        writeVersionFile('{"frameworkVersion": 3}');

        expect(readSdkVersions(dartExecutable: dart), isNull);
      });

      test('returns null for a version file that is not JSON', () {
        writeVersionFile('not json');

        expect(readSdkVersions(dartExecutable: dart), isNull);
      });
    });
  });

  group('stray-claude', () {
    late Directory root;

    setUp(() => root = Directory.systemTemp.createTempSync('stray_claude'));
    tearDown(() => root.deleteSync(recursive: true));

    void createFolders(List<String> paths) {
      for (final path in paths) {
        Directory('${root.path}/$path').createSync(recursive: true);
      }
    }

    test('warns about every .claude folder below the root, sorted', () {
      createFolders(['lib/.claude/.cc-writes', 'doc/design/screen/.claude']);

      expect(
        [for (final warning in checkStrayClaude(root)) '$warning'],
        [
          'doc/design/screen/.claude:1: stray-claude: a .claude folder below '
              'the repository root; only the root one belongs to the '
              'project: delete it',
          startsWith('lib/.claude:1: stray-claude:'),
        ],
      );
    });

    test('is clean with only the root .claude and its subfolders', () {
      createFolders(['.claude/agents', '.claude/worktrees/x/.claude', 'lib']);

      expect(checkStrayClaude(root), isEmpty);
    });

    test('skips folders that hold no project files', () {
      createFolders([
        '.git/.claude',
        '.dart_tool/.claude',
        'build/.claude',
        'ios/Pods/.claude',
        'android/.gradle/.claude',
      ]);

      expect(checkStrayClaude(root), isEmpty);
    });

    test('ignores a file named .claude', () {
      File('${root.path}/lib/.claude').createSync(recursive: true);

      expect(checkStrayClaude(root), isEmpty);
    });
  });

  group('run', () {
    late Directory root;

    setUp(() => root = Directory.systemTemp.createTempSync('check_setup'));
    tearDown(() => root.deleteSync(recursive: true));

    void writeFiles(Map<String, String> files) {
      for (final MapEntry(key: path, value: content) in files.entries) {
        File('${root.path}/$path')
          ..createSync(recursive: true)
          ..writeAsStringSync(content);
      }
    }

    test('says so and returns 0 without warnings', () {
      final out = StringBuffer();

      expect(run(root, out, readSdk: () => fail('the SDK was read')), 0);
      expect(out.toString(), 'No setup warnings.\n');
    });

    test('prints the store-login warning without failing', () {
      writeFiles({'config/prod.json': '{"AUTH_GOOGLE_ENABLED": true}\n'});
      final out = StringBuffer();

      expect(run(root, out), 0);
      expect(
        out.toString(),
        contains('warning: config/prod.json:1: store-login'),
      );
    });

    test('prints a toolchain warning and still returns 0', () {
      writeFiles({'doc/spec/tech-stack.md': _techStack});
      final out = StringBuffer();

      final code = run(
        root,
        out,
        readSdk: () => (flutter: '3.51.0', dart: '3.14.0'),
      );

      expect(code, 0);
      expect(
        out.toString(),
        contains(
          'warning: doc/spec/tech-stack.md:7: toolchain: the table '
          'lists Flutter 3.50.0, this run uses 3.51.0',
        ),
      );
    });

    test('prints a toolchain warning as a GitHub annotation in CI', () {
      writeFiles({'doc/spec/tech-stack.md': _techStack});
      final out = StringBuffer();

      run(
        root,
        out,
        readSdk: () => (flutter: '3.51.0', dart: '3.14.0'),
        githubActions: true,
      );

      expect(
        out.toString(),
        contains(
          '::warning file=doc/spec/tech-stack.md,line=7::toolchain: '
          'the table lists Flutter 3.50.0',
        ),
      );
    });

    test('escapes the message of a GitHub annotation', () {
      writeFiles({'doc/spec/tech-stack.md': _techStack});
      final out = StringBuffer();

      run(
        root,
        out,
        readSdk: () => (flutter: '3.51%\n0', dart: '3.14.0'),
        githubActions: true,
      );

      expect(out.toString(), contains('this run uses 3.51%25%0A0:'));
    });

    test('prints the stray-claude warning without failing', () {
      Directory('${root.path}/lib/.claude').createSync(recursive: true);
      final out = StringBuffer();

      expect(run(root, out), 0);
      expect(out.toString(), contains('warning: lib/.claude:1: stray-claude'));
    });

    test('skips the toolchain rule without a tech-stack file', () {
      final out = StringBuffer();

      run(root, out, readSdk: () => fail('the SDK was read'));

      expect(out.toString(), isNot(contains('toolchain')));
    });
  });
}
