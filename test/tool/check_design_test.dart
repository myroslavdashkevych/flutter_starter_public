import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_design.dart';
import '../../tool/src/design_files.dart';

const _tokens = '''
{
  "name": "test",
  "version": 1,
  "color": {
    "themes": [{ "id": "light", "name": "Light" }, { "id": "dark", "name": "Dark" }],
    "tokens": [
      { "name": "primary", "value": { "light": "#4f46e5", "dark": "#818cf8" } },
      { "name": "on-primary", "value": "#fff" },
      { "name": "scrim", "value": { "light": "#00000080", "dark": "{on-primary}" } }
    ]
  },
  "type": {
    "fonts": [],
    "families": { "sans": "\\"Inter\\", system-ui, sans-serif", "mono": "JetBrains Mono, monospace" },
    "groups": [
      {
        "name": "Body",
        "family": "sans",
        "styles": [
          { "name": "body-medium", "fontSize": "14px", "lineHeight": "20px", "fontWeight": 400, "letterSpacing": "-0.25px" },
          { "name": "label-small", "family": "mono", "fontSize": 11, "lineHeight": "16px", "fontWeight": 500 }
        ]
      }
    ]
  },
  "spacing": { "tokens": [{ "name": "empty-state", "value": "32px" }] },
  "radius": { "tokens": [{ "name": "control", "value": "8px" }] },
  "size": {
    "tokens": [
      { "name": "border", "value": "1px" },
      { "name": "padding-start", "value": "12px" },
      { "name": "padding-gap", "value": "10px" }
    ]
  }
}
''';

const _color = '''
abstract final class AppColor {
  // static const ignored = (primary: Color(0xFF000000));
  static const light = (
    primary: Color(0xFF4F46E5),
    onPrimary: Color(0xFFFFFFFF),
    scrim: Color(0x80000000),
  );

  static const dark = (
    primary: Color(0xFF818CF8),
    onPrimary: Color(0xFFFFFFFF),
    scrim: Color(0xFFFFFFFF),
  );
}
''';

const _font = '''
abstract final class AppFont {
  /// Body text; "static const fake = 'x';" in a comment is ignored.
  static const String sans = 'Inter';
  static const String mono = 'JetBrains Mono';
}
''';

const _typeScale = '''
abstract final class AppTypeScale {
  static const bodyMedium = TextStyle(
    fontFamily: AppFont.sans,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.25,
  );
  static const labelSmall = TextStyle(
    fontFamily: AppFont.mono,
    fontSize: 11,
    height: 16 / 11,
    fontWeight: FontWeight.w500,
  );
}
''';

const _spacing = '''
abstract final class AppSpacing {
  static const double emptyState = 32;
}
''';

const _radius = '''
abstract final class AppRadius {
  static const double control = 8.0;
}
''';

const _size = '''
abstract final class AppSize {
  static const double border = 1;
  static const padding = (start: 12.0, gap: 10.0);
}
''';

Map<String, String> _files({
  String color = _color,
  String font = _font,
  String typeScale = _typeScale,
  String spacing = _spacing,
  String radius = _radius,
  String size = _size,
}) => {
  'app_color.dart': color,
  'app_font.dart': font,
  'app_type_scale.dart': typeScale,
  'app_spacing.dart': spacing,
  'app_radius.dart': radius,
  'app_size.dart': size,
};

List<String> _tokenRules({
  String tokens = _tokens,
  Map<String, String>? files,
}) => [
  for (final violation in checkTokens(tokens, files ?? _files())) '$violation',
];

const _theme = '''
ThemeData build() => ThemeData(
  // cardTheme: CardThemeData(),
  inputDecorationTheme: InputDecorationThemeData(),
);
''';

const _element = '''
# Design elements

| Element | Built by | File | Used by |
|---|---|---|---|
| Text field | `ThemeData.inputDecorationTheme` | `_shared/theme/app_theme.dart` | every text field |
| Loading view | `LoadingView` | `_shared/widget/state/loading_view.dart` | `character_list` |
| Confirm dialog | `showConfirmDialog` | `_shared/widget/dialog/confirm_dialog.dart` | `profile` |
| SnackBar message | `MessengerMessage.showMessage` | `_shared/widget/snack_bar/message.dart` | `app` |
''';

const _libFiles = {
  'lib/presentation/_shared/theme/app_theme.dart': _theme,
  'lib/presentation/_shared/widget/state/loading_view.dart': '''
class LoadingView extends StatelessWidget {}
class _Spinner extends StatelessWidget {}
''',
  'lib/presentation/_shared/widget/dialog/confirm_dialog.dart': '''
Future<bool> showConfirmDialog(BuildContext context) async => true;
''',
  'lib/presentation/_shared/widget/snack_bar/message.dart': '''
extension MessengerMessage on ScaffoldMessengerState {
  void showMessage(String text) {}
}
''',
  'lib/presentation/auth/widget/email_field.dart': '''
class EmailField extends StatelessWidget {}
''',
  'lib/presentation/character_list/page/character_list_page.dart': '''
import 'package:flutter_starter/presentation/_shared/widget/state/loading_view.dart';
''',
  'lib/presentation/profile/page/profile_page.dart': '''
import 'package:flutter_starter/presentation/_shared/widget/dialog/confirm_dialog.dart';
''',
  'lib/app/app.dart': '''
import 'package:flutter_starter/presentation/_shared/widget/snack_bar/message.dart';
''',
};

List<String> _elementRules({
  String element = _element,
  Map<String, String> libFiles = _libFiles,
}) => [for (final violation in checkElements(element, libFiles)) '$violation'];

List<String> _usedByRules({
  String element = _element,
  Map<String, String> libFiles = _libFiles,
}) => [for (final violation in checkUsedBy(element, libFiles)) '$violation'];

List<String> _designRules(String behavior, {Set<String> existing = const {}}) =>
    [
      for (final violation in checkDesignLines({
        'doc/spec/behavior/favorite.md': behavior,
      }, existing.contains))
        '$violation',
    ];

