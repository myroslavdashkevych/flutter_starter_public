import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import '../../../tool/src/design_files.dart';

const _tokens = '''
{
  "color": {
    "themes": [{ "id": "light" }, { "id": "dark" }],
    "tokens": [
      { "name": "primary", "value": { "light": "#4f46e5", "dark": "#818cf8" } },
      { "name": "on-primary", "value": "#ffffff" },
      { "name": "scrim", "value": { "light": "{primary}" } }
    ]
  },
  "type": { "families": { "sans": "\\"Inter\\", sans-serif" }, "groups": [] },
  "spacing": { "tokens": [{ "name": "content", "value": "16px" }] },
  "radius": { "tokens": [{ "name": "control", "value": "8px" }] },
  "size": { "tokens": [{ "name": "border", "value": "1px" }] }
}
''';

void main() {
  test('fingerprint is the 64-bit FNV-1a hash in hex', () {
    expect(fingerprint(const []), 'cbf29ce484222325');
    expect(fingerprint(utf8.encode('a')), 'af63dc4c8601ec8c');
    expect(fingerprint(utf8.encode('foobar')), '85944171f73967e8');
  });

  group('mockup names', () {
    test('take an optional --landscape before an optional --dark', () {
      for (final name in [
        'a--b',
        'a--b--dark',
        'a--b--landscape',
        'a--b--landscape--dark',
      ]) {
        expect(mockupName.hasMatch(name), isTrue, reason: name);
      }
      for (final name in ['a--b--dark--landscape', 'a--b--c--d', 'a']) {
        expect(mockupName.hasMatch(name), isFalse, reason: name);
      }
    });

    test('orientationOf and stateOf read the modifiers', () {
      expect(orientationOf('a--b'), 'portrait');
      expect(orientationOf('a--b--dark'), 'portrait');
      expect(orientationOf('a--b--landscape'), 'landscape');
      expect(orientationOf('a--b--landscape--dark'), 'landscape');
      expect(stateOf('a--b--landscape--dark'), 'a--b');
      expect(stateOf('a--b--dark'), 'a--b');
      expect(stateOf('a--b'), 'a--b');
    });
  });

  group('tokensCss', () {
    test('writes the first theme on :root and the others by id', () {
      expect(
        tokensCss(_tokens),
        '/* The tokens of tokens.json as CSS variables: light on :root, dark '
        'under [data-theme="dark"]. */\n'
        ':root { --primary: #4f46e5; --on-primary: #ffffff; '
        '--scrim: #4f46e5; --font-sans: "Inter", sans-serif; '
        '--content: 16px; --control: 8px; --border: 1px; }\n'
        '[data-theme="dark"] { --primary: #818cf8; --on-primary: #ffffff; '
        '--scrim: #818cf8; }\n',
      );
    });

    test('fails on a file without themes, not an object or not JSON', () {
      for (final json in ['{"color": {}}', '{"color": 1}', '[]', '{']) {
        expect(() => tokensCss(json), throwsFormatException, reason: json);
      }
    });
  });

  test('cssVariables reads the variables of each rule past comments', () {
    expect(
      cssVariables(
        '/* :root { --x: 1; } */\n:root{--a: #fff ;--b:1px}\n'
        '[data-theme="dark"] { --a: #000; color: red; }',
      ),
      {
        ':root': {'a': '#fff', 'b': '1px'},
        '[data-theme="dark"]': {'a': '#000'},
      },
    );
  });

  group('laidOutCanvas', () {
    Map<String, Object?> board(int width, int height) => {
      'w': width,
      'h': height,
    };

    test('orders and places the light rows above the dark ones', () {
      final canvas = laidOutCanvas({
        'title': 'kept',
        'boards': {
          'Main.dc.html': board(440, 600),
          'b--x--dark.dc.html': board(390, 844),
          'a--y.dc.html': {...board(390, 1068), 'title': 'a--y'},
          'a--x.dc.html': board(390, 844),
          'b--x.dc.html': board(390, 844),
          'a--x--dark.dc.html': board(390, 844),
          'a--y--dark.dc.html': board(390, 1068),
          'notes.dc.html': board(100, 100),
        },
        'order': [
          'Main.dc.html',
          'b--x--dark.dc.html',
          'notes.dc.html',
          'a--y.dc.html',
          'a--x.dc.html',
          'b--x.dc.html',
          'a--x--dark.dc.html',
          'a--y--dark.dc.html',
        ],
        'notes': {'old': <String, Object?>{}},
      });
      final boards = canvas['boards']! as Map<String, Object?>;
      (int, int) at(String file) => switch (boards[file]) {
        {'x': final int x, 'y': final int y} => (x, y),
        _ => throw StateError(file),
      };

      expect(canvas['title'], 'kept');
      expect(canvas['order'], [
        'Main.dc.html',
        'a--y.dc.html',
        'a--x.dc.html',
        'b--x.dc.html',
        'a--y--dark.dc.html',
        'a--x--dark.dc.html',
        'b--x--dark.dc.html',
        'notes.dc.html',
      ]);
      expect(at('Main.dc.html'), (-520, 300));
      expect(at('a--y.dc.html'), (0, 300));
      expect(at('a--x.dc.html'), (470, 300));
      // The a row is 1068 tall, then 80 and the next note's 300.
      expect(at('b--x.dc.html'), (0, 300 + 1068 + 80 + 300));
      final darkTop = 300 + 1068 + 80 + 300 + 844 + 80 + 300;
      expect(at('a--y--dark.dc.html'), (0, darkTop));
      expect(at('a--x--dark.dc.html'), (470, darkTop));
      expect(at('b--x--dark.dc.html'), (0, darkTop + 1068 + 80 + 300));
      expect(boards['notes.dc.html'], board(100, 100));
      expect(canvas['notes'], {
        'lighta': {
          'x': 0,
          'y': 0,
          'text': 'a · light',
          'kind': 'title1',
          'maxW': 860,
        },
        'lightb': {
          'x': 0,
          'y': 300 + 1068 + 80,
          'text': 'b · light',
          'kind': 'title1',
          'maxW': 390,
        },
        'darka': {
          'x': 0,
          'y': darkTop - 300,
          'text': 'a · dark',
          'kind': 'title1',
          'maxW': 860,
        },
        'darkb': {
          'x': 0,
          'y': darkTop + 1068 + 80,
          'text': 'b · dark',
          'kind': 'title1',
          'maxW': 390,
        },
      });
    });

    test(
      'places a dark artboard without a light pair after the paired ones',
      () {
        final canvas = laidOutCanvas({
          'boards': {
            'a--x.dc.html': board(390, 844),
            'a--x--dark.dc.html': board(390, 844),
            'a--y--dark.dc.html': board(390, 844),
          },
          'order': ['a--y--dark.dc.html', 'a--x.dc.html', 'a--x--dark.dc.html'],
        });
        final boards = canvas['boards']! as Map<String, Object?>;

        expect(canvas['order'], [
          'a--x.dc.html',
          'a--x--dark.dc.html',
          'a--y--dark.dc.html',
        ]);
        expect(boards['a--x--dark.dc.html'], {
          ...board(390, 844),
          'x': 0,
          'y': 300 + 844 + 80 + 300,
        });
        expect(boards['a--y--dark.dc.html'], {
          ...board(390, 844),
          'x': 470,
          'y': 300 + 844 + 80 + 300,
        });
      },
    );

    test('lays out a laid-out canvas the same way again', () {
      final once = laidOutCanvas({
        'boards': {
          'Main.dc.html': board(440, 600),
          'a--x.dc.html': board(390, 844),
        },
        'order': ['Main.dc.html', 'a--x.dc.html'],
      });

      expect(laidOutCanvas(once), once);
    });
  });

  group('render record', () {
    test('encodes sorted and decodes what it encoded', () {
      final record = (
        inputs: {'b.css': '2', 'a.css': '1'},
        outputs: {'x/sheet.webp': '3', 'a/sheet.webp': '4'},
      );
      final content = encodeRecord(record);

      expect(content.indexOf('a.css'), lessThan(content.indexOf('b.css')));
      expect(
        content.indexOf('a/sheet.webp'),
        lessThan(content.indexOf('x/sheet.webp')),
      );
      expect(content, endsWith('}\n'));
      final decoded = decodeRecord(content)!;
      expect(decoded.inputs, record.inputs);
      expect(decoded.outputs, record.outputs);
    });

    test('decodes nothing from a file that is not a record', () {
      expect(decodeRecord('{'), isNull);
      expect(decodeRecord('{"inputs": {}}'), isNull);
    });
  });
}
