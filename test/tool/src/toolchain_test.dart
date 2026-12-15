import 'package:flutter_test/flutter_test.dart';

import '../../../tool/src/toolchain.dart';

/// The heading is on line 3, the Flutter row on line 7 and the Dart row on
/// line 8; the rows below the next heading are outside the section.
const _techStack = '''
# Tech Stack

## 4. Verified toolchain

| Tool | Version | Set by |
|---|---|---|
| Flutter | 3.50.2 | `.fvmrc` |
| Dart | 3.14.2 | Flutter |
| Flutter | 9.9.9 | a second row |

## 5. Compatibility notes

| Dart | 1.0.0 | outside the section |
''';

void main() {
  group('readToolchain', () {
    test('reads the heading and the first Flutter and Dart rows', () {
      final (:heading, :rows) = readToolchain(_techStack);

      expect(heading, 3);
      expect(rows, {
        'Flutter': (line: 7, version: '3.50.2'),
        'Dart': (line: 8, version: '3.14.2'),
      });
    });

    test('finds the heading without a number', () {
      expect(
        readToolchain(_techStack.replaceFirst('## 4. ', '## ')).heading,
        3,
      );
    });

    test('returns no heading and no rows without the section', () {
      final (:heading, :rows) = readToolchain('# Tech Stack\n\n| Dart | 1 |\n');

      expect(heading, isNull);
      expect(rows, isEmpty);
    });

    test('stops at the next heading of the same level, not a lower one', () {
      final withoutDart = _techStack.replaceFirst(
        '| Dart | 3.14.2 | Flutter |\n',
        '',
      );
      expect(readToolchain(withoutDart).rows.keys, ['Flutter']);

      final belowSubsection = _techStack.replaceFirst(
        '| Tool |',
        '### Versions\n\n| Tool |',
      );
      expect(readToolchain(belowSubsection).rows.keys, ['Flutter', 'Dart']);
    });

    test('reads a file with CRLF line endings', () {
      final (:heading, :rows) = readToolchain(
        _techStack.replaceAll('\n', '\r\n'),
      );

      expect(heading, 3);
      expect(rows['Flutter'], (line: 7, version: '3.50.2'));
    });
  });
}