void main() {
  group('tokens', () {
    test('is clean when every token has its constant with the same value', () {
      expect(_tokenRules(), isEmpty);
    });

    test('reports a color that differs on either side', () {
      final dart = _tokenRules(
        files: _files(color: _color.replaceFirst('0xFF4F46E5', '0xFF4F46E6')),
      );
      final json = _tokenRules(
        tokens: _tokens.replaceFirst('#818cf8', '#818cf9'),
      );

      expect(dart, [
        startsWith(
          'lib/presentation/_shared/theme/const/app_color.dart:3: tokens: '
          'AppColor.light.primary is Color(0xFF4F46E6), the token "primary" '
          'is 0xFF4F46E5',
        ),
      ]);
      expect(json, [contains('AppColor.dark.primary is Color(0xFF818CF8)')]);
    });

    test('resolves short hex, alpha, aliases and the first theme', () {
      // on-primary has one value for both themes; scrim's dark value is an
      // alias of on-primary; scrim's light value has an alpha.
      expect(_tokenRules(), isEmpty);
      expect(
        _tokenRules(
          files: _files(color: _color.replaceFirst('0x80000000', '0xFF000000')),
        ),
        [contains('AppColor.light.scrim is Color(0xFF000000)')],
      );
    });

    test('reports a color that is not hex or an alias of a token', () {
      for (final value in ['red', 'rgb(0, 0, 0)', '{missing}']) {
        expect(
          _tokenRules(tokens: _tokens.replaceFirst('"#fff"', '"$value"')),
          contains(
            contains('the color "on-primary" in the theme "light" is not'),
          ),
          reason: value,
        );
      }
    });

    test('reports a missing and an extra color constant', () {
      final violations = _tokenRules(
        files: _files(
          color: _color
              .replaceFirst('    onPrimary: Color(0xFFFFFFFF),\n', '')
              .replaceFirst(
                'scrim: Color(0xFFFFFFFF),',
                'scrim: Color(0xFFFFFFFF), tint: Color(0xFFFFFFFF),',
              ),
        ),
      );

      expect(violations, [
        'doc/design/system/tokens.json:8: tokens: "on-primary" has no Dart '
            'constant AppColor.light.onPrimary',
        contains('AppColor.dark.tint has no token'),
      ]);
    });

    test('reports a missing theme record and a record that is no theme', () {
      final violations = _tokenRules(
        files: _files(
          color: _color.replaceFirst('static const dark', 'static const night'),
        ),
      );

      expect(violations, [
        contains('AppColor has no record `dark` for the theme "dark"'),
        contains('AppColor.night is not a theme id'),
      ]);
    });

    test('reports a font family that differs, is missing or is extra', () {
      expect(
        _tokenRules(
          files: _files(font: _font.replaceFirst("'Inter'", "'Geist'")),
        ),
        [
          contains(
            'AppFont.sans is \'Geist\', the family "sans" starts with "Inter"',
          ),
        ],
      );
      expect(
        _tokenRules(
          files: _files(
            font: _font
                .replaceFirst(
                  "  static const String mono = 'JetBrains Mono';\n",
                  '',
                )
                .replaceFirst('}', "  static const String serif = 'Lora';\n}"),
          ),
        ),
        [
          contains('"mono" has no Dart constant AppFont.mono'),
          contains('AppFont.serif has no token'),
        ],
      );
    });

    test('reports each property of a type style that differs', () {
      for (final (from, to, property) in [
        (
          'fontSize: 14,\n    height: 20 / 14',
          'fontSize: 15,\n    height: 20 / 15',
          'fontSize',
        ),
        ('height: 20 / 14,', 'height: 21 / 14,', 'lineHeight'),
        ('height: 20 / 14,', 'height: 20 / 15,', 'lineHeight'),
        ('FontWeight.w400', 'FontWeight.w500', 'fontWeight'),
        ('letterSpacing: -0.25,', 'letterSpacing: 0,', 'letterSpacing'),
        ('fontFamily: AppFont.sans', 'fontFamily: AppFont.mono', 'family'),
      ]) {
        expect(
          _tokenRules(
            files: _files(typeScale: _typeScale.replaceFirst(from, to)),
          ),
          [contains('AppTypeScale.bodyMedium has $property')],
          reason: to,
        );
      }
    });

    test('reads a style without letterSpacing as 0 and its own family', () {
      expect(
        _tokenRules(
          files: _files(
            typeScale: _typeScale.replaceFirst(
              'fontWeight: FontWeight.w500,',
              'fontWeight: FontWeight.w500,\n    letterSpacing: 0.5,',
            ),
          ),
        ),
        [
          contains(
            'AppTypeScale.labelSmall has letterSpacing 0.5, the style "label-small" has 0',
          ),
        ],
      );
    });

    test('reports a missing and an extra type style', () {
      final violations = _tokenRules(
        files: _files(
          typeScale: _typeScale.replaceFirst('labelSmall', 'labelTiny'),
        ),
      );

      expect(violations, [
        contains('"label-small" has no Dart constant AppTypeScale.labelSmall'),
        contains('AppTypeScale.labelTiny has no token'),
      ]);
    });

    test('reports a length that differs on either side', () {
      expect(
        _tokenRules(files: _files(spacing: _spacing.replaceFirst('32', '24'))),
        [
          'lib/presentation/_shared/theme/const/app_spacing.dart:2: tokens: '
              'AppSpacing.emptyState is 24, the token "empty-state" is 32',
        ],
      );
      expect(_tokenRules(tokens: _tokens.replaceFirst('"8px"', '"12px"')), [
        contains('AppRadius.control is 8.0, the token "control" is 12'),
      ]);
    });

    test('maps the fields of a record to `<constant>-<field>` tokens', () {
      expect(
        _tokenRules(
          files: _files(size: _size.replaceFirst('gap: 10.0', 'gap: 8.0')),
        ),
        [contains('AppSize.paddingGap is 8.0, the token "padding-gap" is 10')],
      );
      expect(
        _tokenRules(
          files: _files(size: _size.replaceFirst('gap: 10.0', 'end: 10.0')),
        ),
        [
          contains('"padding-gap" has no Dart constant AppSize.paddingGap'),
          contains('AppSize.paddingEnd has no token'),
        ],
      );
    });

    test('reports a length that is not a number of px', () {
      expect(_tokenRules(tokens: _tokens.replaceFirst('"1px"', '"0.1rem"')), [
        contains('the size token "border" is not a number of px'),
      ]);
    });

    test('reports a missing and an extra length constant', () {
      expect(
        _tokenRules(
          files: _files(radius: _radius.replaceFirst('control', 'button')),
        ),
        [
          contains('"control" has no Dart constant AppRadius.control'),
          contains('AppRadius.button has no token'),
        ],
      );
    });

    test('reports a family without a Dart class and a missing class file', () {
      expect(
        _tokenRules(
          tokens: _tokens.replaceFirst(
            '"spacing":',
            '"shadow": { "tokens": [] },\n  "spacing":',
          ),
        ),
        [contains('the family "shadow" has no Dart class')],
      );
      expect(_tokenRules(files: _files()..remove('app_radius.dart')), [
        'lib/presentation/_shared/theme/const/app_radius.dart:1: tokens: '
            'the token class file does not exist',
      ]);
    });

    test('reports a change on the other side of each family', () {
      for (final (tokens, files, message) in [
        (
          _tokens.replaceFirst(r'\"Inter\"', r'\"Geist\"'),
          _files(),
          'AppFont.sans is \'Inter\', the family "sans" starts with "Geist"',
        ),
        (
          _tokens.replaceFirst('"fontSize": "14px"', '"fontSize": "15px"'),
          _files(),
          'AppTypeScale.bodyMedium has fontSize 14, the style "body-medium" '
              'has 15',
        ),
        (
          _tokens.replaceFirst('"10px"', '"8px"'),
          _files(),
          'AppSize.paddingGap is 10.0, the token "padding-gap" is 8',
        ),
        (
          _tokens,
          _files(radius: _radius.replaceFirst('8.0', '6.0')),
          'AppRadius.control is 6.0, the token "control" is 8',
        ),
      ]) {
        expect(
          _tokenRules(tokens: tokens, files: files),
          contains(contains(message)),
          reason: message,
        );
      }
    });

    test('reports a type style value that AppTypeScale cannot mirror', () {
      for (final (from, to, property) in [
        ('"fontSize": "14px"', '"fontSize": "1rem"', 'fontSize'),
        ('"lineHeight": "20px"', '"lineHeight": "normal"', 'lineHeight'),
        ('"fontWeight": 400', '"fontWeight": "bold"', 'fontWeight'),
        ('"fontWeight": 400', '"fontWeight": 450', 'fontWeight'),
        (
          '"letterSpacing": "-0.25px"',
          '"letterSpacing": "1em"',
          'letterSpacing',
        ),
      ]) {
        expect(_tokenRules(tokens: _tokens.replaceFirst(from, to)), [
          contains('the style "body-medium" has no $property that'),
        ], reason: to);
      }
    });

    test('reports a file that is not a JSON object', () {
      expect(_tokenRules(tokens: 'not json'), [
        contains('tokens: not valid JSON'),
      ]);
      expect(_tokenRules(tokens: '[]'), [
        contains('tokens: not a JSON object'),
      ]);
    });
  });

  group('elements', () {
    test('is clean when every row names what its file declares or sets', () {
      expect(_elementRules(), isEmpty);
    });

    test('reports a row whose file does not exist', () {
      expect(
        _elementRules(
          element: _element.replaceFirst(
            'state/loading_view.dart',
            'state/spinner.dart',
          ),
        ),
        [
          'doc/design/element.md:6: elements: '
              'lib/presentation/_shared/widget/state/spinner.dart does not exist',
          contains('the public widget LoadingView has no row'),
        ],
      );
    });

    test('reports a builder its file does not declare or set', () {
      for (final (from, to) in [
        ('`LoadingView`', '`LoadView`'),
        ('`showConfirmDialog`', '`showDialog`'),
        ('`MessengerMessage.showMessage`', '`MessengerMessage.showError`'),
        ('`ThemeData.inputDecorationTheme`', '`ThemeData.cardTheme`'),
      ]) {
        expect(
          _elementRules(element: _element.replaceFirst(from, to)),
          contains(
            contains(
              'does not ${to.contains('ThemeData') ? 'set' : 'declare'} $to',
            ),
          ),
          reason: to,
        );
      }
    });

    test('reports a row without its builder and file in backticks', () {
      expect(
        _elementRules(
          element: _element.replaceFirst('`LoadingView`', 'LoadingView'),
        ),
        [
          contains(
            'elements: a row names what builds it and its file in backticks',
          ),
          contains('the public widget LoadingView has no row'),
        ],
      );
    });

    test('reports a public widget under _shared without a row', () {
      expect(
        _elementRules(
          libFiles: {
            ..._libFiles,
            'lib/presentation/_shared/widget/tile/character_tile.dart':
                'class CharacterTile extends StatelessWidget {}\n'
                '// class InComment extends StatelessWidget {}\n',
          },
        ),
        [
          'lib/presentation/_shared/widget/tile/character_tile.dart:1: '
              'widgets: the public widget CharacterTile has no row in '
              'doc/design/element.md',
        ],
      );
    });

    test('reports a component theme of AppTheme without a row', () {
      expect(
        _elementRules(
          libFiles: {
            ..._libFiles,
            'lib/presentation/_shared/theme/app_theme.dart': _theme
                .replaceFirst(
                  '  inputDecorationTheme:',
                  '  textTheme: TextTheme(),\n'
                      '  snackBarTheme: SnackBarThemeData(),\n'
                      '  inputDecorationTheme:',
                ),
          },
        ),
        [
          'lib/presentation/_shared/theme/app_theme.dart:4: widgets: the '
              'component theme snackBarTheme has no row '
              '`ThemeData.snackBarTheme` in doc/design/element.md',
        ],
      );
    });
  });

  group('used by', () {
    const loadingView =
        "import 'package:flutter_starter/presentation/_shared/widget/state/"
        "loading_view.dart';\n";

    test('is clean when every row lists the importers of its file', () {
      expect(_usedByRules(), isEmpty);
    });

    test('reports a consumer the row lacks and one it lists in excess', () {
      expect(
        _usedByRules(
          element: _element.replaceFirst('| `profile` |', '| `settings` |'),
          libFiles: {
            ..._libFiles,
            'lib/presentation/favorite_list/page/favorite_list_page.dart':
                loadingView,
          },
        ),
        [
          'doc/design/element.md:6: used by: the row of `LoadingView` lists '
              'character_list; its file is imported by character_list, '
              'favorite_list',
          'doc/design/element.md:7: used by: the row of `showConfirmDialog` '
              'lists settings; its file is imported by profile',
        ],
      );
    });

    test('counts main.dart as app and skips a file that imports itself', () {
      expect(
        _usedByRules(
          libFiles: {
            ..._libFiles,
            'lib/app/app.dart': '',
            'lib/main.dart':
                "import 'package:flutter_starter/presentation/_shared/widget/"
                "snack_bar/message.dart';\n",
            'lib/presentation/_shared/widget/state/loading_view.dart':
                '${_libFiles['lib/presentation/_shared/widget/state/'
                    'loading_view.dart']}'
                '$loadingView',
          },
        ),
        isEmpty,
      );
    });

    test('says none for a row without consumers or without the cell', () {
      expect(
        _usedByRules(
          element: _element.replaceFirst(
            '`_shared/widget/dialog/confirm_dialog.dart` | `profile` |',
            '`_shared/widget/dialog/confirm_dialog.dart` |',
          ),
          libFiles: {
            ..._libFiles,
            'lib/presentation/character_list/page/character_list_page.dart': '',
          },
        ),
        [
          'doc/design/element.md:6: used by: the row of `LoadingView` lists '
              'character_list; its file is imported by none',
          'doc/design/element.md:7: used by: the row of `showConfirmDialog` '
              'lists none; its file is imported by profile',
        ],
      );
    });

    test('names a _shared consumer by the element of the importing file', () {
      final libFiles = {
        ..._libFiles,
        'lib/presentation/_shared/widget/dialog/confirm_dialog.dart':
            '$loadingView'
            'Future<bool> showConfirmDialog(BuildContext context) async => '
            'true;\n',
      };

      expect(_usedByRules(libFiles: libFiles), [
        'doc/design/element.md:6: used by: the row of `LoadingView` lists '
            'character_list; its file is imported by _shared '
            '(showConfirmDialog), character_list',
      ]);
      expect(
        _usedByRules(
          element: _element.replaceFirst(
            '| `character_list` |',
            '| `character_list`, `_shared` (`showConfirmDialog`) |',
          ),
          libFiles: libFiles,
        ),
        isEmpty,
      );
    });

    test('leaves out the features after "for" and the theme rows', () {
      expect(
        _usedByRules(
          element: _element
              .replaceFirst('| `app` |', '| `app`, for `auth` and `profile` |')
              .replaceFirst('every text field', '`auth`'),
        ),
        isEmpty,
      );
    });

    test('ignores imports in comments and strings, and generated files', () {
      expect(
        _usedByRules(
          libFiles: {
            ..._libFiles,
            'lib/presentation/settings/page/settings_page.dart':
                '// $loadingView'
                "const text = '''\n$loadingView''';\n",
            'lib/presentation/settings/bloc/settings_state.freezed.dart':
                loadingView,
          },
        ),
        isEmpty,
      );
    });
  });

  group('renders', () {
    const area = 'doc/design/screen/favorite/phone';
    const sources = '$area/canvas';
    const designTokens =
        '{"color": {"themes": [{"id": "light"}], '
        '"tokens": [{"name": "surface", "value": "#fff"}]}}';

    const rerender =
        'run `fvm dart run tool/render_design.dart --area favorite --device '
        'phone`';

    /// The record of [inputs] and [output] in [files].
    List<int> record(
      Map<String, List<int>> files,
      List<String> inputs,
      String output,
    ) => utf8.encode(
      encodeRecord((
        inputs: {for (final path in inputs) path: fingerprint(files[path]!)},
        outputs: {output: fingerprint(files[output]!)},
      )),
    );

    /// A rendered device folder ([area] unless [dir] names another): two
    /// mockups laid out by the template, the sheet, the record and its
    /// inputs.
    Map<String, List<int>> renderedFiles([String dir = area]) {
      final area = dir;
      final sources = '$area/canvas';
      final files = {
        tokensPath: utf8.encode(designTokens),
        tokensCssPath: utf8.encode(tokensCss(designTokens)),
        elementCssPath: utf8.encode('.fs {}'),
        'assets/font/a.ttf': [1, 2],
        '$sources/canvas.json': utf8.encode(
          jsonEncode(
            laidOutCanvas({
              'boards': {
                for (final file in [
                  'Main.dc.html',
                  'list--a.dc.html',
                  'list--a--dark.dc.html',
                ])
                  file: {'w': 390, 'h': 844},
              },
              'order': [
                'Main.dc.html',
                'list--a.dc.html',
                'list--a--dark.dc.html',
              ],
            }),
          ),
        ),
        '$sources/Main.dc.html': utf8.encode(
          '<a href="list--a.dc.html">a</a> '
          "<a href='list--a--dark.dc.html'>dark</a>",
        ),
        for (final name in ['list--a', 'list--a--dark'])
          '$sources/$name.dc.html': utf8.encode('<x-dc>$name</x-dc>'),
        '$area/sheet.webp': utf8.encode('sheet'),
      };
      files['$area/render.json'] = record(files, [
        '$sources/canvas.json',
        '$sources/list--a.dc.html',
        '$sources/list--a--dark.dc.html',
        tokensCssPath,
        elementCssPath,
        'assets/font/a.ttf',
      ], '$area/sheet.webp');
      return files;
    }

    List<String> renderRules(
      Map<String, List<int>> files, {
      Map<String, List<String>>? devices,
    }) => [
      for (final violation in checkRenders(
        files.keys.where((path) => path.startsWith('$screenDir/')),
        (path) => files[path],
        devices: devices,
      ))
        '$violation',
    ];

    test('is clean when every file matches the record', () {
      expect(renderRules(renderedFiles()), isEmpty);
      expect(
        renderRules({
          ...renderedFiles(),
          '$screenDir/.gitkeep': const [],
          '$screenDir/.DS_Store': const [1],
          '$area/canvas/.DS_Store': const [1],
        }),
        isEmpty,
      );
    });

    test('reports a file outside a device folder', () {
      for (final path in [
        '$screenDir/x--y.png',
        '$screenDir/favorite/sheet.webp',
        '$screenDir/favorite/canvas/canvas.json',
        '$screenDir/favorite/watch/sheet.webp',
      ]) {
        expect(
          renderRules({
            ...renderedFiles(),
            path: const [1],
          }),
          [startsWith('$path:1: renders: not in a device folder')],
          reason: path,
        );
      }
    });

    test('reports a device folder that product.md does not declare', () {
      final files = renderedFiles('$screenDir/favorite/tablet');

      expect(renderRules(files), isEmpty);
      expect(
        renderRules(
          files,
          devices: const {
            'phone': ['portrait', 'landscape'],
          },
        ),
        [
          '$screenDir/favorite/tablet:1: renders: tablet is not declared in '
              'doc/spec/product.md, Devices',
        ],
      );
    });

    test('takes landscape mockups only in a tablet that declares it', () {
      List<String> landscape(String device, List<String> orientations) {
        final folder = '$screenDir/favorite/$device';
        return renderRules(
          {
            ...renderedFiles(folder),
            '$folder/canvas/list--a--landscape.dc.html': const [1],
          },
          devices: {device: orientations},
        );
      }

      bool reportsLandscape(List<String> rules) => rules.contains(
        '$screenDir/favorite/phone/canvas/list--a--landscape.dc.html:1: '
        'renders: a phone has no mockups in landscape (doc/spec/design.md, '
        'Screens)',
      );

      expect(
        reportsLandscape(landscape('phone', ['portrait', 'landscape'])),
        isTrue,
      );
      expect(
        landscape('tablet', ['portrait', 'landscape']),
        everyElement(isNot(contains('has no mockups in'))),
      );
      expect(
        landscape('tablet', ['portrait']),
        contains(
          '$screenDir/favorite/tablet/canvas/list--a--landscape.dc.html:1: '
          'renders: a tablet has no mockups in landscape (doc/spec/design.md, '
          'Screens)',
        ),
      );
    });

    test('reports each changed input and a changed sheet', () {
      for (final path in [
        elementCssPath,
        'assets/font/a.ttf',
        '$sources/list--a.dc.html',
        '$area/sheet.webp',
      ]) {
        expect(renderRules({...renderedFiles(), path: utf8.encode('changed')}), [
          '$path:1: renders: missing or changed since the last render; $rerender',
        ], reason: path);
      }
    });

    test('reports a canvas that is not laid out by the template', () {
      final files = renderedFiles();
      final canvas = jsonDecode(
        utf8.decode(files['$sources/canvas.json']!),
      ) as Map<String, Object?>;
      (canvas['order']! as List<Object?>).insert(1, 'list--a--dark.dc.html');
      (canvas['order']! as List<Object?>).removeLast();
      files['$sources/canvas.json'] = utf8.encode(jsonEncode(canvas));
      files['$area/render.json'] = record(files, [
        '$sources/canvas.json',
        '$sources/list--a.dc.html',
        '$sources/list--a--dark.dc.html',
        tokensCssPath,
        elementCssPath,
      ], '$area/sheet.webp');

      expect(renderRules(files), [
        '$sources/canvas.json:1: renders: not laid out by the template '
            '(doc/spec/design.md, Screens); import the canvas again with '
            '`--canvas`',
      ]);
    });

    test('reports a file that does not belong in a device folder', () {
      for (final file in [
        'list--a.webp',
        'list--a.dc.html',
        'canvas/list--a.png',
        'canvas/Notes.dc.html',
        'notes/x.md',
      ]) {
        expect(
          renderRules({
            ...renderedFiles(),
            '$area/$file': const [1],
          }),
          [startsWith('$area/$file:1: renders: not a file of a device folder')],
          reason: file,
        );
      }
    });

    test('checks the showcase record when showcase.json exists', () {
      final files = {
        ...renderedFiles(),
        showcasePath: utf8.encode(
          '{"tiles": [{"mockup": "favorite/list--a"}]}',
        ),
        showcaseImagePath: utf8.encode('showcase'),
      };
      files[imageRecordPath] = record(files, [
        showcasePath,
        '$sources/list--a.dc.html',
        tokensCssPath,
        elementCssPath,
      ], showcaseImagePath);
      const again = 'run `fvm dart run tool/render_design.dart --images`';

      expect(renderRules(files), isEmpty);
      expect(
        renderRules({
          ...files,
          showcaseImagePath: const [1],
        }),
        [
          '$showcaseImagePath:1: renders: missing or changed since the last '
              'render; $again',
        ],
      );
      expect(renderRules({...files}..remove(imageRecordPath)), [
        '$imageRecordPath:1: renders: no render record; $again',
      ]);
      expect(
        renderRules({
          ...files,
          showcasePath: utf8.encode(
            '{"tiles": [{"mockup": "favorite/list--a--dark"}]}',
          ),
        }),
        [
          '$imageRecordPath:1: renders: the record lacks '
              '$sources/list--a--dark.dc.html; $again',
          '$showcasePath:1: renders: missing or changed since the last '
              'render; $again',
        ],
      );
    });

    test('checks each HTML page of doc/image in the same record', () {
      const page = 'doc/image/structure.html';
      const image = 'doc/image/structure.webp';
      final files = {
        ...renderedFiles(),
        page: utf8.encode('<html></html>'),
        image: utf8.encode('structure'),
      };
      files[imageRecordPath] = utf8.encode(
        encodeRecord((
          inputs: {
            for (final path in [page, tokensCssPath, elementCssPath])
              path: fingerprint(files[path]!),
          },
          outputs: {image: fingerprint(files[image]!)},
        )),
      );
      List<String> rules(Map<String, List<int>> files) => [
        for (final violation in checkRenders(
          files.keys.where((path) => path.startsWith('$screenDir/')),
          (path) => files[path],
          imagePages: [page],
        ))
          '$violation',
      ];

      expect(rules(files), isEmpty);
      expect(rules({...files, page: utf8.encode('<html>new</html>')}), [
        '$page:1: renders: missing or changed since the last render; run '
            '`fvm dart run tool/render_design.dart --images`',
      ]);
      expect(rules({...files}..remove(image)), [
        startsWith('$image:1: renders: missing or changed'),
      ]);
    });

    test('reports a tokens.css that differs from tokens.json', () {
      final files = renderedFiles()..remove(tokensCssPath);

      expect(renderRules(files), [
        contains(
          '$tokensCssPath:1: renders: tokens.css differs from '
          'tokens.json',
        ),
        startsWith('$tokensCssPath:1: renders: missing or changed since'),
      ]);
    });

    test('takes the cover as no mockup and outside the record', () {
      expect(
        renderRules({
          ...renderedFiles(),
          '$sources/Main.dc.html': utf8.encode(
            '<h1>Favorite</h1><a href="list--a.dc.html">a</a>'
            '<a href="list--a--dark.dc.html">dark</a>',
          ),
        }),
        isEmpty,
      );
    });

    test('reports a missing cover and one that links the wrong mockups', () {
      expect(renderRules(renderedFiles()..remove('$sources/Main.dc.html')), [
        '$sources/Main.dc.html:1: renders: the area has no cover',
      ]);
      expect(
        renderRules({
          ...renderedFiles(),
          '$sources/Main.dc.html': utf8.encode(
            '<a href="list--a.dc.html">a</a><a href="list--b.dc.html">b</a>',
          ),
        }),
        [
          '$sources/Main.dc.html:1: renders: the cover does not link '
              'list--a--dark.dc.html',
          '$sources/Main.dc.html:1: renders: the cover links list--b.dc.html, '
              'which is no mockup of the area',
        ],
      );
    });

    test('leaves a tokens.json it cannot read to the token rule', () {
      for (final json in ['{', '[]', '{"color": {}}']) {
        expect(
          renderRules({...renderedFiles(), tokensPath: utf8.encode(json)}),
          isEmpty,
          reason: json,
        );
      }
    });

    test('reports a source without a render and a missing sheet', () {
      final files = renderedFiles()
        ..['$sources/list--b.dc.html'] = utf8.encode('new')
        ..remove('$area/sheet.webp');

      expect(renderRules(files), [
        '$area/render.json:1: renders: the record lacks '
            '$sources/list--b.dc.html; $rerender',
        '$area/sheet.webp:1: renders: missing or changed since the last '
            'render; $rerender',
        '$sources/Main.dc.html:1: renders: the cover does not link '
            'list--b.dc.html',
      ]);
    });

    test('reports an area without a record or with an incomplete one', () {
      expect(renderRules(renderedFiles()..remove('$area/render.json')), [
        '$area/render.json:1: renders: no render record; $rerender',
      ]);
      expect(
        renderRules({
          ...renderedFiles(),
          '$area/render.json': utf8.encode(
            encodeRecord((inputs: const {}, outputs: const {})),
          ),
        }),
        containsAll([
          contains('the record lacks $sources/canvas.json'),
          contains('the record lacks $sources/list--a.dc.html'),
          contains('the record lacks $tokensCssPath'),
          contains('the record lacks $elementCssPath'),
          '$area/sheet.webp:1: renders: missing or changed since the last '
              'render; $rerender',
        ]),
      );
    });
  });

  group('design lines', () {
    test('skips pending lines', () {
      expect(
        _designRules(
          '- Design: pending\n'
          '- Design: pending (a package screen)\n'
          '- **Permission dialog** in `widget/dialog/`. Design: pending\n',
        ),
        isEmpty,
      );
    });

    test('reports a link and an image, which are no mockup sources', () {
      for (final item in [
        'https://claude.ai/artifact/abc',
        'doc/design/screen/favorite/phone/canvas/favorite-list--empty.webp',
        'doc/design/screen/favorite/Main.dc.html',
      ]) {
        expect(_designRules('- Design: $item\n', existing: {item}), [
          'doc/spec/behavior/favorite.md:1: design lines: $item is not the '
              'source of a mockup (<screen>--<state>.dc.html; '
              'doc/spec/design.md, Screens)',
        ], reason: item);
      }
    });

    test('skips package lines', () {
      expect(_designRules('- Design: package (talker_flutter)\n'), isEmpty);
    });

    test('reads a design line that follows other text', () {
      expect(
        _designRules(
          '- **Permission dialog** in `widget/dialog/`: **Allow** (NTF-2). '
          'Design: doc/design/screen/notification/phone/canvas/permission--default.dc.html\n',
        ),
        [
          contains('permission--default.dc.html has no dark file'),
          'doc/spec/behavior/favorite.md:1: design lines: '
              'doc/design/screen/notification/phone/canvas/permission--default.dc.html '
              'does not exist',
        ],
      );
    });

    test('is clean when every source exists under doc/design/screen/', () {
      const empty =
          'doc/design/screen/favorite/phone/canvas/favorite-list--empty.dc.html';
      const dark =
          'doc/design/screen/favorite/phone/canvas/favorite-list--empty--dark.dc.html';

      expect(
        _designRules('- Design: $empty, $dark\n', existing: {empty, dark}),
        isEmpty,
      );
    });

    test('reports a light source without its dark source and the reverse', () {
      const light =
          'doc/design/screen/favorite/phone/canvas/favorite-list--empty.dc.html';
      const dark =
          'doc/design/screen/favorite/phone/canvas/favorite-list--loaded--dark.dc.html';

      expect(
        _designRules('- Design: $light, $dark\n', existing: {light, dark}),
        [
          'doc/spec/behavior/favorite.md:1: design lines: $light has no dark '
              'file doc/design/screen/favorite/phone/canvas/favorite-list--empty--dark.dc.html '
              'on the line (doc/spec/design.md, Screens)',
          'doc/spec/behavior/favorite.md:1: design lines: $dark has no light '
              'file doc/design/screen/favorite/phone/canvas/favorite-list--loaded.dc.html on '
              'the line (doc/spec/design.md, Screens)',
        ],
      );
    });

    test('reports a missing source and one outside doc/design/screen/', () {
      const dark =
          'doc/design/screen/favorite/phone/canvas/favorite-list--empty--dark.dc.html';
      const outside = 'doc/design/system/favorite--a.dc.html';
      const outsideDark = 'doc/design/system/favorite--a--dark.dc.html';
      expect(
        _designRules(
          '# Favorite\n'
          '- Design: doc/design/screen/favorite/phone/canvas/favorite-list--empty.dc.html, '
          '$dark, $outside, $outsideDark\n',
          existing: {dark, outside, outsideDark},
        ),
        [
          'doc/spec/behavior/favorite.md:2: design lines: '
              'doc/design/screen/favorite/phone/canvas/favorite-list--empty.dc.html does '
              'not exist',
          'doc/spec/behavior/favorite.md:2: design lines: $outside does not '
              'lie under doc/design/screen/<area>/<device>/canvas/',
          'doc/spec/behavior/favorite.md:2: design lines: $outsideDark does '
              'not lie under doc/design/screen/<area>/<device>/canvas/',
        ],
      );
    });

    test('reports a source outside a canvas of a device folder', () {
      for (final folder in ['favorite', 'favorite/canvas', 'favorite/watch']) {
        const name = 'favorite-list--empty';
        final light = 'doc/design/screen/$folder/$name.dc.html';
        final dark = 'doc/design/screen/$folder/$name--dark.dc.html';
        expect(
          _designRules('- Design: $light, $dark\n', existing: {light, dark}),
          [
            for (final item in [light, dark])
              'doc/spec/behavior/favorite.md:1: design lines: $item does not '
                  'lie under doc/design/screen/<area>/<device>/canvas/',
          ],
          reason: folder,
        );
      }
    });

    group('with the declared devices', () {
      const both = {
        'phone': ['portrait', 'landscape'],
        'tablet': ['portrait', 'landscape'],
      };

      /// The light and dark sources of [names] in the folder of [device].
      List<String> sources(String device, List<String> names) => [
        for (final name in names) ...[
          'doc/design/screen/favorite/$device/canvas/$name.dc.html',
          'doc/design/screen/favorite/$device/canvas/$name--dark.dc.html',
        ],
      ];

      List<String> rules(
        List<String> items,
        Map<String, List<String>> devices,
      ) => [
        for (final violation in checkDesignLines(
          {'doc/spec/behavior/favorite.md': '- Design: ${items.join(', ')}\n'},
          (_) => true,
          devices: devices,
        ))
          '$violation',
      ];

      test('is clean when each declared device has every state', () {
        expect(
          rules([
            ...sources('phone', ['l--a', 'l--b']),
            ...sources('tablet', [
              'l--a',
              'l--a--landscape',
              'l--b',
              'l--b--landscape',
            ]),
          ], both),
          isEmpty,
        );
        expect(
          rules(sources('phone', ['l--a']), const {
            'phone': ['portrait', 'landscape'],
          }),
          isEmpty,
        );
      });

      test('reports a device without a state or an orientation', () {
        expect(
          rules([
            ...sources('phone', ['l--a', 'l--b']),
            ...sources('tablet', ['l--a', 'l--a--landscape', 'l--b']),
          ], both),
          [
            'doc/spec/behavior/favorite.md:1: design lines: the line has no '
                'tablet mockup l--b--landscape (every declared device has '
                'each state; doc/spec/design.md, Screens)',
          ],
        );
        expect(rules(sources('phone', ['l--a']), both), [
          'doc/spec/behavior/favorite.md:1: design lines: the line has no '
              'tablet mockup l--a, l--a--landscape (every declared device has '
              'each state; doc/spec/design.md, Screens)',
        ]);
      });

      test('reports a device that is not declared', () {
        expect(
          rules(
            [
              ...sources('phone', ['l--a']),
              ...sources('tablet', ['l--a']),
            ],
            const {
              'phone': ['portrait'],
            },
          ),
          [
            'doc/spec/behavior/favorite.md:1: design lines: names mockups of '
                'tablet, which doc/spec/product.md, Devices does not declare',
          ],
        );
      });

      test('reports devices out of their order', () {
        expect(
          rules([
            ...sources('tablet', ['l--a', 'l--a--landscape']),
            ...sources('phone', ['l--a']),
          ], both),
          [
            'doc/spec/behavior/favorite.md:1: design lines: the mockups of '
                'each device come together, in the order phone, tablet '
                '(doc/spec/design.md, Screens)',
          ],
        );
      });
    });
  });

  group('design order', () {
    const sources = 'doc/design/screen/favorite/phone/canvas';

    List<String> orderRules(String line, List<String> order) => [
      for (final violation in checkDesignOrder(
        {'doc/spec/behavior/favorite.md': '# Favorite\n- Design: $line\n'},
        (path) => path == '$sources/canvas.json'
            ? utf8.encode(
                jsonEncode({
                  'order': [
                    'Main.dc.html',
                    for (final name in order) '$name.dc.html',
                  ],
                }),
              )
            : null,
      ))
        '$violation',
    ];

    String line(List<String> names) =>
        [for (final name in names) '$sources/$name.dc.html'].join(', ');

    test('is clean when each theme follows the canvas order', () {
      expect(
        orderRules(line(['l--a', 'l--a--dark', 'l--b', 'l--b--dark']), [
          'l--a',
          'l--b',
          'l--a--dark',
          'l--b--dark',
        ]),
        isEmpty,
      );
    });

    test('reports a theme whose order differs from the canvas', () {
      expect(
        orderRules(line(['l--b', 'l--b--dark', 'l--a', 'l--a--dark']), [
          'l--a',
          'l--b',
          'l--a--dark',
          'l--b--dark',
        ]),
        [
          'doc/spec/behavior/favorite.md:2: design lines: the light mockups '
              'are not in the order of $sources/canvas.json: l--a, l--b '
              '(doc/spec/design.md, Screens)',
          'doc/spec/behavior/favorite.md:2: design lines: the dark mockups '
              'are not in the order of $sources/canvas.json: l--a--dark, '
              'l--b--dark (doc/spec/design.md, Screens)',
        ],
      );
    });

    test('skips an area without a canvas and a pending line', () {
      expect([
        for (final violation in checkDesignOrder({
          'doc/spec/behavior/favorite.md':
              '- Design: pending\n- Design: ${line(['l--b', 'l--a'])}\n',
        }, (_) => null))
          '$violation',
      ], isEmpty);
    });

    test('leaves a canvas.json that is not JSON to the render rule', () {
      expect([
        for (final violation in checkDesignOrder({
          'doc/spec/behavior/favorite.md':
              '- Design: ${line(['l--b', 'l--a'])}\n',
        }, (_) => utf8.encode('{')))
          '$violation',
      ], isEmpty);
    });
  });

  group('literals', () {
    const page = 'lib/presentation/favorite_list/page/favorite_list_page.dart';

    List<String> literalRules(String content, {String path = page}) => [
      for (final violation in checkLiterals({path: content})) '$violation',
    ];

    test('is clean with tokens, the theme, 0 and non-design numbers', () {
      expect(
        literalRules('''
Widget build(BuildContext context) => SizedBox(
  height: AppSize.thumbnail,
  width: double.infinity,
  child: Padding(
    padding: const EdgeInsets.fromLTRB(AppSpacing.content, 0, 0.0, AppSpacing.item),
    child: Text('x', maxLines: 2, style: Theme.of(context).textTheme.bodySmall),
  ),
);
final radius = BorderRadius.circular(AppRadius.image);
final color = Theme.of(context).appColor.success;
final none = Colors.transparent;
final record = (AppSize.padding.\$1);
'''),
        isEmpty,
      );
    });

    test('reports each kind of literal design value', () {
      expect(
        literalRules('''
final a = Color(0xFF000000);
final b = [Color.fromARGB(255, 0, 0, 0), Color.fromRGBO(0, 0, 0, 1), Color.from(alpha: 1, red: 0, green: 0, blue: 0)];
final c = Colors.red;
final d = EdgeInsets.all(8);
final e = EdgeInsetsDirectional.only(start: AppSpacing.item, end: -4.5);
final f = SizedBox(height: 12, child: Text('x', maxLines: 2));
final g = SizedBox.square(dimension: AppSize.border * 2);
final h = BorderRadius.circular(6);
final i = Radius.circular(.5);
final j = TextStyle(fontSize: 14, fontFamily: 'Inter');
'''),
        [
          '$page:1: literals: Color(...) is a literal color; take colors from '
              'the theme (doc/spec/code-style.md, Widgets)',
          contains(':2: literals: Color.fromARGB(...) is a literal color'),
          contains(':2: literals: Color.fromRGBO(...) is a literal color'),
          contains(':2: literals: Color.from(...) is a literal color'),
          contains(':3: literals: Colors.red is a literal color'),
          contains(':4: literals: EdgeInsets.all(...) holds the literal 8'),
          contains(
            ':5: literals: EdgeInsetsDirectional.only(...) holds the '
            'literal 4.5',
          ),
          contains(':6: literals: SizedBox(...) holds the literal 12'),
          contains(':7: literals: SizedBox.square(...) holds the literal 2'),
          contains(
            ':8: literals: BorderRadius.circular(...) holds the '
            'literal 6',
          ),
          contains(':9: literals: Radius.circular(...) holds the literal .5'),
          contains(':10: literals: a literal fontSize'),
          contains(':10: literals: a literal fontFamily'),
        ],
      );
    });

    test('ignores code in strings and comments', () {
      expect(
        literalRules('''
// final a = Color(0xFF000000); EdgeInsets.all(8)
/* Colors.red, fontSize: 14 */
final b = 'SizedBox(height: 12) \${'Radius.circular(4)'}';
final c = TextStyle(fontFamily: AppFont.sans); // fontFamily: 'Inter'
'''),
        isEmpty,
      );
    });

    test('skips the theme folder, other layers and generated files', () {
      const code = 'final a = Colors.red;';
      for (final path in [
        'lib/presentation/_shared/theme/const/app_color.dart',
        'lib/app/app.dart',
        'lib/presentation/auth/bloc/auth_state.freezed.dart',
      ]) {
        expect(literalRules(code, path: path), isEmpty, reason: path);
      }
      expect(
        literalRules(
          code,
          path: 'lib/presentation/_shared/widget/state/message_view.dart',
        ),
        hasLength(1),
      );
    });
  });

  group('run', () {
    late Directory root;

    setUp(() => root = Directory.systemTemp.createTempSync('check_design_'));
    tearDown(() => root.deleteSync(recursive: true));

    void write(String path, String content) => File('${root.path}/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync(content);

    void writeProject() {
      write(tokensPath, _tokens);
      write(tokensCssPath, tokensCss(_tokens));
      for (final MapEntry(key: name, value: content) in _files().entries) {
        write('$tokenDir/$name', content);
      }
      write(elementPath, _element);
      for (final MapEntry(key: path, value: content) in _libFiles.entries) {
        write(path, content);
      }
      write('$behaviorDir/favorite.md', '- Design: pending\n');
    }

    test('returns 0 for a clean project', () {
      writeProject();
      final out = StringBuffer();

      expect(run(root, out), 0);
      expect('$out', 'No design violations.\n');
    });

    test('returns 1 when a token changes on one side', () {
      writeProject();
      write(tokensPath, _tokens.replaceFirst('"32px"', '"40px"'));
      final out = StringBuffer();

      expect(run(root, out), 1);
      expect('$out', contains('AppSpacing.emptyState is 32'));
    });

    test('returns 1 for a literal design value in a widget', () {
      writeProject();
      write(
        'lib/presentation/auth/widget/email_field.dart',
        'final color = Colors.red;\n',
      );
      final out = StringBuffer();

      expect(run(root, out), 1);
      expect('$out', contains('literals: Colors.red is a literal color'));
    });

    test('returns 1 when a row lists a consumer that does not import it', () {
      writeProject();
      write(elementPath, _element.replaceFirst('| `app` |', '| `auth` |'));
      final out = StringBuffer();

      expect(run(root, out), 1);
      expect('$out', contains('used by: the row of `MessengerMessage'));
    });

    test('returns 1 for a source that was never rendered', () {
      writeProject();
      write(
        '$screenDir/favorite/phone/canvas/favorite-list--empty.dc.html',
        '<x-dc>',
      );
      final out = StringBuffer();

      expect(run(root, out), 1);
      expect('$out', contains('no render record'));
    });

    test('reads the declared devices from product.md', () {
      writeProject();
      write(
        'doc/spec/product.md',
        '## Devices\n\n| Device | Orientations |\n|---|---|\n'
            '| phone | portrait |\n',
      );
      write('$screenDir/favorite/tablet/sheet.webp', 'sheet');
      final out = StringBuffer();

      expect(run(root, out), 1);
      expect(
        '$out',
        contains(
          '$screenDir/favorite/tablet:1: renders: tablet is not declared in '
          'doc/spec/product.md, Devices',
        ),
      );
    });

    test('reports missing tokens and element files', () {
      write('lib/presentation/_shared/theme/app_theme.dart', _theme);
      final out = StringBuffer();

      expect(run(root, out), 1);
      expect(
        '$out',
        contains('$tokensPath:1: tokens: the file does not exist'),
      );
      expect(
        '$out',
        contains('$elementPath:1: elements: the file does not exist'),
      );
    });
  });
}
