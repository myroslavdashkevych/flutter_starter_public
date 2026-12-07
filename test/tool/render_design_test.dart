import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/render_design.dart';
import '../../tool/src/design_files.dart';

/// The first bytes of a PNG of [width] by [height]: the signature and the
/// IHDR chunk's length, type, width and height.
List<int> _png(int width, int height) {
  final header = ByteData(24)
    ..setUint32(0, 0x89504e47)
    ..setUint32(4, 0x0d0a1a0a)
    ..setUint32(8, 13)
    ..setUint32(12, 0x49484452)
    ..setUint32(16, width)
    ..setUint32(20, height);
  return header.buffer.asUint8List();
}

/// A process that ends when [finish] is called and records [kill].
class _FakeProcess implements Process {
  final _exitCode = Completer<int>();
  bool killed = false;

  void finish(int code) => _exitCode.complete(code);

  @override
  Future<int> get exitCode => _exitCode.future;

  @override
  int get pid => 1;

  @override
  Stream<List<int>> get stdout => const Stream.empty();

  @override
  Stream<List<int>> get stderr => Stream.value(utf8.encode('err'));

  @override
  IOSink get stdin => throw UnimplementedError();

  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) => killed = true;
}

const _pubspec = '''
flutter:
  uses-material-design: true
  fonts:
    - family: Inter
      fonts:
        - asset: assets/font/inter/Inter-Regular.ttf
# A comment at column 0 stays inside the section.
        - asset: assets/font/inter/Inter-SemiBold.ttf
          weight: 600
    - family: 'JetBrains Mono'
      fonts:
        - asset: assets/font/mono/Mono-Medium.ttf
          weight: 500

flutter_launcher_icons:
  fonts:
    - family: Outside
''';

const _icons = '''
  static const IconData list = IconData(
    0xe384,
    fontFamily: 'MaterialIcons',
    matchTextDirection: true,
  );
  static const IconData list_outlined = IconData(0xf16d, fontFamily: 'MaterialIcons');
  static const IconData home = IconData(0xe318, fontFamily: 'MaterialIcons');
''';

String _artboard(String markup, {String head = ''}) =>
    '''
<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<script src="./support.js"></script>
$head
</head>
<body>
<x-dc>
<helmet>
<style>
body{margin:0}
</style>
</helmet>
$markup
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{}'>
class Component extends DCLogic {}
</script>
</body>
</html>
''';

const _designTokens = '''
{"color": {"themes": [{"id": "light"}], "tokens": [{"name": "surface", "value": "#fff"}]}}
''';

Matcher _throwsRender(String text) => throwsA(
  isA<RenderException>().having(
    (error) => error.message,
    'message',
    contains(text),
  ),
);

void main() {
  group('readBoards', () {
    test('takes the mockups in canvas order, by title or file name', () {
      final canvas = jsonEncode({
        'boards': {
          'Main.dc.html': {'w': 440, 'h': 600, 'title': 'Navigation'},
          'p.dc.html': {'w': 390, 'h': 844, 'title': 'home-shell--profile'},
          'home-shell--profile--dark.dc.html': {'w': 390.0, 'h': 844},
          'Notes.dc.html': {'w': 600, 'h': 400, 'title': 'Notes'},
          'single.dc.html': {'w': 600, 'h': 400},
        },
        'order': [
          'Main.dc.html',
          'home-shell--profile--dark.dc.html',
          'Notes.dc.html',
          'p.dc.html',
          'single.dc.html',
        ],
      });

      final (:mockups, :skipped) = readBoards(canvas);

      expect(mockups, [
        (
          file: 'home-shell--profile--dark.dc.html',
          width: 390,
          height: 844,
          name: 'home-shell--profile--dark',
        ),
        (
          file: 'p.dc.html',
          width: 390,
          height: 844,
          name: 'home-shell--profile',
        ),
      ]);
      expect(skipped, ['Notes', 'single']);
    });

    test('fails on a cover titled as a mockup', () {
      expect(
        () => readBoards(
          jsonEncode({
            'boards': {
              'Main.dc.html': {'w': 390, 'h': 844, 'title': 'home-shell--list'},
            },
            'order': ['Main.dc.html'],
          }),
        ),
        _throwsRender("Main.dc.html is the canvas's cover"),
      );
    });

    test('fails on a canvas without boards or order', () {
      expect(
        () => readBoards('{"boards": {}}'),
        throwsA(isA<RenderException>()),
      );
    });
  });

  test('readFontFaces reads the fonts section past comments and quotes', () {
    expect(readFontFaces(_pubspec), [
      (
        family: 'Inter',
        asset: 'assets/font/inter/Inter-Regular.ttf',
        weight: 400,
      ),
      (
        family: 'Inter',
        asset: 'assets/font/inter/Inter-SemiBold.ttf',
        weight: 600,
      ),
      (
        family: 'JetBrains Mono',
        asset: 'assets/font/mono/Mono-Medium.ttf',
        weight: 500,
      ),
    ]);
  });

  test('readIconCodepoints reads one-line and multi-line icons', () {
    expect(readIconCodepoints(_icons), {
      'list': 0xe384,
      'list_outlined': 0xf16d,
      'home': 0xe318,
    });
  });

  test('linkedStylesheets keeps local stylesheets in order', () {
    final artboard = _artboard(
      '',
      head:
          '<link rel="stylesheet" href="tokens.css">\n'
          '<link rel="icon" href="icon.png">\n'
          '<link href="ds/x/bundle.css" rel="stylesheet">\n'
          "<link rel='stylesheet' href='single.css'>\n"
          '<link rel="stylesheet" href="https://fonts.googleapis.com/css2">',
    );

    expect(linkedStylesheets(artboard), [
      'tokens.css',
      'ds/x/bundle.css',
      'single.css',
    ]);
  });

  group('buildPage', () {
    final icons = readIconCodepoints(_icons);

    String page(String markup, {List<String> stylesheets = const []}) =>
        buildPage(
          _artboard(markup),
          stylesheets: stylesheets,
          fontCss: '/* fonts */',
          icons: icons,
        );

    test('joins the stylesheets without @import, the helmet styles and '
        'fonts', () {
      final html = page(
        '<div>Hi</div>',
        stylesheets: [
          "@import url('https://fonts.googleapis.com/css2?x');\n.a{}",
          '.b{}',
        ],
      );

      expect(html, isNot(contains('@import')));
      expect(
        html,
        contains(
          '<style>\n\n.a{}\n.b{}\n</style>\n'
          '<style>\nbody{margin:0}\n</style>\n'
          '<style>\n/* fonts */\n</style>',
        ),
      );
      expect(html, contains('<body>\n<div>Hi</div>\n</body>'));
      expect(html, isNot(contains('helmet')));
      expect(html, isNot(contains('support.js')));
    });

    test('keeps the attributes of a helmet style', () {
      final html = buildPage(
        '<x-dc><helmet><style media="print">.p{}</style></helmet></x-dc>',
        stylesheets: const [],
        fontCss: '',
        icons: icons,
      );

      expect(html, contains('<style media="print">.p{}</style>'));
    });

    test('gives a filled icon its code point, an outlined its _outlined', () {
      final html = page(
        '<span class="fs-icon fill" aria-hidden="true">list</span>'
        '<span aria-hidden="true" class="fs-icon">\n  list\n</span>'
        '<span class="fs-icon">home</span>'
        '<span class="lab">list</span>',
      );

      expect(
        html,
        contains(
          '<span class="fs-icon fill" aria-hidden="true">&#xe384;</span>'
          '<span aria-hidden="true" class="fs-icon">&#xf16d;</span>'
          '<span class="fs-icon">&#xe318;</span>'
          '<span class="lab">list</span>',
        ),
      );
    });

    test('fails on an icon Flutter does not have', () {
      expect(
        () => page('<span class="fs-icon">no_such_icon</span>'),
        _throwsRender('no_such_icon'),
      );
    });

    test('fails on an fs-icon element it cannot read', () {
      for (final markup in [
        '<i class="fs-icon">list</i>',
        '<span class="fs-icon"><b>list</b></span>',
      ]) {
        expect(
          () => page(markup),
          _throwsRender('hold no single icon name'),
          reason: markup,
        );
      }
    });

    test('carries a policy that blocks scripts and every load but data:', () {
      expect(
        page('<div></div>'),
        contains(
          '<meta http-equiv="Content-Security-Policy" content="default-src '
          "'none'; style-src 'unsafe-inline'; font-src data:; "
          'img-src data:">',
        ),
      );
    });

    test('reads a single-quoted fs-icon class', () {
      expect(
        page("<span class='fs-icon'>home</span>"),
        contains("<span class='fs-icon'>&#xe318;</span>"),
      );
    });

    test('fails on a meta, base or link in the markup', () {
      for (final markup in [
        '<meta http-equiv="refresh" content="0;url=file:///x">',
        '<base href="https://example.com/">',
        "<link rel='stylesheet' href='x.css'>",
      ]) {
        expect(
          () => page(markup),
          _throwsRender('<meta>, <base> or <link>'),
          reason: markup,
        );
      }
    });

    test('fails on a script and on a file it would load', () {
      expect(() => page('<script>x()</script>'), _throwsRender('<script>'));
      for (final markup in [
        '<img src="photo.png">',
        "<img src='https://example.com/a.png'>",
        '<div style="background: url(a.png)"></div>',
      ]) {
        expect(
          () => page(markup),
          _throwsRender('loads a file'),
          reason: markup,
        );
      }
      expect(
        () => page('<div></div>', stylesheets: ['.a{background:url("b.png")}']),
        _throwsRender('loads a file'),
      );
      expect(page('<img src="data:image/png;base64,AA">'), contains('data:'));
    });

    test('fails on template syntax and on a page without <x-dc>', () {
      expect(() => page('<div>{{ title }}</div>'), _throwsRender('template'));
      expect(
        () => page('<sc-if value="x"></sc-if>'),
        _throwsRender('template'),
      );
      expect(
        () => buildPage(
          '<html></html>',
          stylesheets: const [],
          fontCss: '',
          icons: icons,
        ),
        _throwsRender('<x-dc>'),
      );
    });
  });

  group('files', () {
    late Directory temp;

    setUp(() => temp = Directory.systemTemp.createTempSync('render_files'));
    tearDown(() => temp.deleteSync(recursive: true));

    void writeConfig(String rootUri) =>
        File('${temp.path}/.dart_tool/package_config.json')
          ..createSync(recursive: true)
          ..writeAsStringSync(
            jsonEncode({
              'packages': [
                {'name': 'other', 'rootUri': 'file:///nowhere'},
                {'name': 'material_ui', 'rootUri': rootUri},
              ],
            }),
          );

    test('packageFile resolves an absolute and a relative root', () {
      writeConfig('file:///cache/material_ui-1.0.0');
      expect(
        packageFile(temp, 'material_ui', 'lib/src/icons.dart').path,
        '/cache/material_ui-1.0.0/lib/src/icons.dart',
      );

      writeConfig('../pkg/material_ui/');
      expect(
        packageFile(temp, 'material_ui', 'lib/src/icons.dart').path,
        endsWith('/pkg/material_ui/lib/src/icons.dart'),
      );
      expect(
        () => packageFile(temp, 'missing', 'lib/a.dart'),
        _throwsRender('pub get'),
      );
    });

    test('newestBrowser takes the newest shell, null without the cache', () {
      final old = File('${temp.path}/v1/shell-mac/chrome-headless-shell')
        ..createSync(recursive: true);
      final newest = File('${temp.path}/v2/shell-mac/chrome-headless-shell')
        ..createSync(recursive: true);
      old.setLastModifiedSync(DateTime.utc(2026));
      newest.setLastModifiedSync(DateTime.utc(2026, 6));

      expect(newestBrowser(temp), newest.path);
      expect(newestBrowser(Directory('${temp.path}/none')), isNull);
    });
  });

  test('pngSize reads the header and rejects other bytes', () {
    expect(pngSize(_png(780, 1688)), (780, 1688));
    expect(pngSize(utf8.encode('not a png, but long enough to read')), isNull);
    expect(pngSize(const [0x89, 0x50]), isNull);
  });

  group('startProcess', () {
    test('returns the exit code and output of a finished process', () {
      fakeAsync((async) {
        final process = _FakeProcess()..finish(3);
        ProcessResult? result;
        startProcess(
          'cwebp',
          const [],
          start: (_, _) async => process,
        ).then((value) => result = value);
        async.flushMicrotasks();

        expect(result?.exitCode, 3);
        expect(result?.stderr, 'err');
        expect(process.killed, isFalse);
      });
    });

    test('kills a process that runs past the timeout', () {
      fakeAsync((async) {
        final process = _FakeProcess();
        Object? error;
        startProcess(
          'shell',
          const [],
          start: (_, _) async => process,
        ).then<void>((_) {}, onError: (Object e) => error = e);

        async.elapse(const Duration(seconds: 59));
        expect(error, isNull);
        async.elapse(const Duration(seconds: 1));

        expect(
          error,
          isA<RenderException>().having(
            (e) => e.message,
            'message',
            'shell did not finish in 60 s',
          ),
        );
        expect(process.killed, isTrue);
      });
    });
  });

  group('run', () {
    late Directory temp;
    late Directory root;
    late Directory flutterRoot;
    late Directory canvas;
    late List<(String, List<String>)> calls;

    void writeCanvas(Map<String, Object?> json) =>
        File('${canvas.path}/project/canvas.json')
          ..createSync(recursive: true)
          ..writeAsStringSync(jsonEncode(json));

    String mockupFile() => '${canvas.path}/project/home-shell--list.dc.html';

    setUp(() {
      temp = Directory.systemTemp.createTempSync('render_design_test');
      root = Directory('${temp.path}/repo')..createSync();
      File('${root.path}/pubspec.yaml').writeAsStringSync(
        'flutter:\n  fonts:\n    - family: Inter\n      fonts:\n'
        '        - asset: assets/font/Inter.ttf\n',
      );
      File('${root.path}/assets/font/Inter.ttf')
        ..createSync(recursive: true)
        ..writeAsBytesSync([1, 2, 3]);
      File('${temp.path}/material_ui/lib/src/icons.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync(_icons);
      File('${root.path}/.dart_tool/package_config.json')
        ..createSync(recursive: true)
        ..writeAsStringSync(
          jsonEncode({
            'packages': [
              {'name': 'material_ui', 'rootUri': '../../material_ui/'},
            ],
          }),
        );
      flutterRoot = Directory('${temp.path}/flutter');
      File(
          '${flutterRoot.path}/bin/cache/artifacts/material_fonts/'
          'MaterialIcons-Regular.otf',
        )
        ..createSync(recursive: true)
        ..writeAsBytesSync([4, 5, 6]);
      canvas = Directory('${temp.path}/canvas');
      writeCanvas({
        'boards': {
          'Main.dc.html': {'w': 440, 'h': 600, 'title': 'Navigation'},
          'home-shell--list.dc.html': {
            'w': 390,
            'h': 844,
            'title': 'home-shell--list',
          },
        },
        'order': ['Main.dc.html', 'home-shell--list.dc.html'],
      });
      File('${canvas.path}/project/Main.dc.html')
          .writeAsStringSync(_artboard('<a href="home-shell--list.dc.html">'));
      File(mockupFile()).writeAsStringSync(
        _artboard(
          '<span class="fs-icon fill">list</span>',
          head: '<link rel="stylesheet" href="tokens.css">',
        ),
      );
      File('${canvas.path}/project/tokens.css')
          .writeAsStringSync(':root{--surface:#fff}');
      File('${root.path}/$designTokensPath')
        ..createSync(recursive: true)
        ..writeAsStringSync(_designTokens);
      File('${root.path}/$tokensCssPath')
          .writeAsStringSync(tokensCss(_designTokens));
      File('${root.path}/$elementCssPath').writeAsStringSync('.fs-x {}\n');
      calls = [];
    });

    String areaFile(String name) =>
        '${root.path}/doc/design/screen/navigation/phone/$name';

    String canvasItem(String name) => areaFile('canvas/$name');

    tearDown(() => temp.deleteSync(recursive: true));

    /// Records each call; the browser writes its screenshot unless
    /// [noPng], at the size its window and scale ask for (or [pngWidth]
    /// wide), cwebp its output, [failing] exits with 1 and [missing] cannot
    /// be started.
    Future<ProcessResult> fakeProcess(
      String executable,
      List<String> arguments, {
      String? failing,
      String? missing,
      bool noPng = false,
      int? pngWidth,
    }) async {
      calls.add((executable, arguments));
      if (executable == missing) {
        throw ProcessException(executable, arguments, 'No such file', 2);
      }
      if (executable == failing) return ProcessResult(0, 1, '', 'boom');
      String value(String name) => arguments
          .firstWhere((argument) => argument.startsWith(name))
          .substring(name.length);
      for (final argument in arguments) {
        if (argument.startsWith('--screenshot=') && !noPng) {
          final [width, height] = value('--window-size=').split(',');
          final scale = int.parse(value('--force-device-scale-factor='));
          File(argument.substring('--screenshot='.length)).writeAsBytesSync(
            _png(
              pngWidth ?? int.parse(width) * scale,
              int.parse(height) * scale,
            ),
          );
        }
      }
      if (executable == 'cwebp') File(arguments.last).writeAsStringSync('webp');
      return ProcessResult(0, 0, '', '');
    }

    Future<int> runTool(
      StringBuffer out, {
      List<String>? args,
      String? failing,
      String? missing,
      bool noPng = false,
      int? pngWidth,
      String? browser = 'shell',
    }) => run(
      args ??
          [
            '--canvas',
            canvas.path,
            '--area',
            'navigation',
            '--device',
            'phone',
          ],
      root,
      out,
      flutterRoot: flutterRoot,
      browser: browser,
      runProcess: (executable, arguments) => fakeProcess(
        executable,
        arguments,
        failing: failing,
        missing: missing,
        noPng: noPng,
        pngWidth: pngWidth,
      ),
    );

    test('renders each mockup at 2x and the sheet at 1x, lossless', () async {
      final out = StringBuffer();

      final code = await runTool(out);

      expect(code, 0, reason: '$out');
      expect(File(areaFile('sheet.webp')).readAsStringSync(), 'webp');
      expect(File(areaFile('home-shell--list.webp')).existsSync(), isFalse);
      expect(
        '$out',
        'doc/design/screen/navigation/phone/sheet.webp: 1064x1354\n'
            'doc/design/screen/navigation/phone/render.json: written\n',
      );
      expect(calls.map((call) => call.$1), ['shell', 'shell', 'cwebp']);
      final mockupArgs = calls.first.$2;
      expect(
        mockupArgs,
        containsAll([
          '--single-process',
          '--window-size=390,844',
          '--force-device-scale-factor=2',
        ]),
      );
      expect(
        File.fromUri(Uri.parse(mockupArgs.last)).path,
        endsWith('home-shell--list.html'),
      );
      expect(
        calls[1].$2,
        containsAll([
          '--window-size=1064,1354',
          '--force-device-scale-factor=1',
        ]),
      );
      expect(calls.last.$2.take(2), ['-lossless', '-quiet']);
      expect(calls.last.$2.last, areaFile('sheet.webp'));
    });

    test('--mockup writes one PNG at 2x to build/design', () async {
      expect(await runTool(StringBuffer()), 0);
      calls.clear();
      final out = StringBuffer();

      expect(
        await runTool(
          out,
          args: [
            '--area',
            'navigation',
            '--device',
            'phone',
            '--mockup',
            'home-shell--list',
          ],
        ),
        0,
      );
      expect(
        '$out',
        'build/design/navigation/phone/home-shell--list.png: 780x1688\n',
      );
      expect(
        pngSize(
          File(
            '${root.path}/build/design/navigation/phone/home-shell--list.png',
          ).readAsBytesSync(),
        ),
        (780, 1688),
      );
      expect(calls, hasLength(1));

      final unknown = StringBuffer();
      expect(
        await runTool(
          unknown,
          args: [
            '--area',
            'navigation',
            '--device',
            'phone',
            '--mockup',
            'home-shell--gone',
          ],
        ),
        1,
      );
      expect('$unknown', contains('navigation/phone has no mockup'));
    });

    test('--images renders the showcase and each page, and records them', () async {
      expect(await runTool(StringBuffer()), 0);
      File('${root.path}/$imageDir/structure.html')
        ..createSync(recursive: true)
        ..writeAsStringSync(
          '<!doctype html>\n<html data-width="800" data-height="600"><head>'
          '</head><body>layers</body></html>\n',
        );
      File('${root.path}/$showcasePath')
        ..createSync(recursive: true)
        ..writeAsStringSync(
          jsonEncode({
            'title': 'App & co',
            'subtitle': 'A demo',
            'tags': ['One'],
            'tiles': [
              {
                'mockup': 'navigation/home-shell--list',
                'title': 'List',
                'caption': 'the list',
              },
            ],
          }),
        );
      calls.clear();
      final out = StringBuffer();

      expect(await runTool(out, args: ['--images']), 0, reason: '$out');
      expect(
        '$out',
        '$showcaseImagePath: 534x1254\n'
            '$imageDir/structure.webp: 800x600\n'
            '$imageRecordPath: written\n',
      );
      expect(calls.map((call) => call.$1), [
        'shell',
        'shell',
        'cwebp',
        'shell',
        'cwebp',
      ]);
      final record = decodeRecord(
        File('${root.path}/$imageRecordPath').readAsStringSync(),
      )!;
      expect(
        record.inputs.keys,
        containsAll([
          showcasePath,
          'doc/design/screen/navigation/phone/canvas/home-shell--list.dc.html',
          '$imageDir/structure.html',
          tokensCssPath,
        ]),
      );
      expect(record.outputs.keys, [
        showcaseImagePath,
        '$imageDir/structure.webp',
      ]);

      final all = StringBuffer();
      expect(await runTool(all, args: ['--all']), 0);
      expect(
        '$all',
        allOf(
          contains('doc/design/screen/navigation/phone/sheet.webp'),
          contains(showcaseImagePath),
        ),
      );
    });

    test('exits with 1 when a command fails or cannot start', () async {
      final failed = StringBuffer();
      expect(await runTool(failed, failing: 'cwebp'), 1);
      expect('$failed', contains('cwebp exited with 1: boom'));

      final missing = StringBuffer();
      expect(await runTool(missing, missing: 'cwebp'), 1);
      expect(
        '$missing',
        contains('cannot run cwebp, install it (doc/guide/setup.md'),
      );
    });

    test('exits with 1 without a browser or a screenshot', () async {
      final noBrowser = StringBuffer();
      expect(await runTool(noBrowser, browser: null), 1);
      expect('$noBrowser', contains('no chrome-headless-shell'));

      final noPng = StringBuffer();
      expect(await runTool(noPng, noPng: true), 1);
      expect('$noPng', contains('wrote no PNG for home-shell--list'));

      final wrongSize = StringBuffer();
      expect(await runTool(wrongSize, pngWidth: 390), 1);
      expect('$wrongSize', contains('is (390, 1688), not (780, 1688)'));
    });

    test('imports the canvas under mockup names and records the render', () async {
      File(canvasItem('old--gone.dc.html'))
        ..createSync(recursive: true)
        ..writeAsStringSync('old');
      File(canvasItem('notes.md')).writeAsStringSync('kept');

      expect(await runTool(StringBuffer()), 0);

      expect(File(canvasItem('old--gone.dc.html')).existsSync(), isFalse);
      expect(File(canvasItem('notes.md')).existsSync(), isTrue);
      final source = File(canvasItem('home-shell--list.dc.html'));
      expect(source.readAsStringSync(), File(mockupFile()).readAsStringSync());
      expect(
        File(canvasItem('Main.dc.html')).readAsStringSync(),
        File('${canvas.path}/project/Main.dc.html').readAsStringSync(),
      );
      expect(
        jsonDecode(File(canvasItem('canvas.json')).readAsStringSync()),
        laidOutCanvas(
          jsonDecode(
            File('${canvas.path}/project/canvas.json').readAsStringSync(),
          ) as Map<String, Object?>,
        ),
      );
      String hash(String path) =>
          fingerprint(File('${root.path}/$path').readAsBytesSync());
      final record = decodeRecord(
        File(areaFile('render.json')).readAsStringSync(),
      )!;
      expect(record.inputs, {
        for (final path in [
          'doc/design/screen/navigation/phone/canvas/canvas.json',
          'doc/design/screen/navigation/phone/canvas/home-shell--list.dc.html',
          tokensCssPath,
          elementCssPath,
          'assets/font/Inter.ttf',
        ])
          path: hash(path),
      });
      expect(record.outputs, {
        'doc/design/screen/navigation/phone/sheet.webp': fingerprint(
          utf8.encode('webp'),
        ),
      });
    });

    test('renders an area from the repository without --canvas', () async {
      expect(await runTool(StringBuffer()), 0);
      calls.clear();
      File(mockupFile()).deleteSync();

      final out = StringBuffer();
      expect(
        await runTool(out, args: ['--area', 'navigation', '--device', 'phone']),
        0,
      );
      expect(
        '$out',
        startsWith('doc/design/screen/navigation/phone/sheet.webp'),
      );
      expect(calls, hasLength(3));
    });

    test('--all renders every device folder of every area', () async {
      expect(await runTool(StringBuffer()), 0);
      final tablet = Directory(
        '${root.path}/doc/design/screen/navigation/tablet/canvas',
      )..createSync(recursive: true);
      for (final file in Directory(areaFile('canvas')).listSync()) {
        if (file is File) {
          file.copySync('${tablet.path}/${file.uri.pathSegments.last}');
        }
      }
      final out = StringBuffer();

      expect(await runTool(out, args: ['--all']), 0, reason: '$out');
      expect(
        '$out',
        allOf(
          contains('doc/design/screen/navigation/phone/sheet.webp'),
          contains('doc/design/screen/navigation/tablet/sheet.webp'),
        ),
      );
    });

    test(
      'refuses an artboard that is not a mockup or not named after it',
      () async {
        final board = {'w': 390, 'h': 844, 'title': 'home-shell--list'};
        final cover = {'w': 440, 'h': 600};
        final cases = {
          'not mockup names: Home-shell--list': {
            'Main.dc.html': cover,
            'home-shell--list.dc.html': board,
            'Typo.dc.html': {'w': 390, 'h': 844, 'title': 'Home-shell--list'},
          },
          'Other.dc.html is not named home-shell--list.dc.html': {
            'Main.dc.html': cover,
            'Other.dc.html': board,
          },
          "Main.dc.html is the canvas's cover, not the mockup": {
            'Main.dc.html': board,
          },
          'the canvas does not open on its cover': {
            'home-shell--list.dc.html': board,
            'Main.dc.html': cover,
          },
        };
        for (final MapEntry(key: error, value: boards) in cases.entries) {
          writeCanvas({'boards': boards, 'order': boards.keys.toList()});
          final out = StringBuffer();

          expect(await runTool(out), 1, reason: error);
          expect('$out', contains(error));
        }
        expect(calls, isEmpty);
      },
    );

    test('refuses a canvas without its cover', () async {
      File('${canvas.path}/project/Main.dc.html').deleteSync();
      final out = StringBuffer();

      expect(await runTool(out), 1);
      expect('$out', contains('the canvas has no cover Main.dc.html'));
      expect(File(canvasItem('canvas.json')).existsSync(), isFalse);
    });

    test(
      'refuses an artboard of the repository not named after its mockup',
      () async {
        File(canvasItem('canvas.json'))
          ..createSync(recursive: true)
          ..writeAsStringSync(
            jsonEncode({
              'boards': {
                'Main.dc.html': {'w': 440, 'h': 600},
                'Other.dc.html': {
                  'w': 390,
                  'h': 844,
                  'title': 'home-shell--list',
                },
              },
              'order': ['Main.dc.html', 'Other.dc.html'],
            }),
          );
        final unnamed = StringBuffer();

        expect(
          await runTool(
            unnamed,
            args: ['--area', 'navigation', '--device', 'phone'],
          ),
          1,
        );
        expect(
          '$unnamed',
          contains('Other.dc.html is not named home-shell--list.dc.html'),
        );
        expect(calls, isEmpty);
      },
    );

    test('refuses a canvas whose design system copies differ', () async {
      final copies = {
        'tokens.css': ':root{--surface:#000}',
        'ds/app/tokens.json': '{"color": {}}',
        'ds/app/components/bundle.css': '.fs-y {}\n',
      };
      for (final MapEntry(key: path, value: content) in copies.entries) {
        final file = File('${canvas.path}/project/$path');
        final original = file.existsSync() ? file.readAsStringSync() : null;
        file
          ..createSync(recursive: true)
          ..writeAsStringSync(content);
        final out = StringBuffer();

        expect(await runTool(out), 1, reason: path);
        expect('$out', contains("the canvas's $path differs"), reason: path);
        if (original == null) {
          file.deleteSync();
        } else {
          file.writeAsStringSync(original);
        }
      }
      File('${canvas.path}/project/ds/app/tokens.json')
          .writeAsStringSync(' $_designTokens');
      File('${canvas.path}/project/ds/app/components/bundle.css')
          .writeAsStringSync('.fs-x {}\n');
      expect(await runTool(StringBuffer()), 0);
    });

    test('refuses a tokens.css that differs from tokens.json', () async {
      File('${root.path}/$tokensCssPath').writeAsStringSync(':root {}\n');
      final out = StringBuffer();

      expect(await runTool(out), 1);
      expect('$out', contains('$tokensCssPath differs from $designTokensPath'));
      expect(calls, isEmpty);
    });

    test('--tokens writes tokens.css from tokens.json', () async {
      File('${root.path}/$tokensCssPath').deleteSync();
      final out = StringBuffer();

      expect(await runTool(out, args: ['--tokens'], browser: null), 0);
      expect(
        File('${root.path}/$tokensCssPath').readAsStringSync(),
        tokensCss(_designTokens),
      );
      expect('$out', '$tokensCssPath: written\n');
    });

    test(
      'exits with 1 on a canvas, stylesheet or pubspec it cannot use',
      () async {
        final otherSheet = StringBuffer();
        File(mockupFile()).writeAsStringSync(
          _artboard('', head: '<link rel="stylesheet" href="other.css">'),
        );
        expect(await runTool(otherSheet), 1);
        expect('$otherSheet', contains('links other.css; an artboard links'));

        final noFonts = StringBuffer();
        File('${root.path}/pubspec.yaml').writeAsStringSync('name: x\n');
        expect(await runTool(noFonts), 1);
        expect('$noFonts', contains('pubspec.yaml declares no fonts'));

        final empty = StringBuffer();
        writeCanvas({'boards': <String, Object?>{}, 'order': <String>[]});
        expect(await runTool(empty), 1);
        expect('$empty', contains('the canvas has no mockup'));

        final malformed = StringBuffer();
        File('${canvas.path}/project/canvas.json').writeAsStringSync('{');
        expect(await runTool(malformed), 1);
        expect('$malformed', startsWith('error: '));
        expect(calls, isEmpty);
      },
    );

    test(
      'exits with 2 on missing or unknown arguments and a bad area',
      () async {
        for (final args in [
          <String>[],
          ['--canvas', canvas.path],
          ['--tokens', '--area', 'navigation'],
          [
            '--canvas',
            canvas.path,
            '--area',
            'Navigation',
            '--device',
            'phone',
          ],
          ['--canvas', canvas.path, '--area', 'navigation', '--browser', 'x'],
          ['--canvas', canvas.path, '--area'],
          ['--canvas', canvas.path, '--area', 'navigation'],
          ['--area', 'navigation', '--device', 'watch'],
          ['--device', 'phone'],
          ['--mockup', 'home-shell--list'],
          [
            '--canvas',
            canvas.path,
            '--area',
            'navigation',
            '--device',
            'phone',
            '--mockup',
            'a',
          ],
          ['--all', '--images'],
        ]) {
          expect(await runTool(StringBuffer(), args: args), 2, reason: '$args');
        }
        expect(calls, isEmpty);
      },
    );
  });

  group('pages', () {
    Tile tile(String name, {int height = 844}) =>
        (name: name, width: 390, height: height, png: _png(780, height * 2));

    test('sheetPage puts each dark tile under its light one', () {
      final page = sheetPage('profile/phone', [
        tile('profile--b--dark'),
        tile('profile--a'),
        tile('profile--b', height: 1000),
        tile('profile--a--dark'),
      ], css: '');

      // Margin 64 and header 120; per theme a heading 80, a screen 60, the
      // row's tallest tile (1000 light, 844 dark), its caption 42 and the
      // row gap 40; the last gap gives way to the margin. Two tiles are
      // narrower than the header, which keeps the sheet 1000 + 64 wide.
      expect(page.width, 1064);
      expect(
        page.height,
        64 + 120 + (80 + 60 + 1000 + 42 + 40) + (80 + 60 + 844 + 42) + 64,
      );
      const darkTop = 324 + 1000 + 42 + 40 + 80 + 60;
      final light = page.html.indexOf('>Light<');
      final dark = page.html.indexOf('>Dark<');
      expect(page.html.indexOf('left:64px;top:324px'), greaterThan(light));
      expect(page.html.indexOf('left:502px;top:324px'), greaterThan(light));
      expect(
        page.html.indexOf('left:502px;top:${darkTop}px'),
        greaterThan(dark),
      );
      expect(
        page.html,
        contains('left:502px;top:${darkTop + 844 + 12}px;width:390px">b</div>'),
      );
      expect(page.html, contains('>2 states · light, then dark · '));
      expect(page.html, contains('Content-Security-Policy'));
    });

    test('sheetPage keeps a narrow area as wide as its header', () {
      expect(sheetPage('a/phone', [tile('x--y')], css: '').width, 1064);
    });

    test('sheetPage names the area, the device and their folder', () {
      final html = sheetPage('profile/tablet', [tile('x--y')], css: '').html;

      expect(html, contains('>profile · tablet<'));
      expect(
        html,
        contains(
          '${const HtmlEscape().convert('doc/design/screen/profile/tablet/')}<',
        ),
      );
    });

    test('showcasePage escapes its texts and cuts tiles to the phone', () {
      final page = showcasePage(
        (
          title: 'A & B',
          subtitle: '<sub>',
          tags: ['t'],
          tiles: [(mockup: 'a/x--y', title: 'T', caption: 'C')],
        ),
        [tile('x--y', height: 1068)],
        css: '',
      );

      expect(page.html, contains('A &amp; B'));
      expect(page.html, contains('&lt;sub&gt;'));
      expect(page.html, contains('data-theme="dark"'));
      expect(page.html, contains('height:844px'));
      expect((page.width, page.height), (534, 1254));
    });
  });

  group('imagePage', () {
    const page =
        '<!doctype html>\n<html data-theme="dark" data-height="600" '
        'data-width="800"><head><style>p{}</style></head><body></body></html>';

    test(
      'puts the policy and the css first into the head and reads the size',
      () {
        final built = imagePage(page, css: ':root{--a:1}');

        expect((built.width, built.height), (800, 600));
        final head = built.html.indexOf('<head>') + '<head>'.length;
        expect(
          built.html.substring(head),
          startsWith('<meta charset="utf-8">\n<meta http-equiv='),
        );
        expect(
          built.html.indexOf(':root{--a:1}'),
          lessThan(built.html.indexOf('p{}')),
        );
      },
    );

    test('fails on a page without its size or head, or not static', () {
      for (final (source, error) in [
        ('<html data-width="800"><head></head></html>', 'needs <html'),
        ('<html data-width="8" data-height="6"></html>', 'needs <html'),
        (page.replaceFirst('<body>', '<body><script>'), 'static'),
        (page.replaceFirst('<body>', '<body><img src="a.png">'), 'static'),
        (page.replaceFirst('<head>', '<head><link rel="x">'), 'static'),
      ]) {
        expect(
          () => imagePage(source, css: ''),
          _throwsRender(error),
          reason: source,
        );
      }
    });
  });

  group('readShowcase', () {
    test('reads the title, subtitle, tags and tiles', () {
      final showcase = readShowcase(
        jsonEncode({
          'title': 't',
          'subtitle': 's',
          'tags': ['a'],
          'tiles': [
            {'mockup': 'auth/sign-in--form', 'title': 'T', 'caption': 'C'},
          ],
        }),
      );

      expect(showcase.tiles.single.mockup, 'auth/sign-in--form');
      expect(showcase.tags, ['a']);
    });

    test('fails on a file without tiles or with a malformed tile', () {
      expect(
        () => readShowcase('{"title": "t", "subtitle": "s", "tags": []}'),
        _throwsRender('at least one tile'),
      );
      for (final mockup in ['sign-in--form', 'auth/Main', 'a/b/c--d']) {
        expect(
          () => readShowcase(
            jsonEncode({
              'title': 't',
              'subtitle': 's',
              'tags': <String>[],
              'tiles': [
                {'mockup': mockup, 'title': 'T', 'caption': 'C'},
              ],
            }),
          ),
          _throwsRender('a tile needs "mockup" as <area>/<mockup name>'),
          reason: mockup,
        );
      }
    });
  });
}
