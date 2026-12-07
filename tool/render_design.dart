// Renders the Design canvases stored in
// doc/design/screen/<area>/<device>/canvas/ (a device folder, `<device>`
// `phone` or `tablet`) to the pictures people look at (doc/guide/setup.md,
// Design mockups):
// - every artboard but the cover (`Main.dc.html`, the canvas's entry, which
//   is never rendered and comes first in the canvas's `order`) is a mockup:
//   its title (or file name without `.dc.html`) is a mockup name,
//   `<screen>--<state>` with an optional `--landscape` and an optional
//   `--dark`, and its file is `<name>.dc.html`;
// - with --canvas, first imports a canvas saved to a folder: it refuses a
//   canvas without its cover, with an artboard that breaks the rule above, or
//   whose copies of the tokens (`project/tokens.css`,
//   `project/ds/*/tokens.json`) or of the element styles
//   (`project/ds/*/components/bundle.css`) differ from doc/design/system/;
//   then it replaces the `canvas.json` (laid out by the template of
//   doc/spec/design.md, Screens: order, positions and row notes), cover and
//   artboards of the device folder's `canvas/`, and removes the sources of
//   mockups the canvas no longer has;
// - refuses when doc/design/system/tokens.css differs from what --tokens
//   writes from tokens.json;
// - turns each .dc.html into a plain page: the stylesheets its head links
//   (`tokens.css` is doc/design/system/tokens.css,
//   `ds/<folder>/components/bundle.css` is doc/design/system/element.css; no
//   other is allowed), without `@import` rules, the <style> elements of its
//   <helmet> and the markup inside <x-dc>. The fonts are the app's own: the
//   families of pubspec.yaml `fonts:` and Flutter's Material Icons, whose
//   code point (from the `Icons` of material_ui, which the app imports)
//   replaces the icon name of every `fs-icon` element (the filled icon with
//   the `fill` class, else its `_outlined` form);
// - screenshots each page at 2x with chrome-headless-shell, in one process,
//   which the agent sandbox needs, and checks the size of the PNG;
// - --area with --device places the device folder's mockups at 1x on its
//   overview sheet (the light mockups, then the dark ones, one row per screen
//   in canvas order, each with its state name), screenshots the sheet,
//   converts it with `cwebp -lossless` to the folder's `sheet.webp` and
//   writes its render.json: the
//   fingerprints of its canvas.json, both stylesheets, each font file and
//   each mockup source, and of the sheet, which tool/check_design.dart
//   compares with the files;
// - --images renders the README images of doc/image/: the showcase (the
//   phone mockups that showcase.json names, with their titles and captions)
//   to screen.webp, and each static HTML page `<name>.html`, sized by
//   `data-width` and `data-height` on its <html>, to `<name>.webp`, both with
//   the token stylesheet and the app's fonts; then doc/image/render.json;
// - --area <area> --device <device> --mockup <name> writes the one mockup as
//   a PNG at 2x to build/design/<area>/<device>/<name>.png, which git
//   ignores, to show on request;
// - --all renders every device folder and then the README images.
// --tokens writes doc/design/system/tokens.css from tokens.json.
// The browser runs without its own sandbox, so every page carries a Content
// Security Policy that blocks every script and every load but `data:` URLs
// (doc/spec/security.md, Agent access). For a clear error, template syntax
// (`{{`, `<sc-`), a <script>, a `src` or `url()` that is not a `data:` URL,
// and a <meta>, <base> or <link> in the markup fail the run before it. So do
// an `fs-icon` element without one icon name and a pubspec.yaml without fonts.
//
// Usage: fvm dart run tool/render_design.dart [--canvas <dir>] --area <area>
//          --device <device>
//        fvm dart run tool/render_design.dart --area <area> --device <device>
//          --mockup <name>
//        fvm dart run tool/render_design.dart --images | --all | --tokens
// <dir> holds the canvas's `project/` folder. The browser is the newest
// chrome-headless-shell under ~/.cache/chrome-headless-shell.
// Exit codes: 0, 1 when a step fails, 2 for an argument.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'src/design_files.dart';
import 'src/devices.dart';

const _browserCache = '.cache/chrome-headless-shell';
const _scale = 2;
const _procedure = 'doc/guide/setup.md, Design mockups';
const _singleDir = 'build/design';
const _contentSecurityPolicy =
    '<meta http-equiv="Content-Security-Policy" content="default-src '
    "'none'; style-src 'unsafe-inline'; font-src data:; img-src data:\">";

// The sheet's layout in CSS pixels.
const _sheetMargin = 64;
const _sheetGap = 48;
const _sheetRowGap = 40;
const _sheetHeader = 120;
const _sheetTheme = 80;
const _sheetScreen = 60;
const _sheetCaption = 42;

/// The right edge of the header and of the widest screen name, so a narrow
/// area keeps them on the sheet.
const _sheetMinWidth = 1000;

// The showcase's layout in CSS pixels.
const _showMargin = 72;
const _showGap = 56;
const _showHeader = 160;
const _showPhone = 844;
const _showLabels = 106;

final _elementSheet = RegExp(r'^ds/[^/]+/components/bundle\.css$');
final _areaName = RegExp(r'^[a-z][a-z0-9_]*$');
final _link = RegExp(r'<link\b[^>]*>');
final _attribute = RegExp(r'''([\w-]+)=(?:"([^"]*)"|'([^']*)')''');
final _helmet = RegExp(r'<helmet>(.*?)</helmet>', dotAll: true);
final _style = RegExp(r'<style\b[^>]*>.*?</style>', dotAll: true);
final _import = RegExp(r'@import\s+url\([^)]*\)\s*;');
final _iconSpan = RegExp(r'<span\b([^>]*)>\s*([a-z0-9_]+)\s*</span>');
final _classAttribute = RegExp(r'''\bclass=(?:"([^"]*)"|'([^']*)')''');
final _script = RegExp(r'<script\b', caseSensitive: false);
final _headTag = RegExp(r'<(?:meta|base|link)\b', caseSensitive: false);
final _htmlTag = RegExp(r'<html\b[^>]*>', caseSensitive: false);
final _externalSource = RegExp(
  r'''\bsrc\s*=\s*(?!["']?data:)|\burl\(\s*(?!["']?data:)''',
  caseSensitive: false,
);
final _iconData = RegExp(
  r'static const IconData (\w+) = IconData\(\s*(0x[0-9a-fA-F]+)',
);
final _fontsKey = RegExp(r'^(\s*)fonts:\s*$');
final _family = RegExp(r'^\s*-\s*family:\s*(.+?)\s*$');
final _asset = RegExp(r'^\s*-\s*asset:\s*(\S+)\s*$');
final _weight = RegExp(r'^\s*weight:\s*(\d+)\s*$');
final _quotes = RegExp(r'''^["']|["']$''');

/// An artboard to render: its file under `project/`, its size in CSS pixels
/// and its mockup name.
typedef Board = ({String file, int width, int height, String name});

/// A rendered mockup to place on a page: its name, its size in CSS pixels and
/// its PNG at 2x.
typedef Tile = ({String name, int width, int height, List<int> png});

/// One tile of the showcase: the mockup as `<area>/<name>`, a title and a
/// caption.
typedef ShowcaseTile = ({String mockup, String title, String caption});

/// The content of doc/image/showcase.json.
typedef Showcase = ({
  String title,
  String subtitle,
  List<String> tags,
  List<ShowcaseTile> tiles,
});

/// A page to screenshot at 1x: its HTML and its size in CSS pixels.
typedef Page = ({String html, int width, int height});

/// One font face of pubspec.yaml `fonts:`.
typedef FontFace = ({String family, String asset, int weight});

/// Runs an executable with arguments to its end, as [startProcess] does.
typedef RunProcess = Future<ProcessResult> Function(
  String executable,
  List<String> arguments,
);

/// A step that cannot go on: a malformed canvas or a failed command.
class RenderException implements Exception {
  RenderException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The artboards of [canvasJson] (the content of `project/canvas.json`) in
/// the canvas's `order`, without the cover (`Main.dc.html`): the [Board] of
/// each whose name is a mockup name, and the names of the others. Throws a
/// [RenderException] when the cover is titled as a mockup.
({List<Board> mockups, List<String> skipped}) readBoards(String canvasJson) {
  final Object? json = jsonDecode(canvasJson);
  if (json case {
    'boards': final Map<String, Object?> boards,
    'order': final List<Object?> order,
  }) {
    final mockups = <Board>[];
    final skipped = <String>[];
    for (final file in order.whereType<String>()) {
      if (boards[file]
          case final Map<String, Object?> entry &&
              {'w': final num width, 'h': final num height}) {
        final name = _boardName(file, entry);
        if (file == coverFile) {
          if (mockupName.hasMatch(name)) {
            throw RenderException(
              '$coverFile is the canvas\'s cover, not the mockup $name: name '
              'the artboard $name$sourceSuffix ($_procedure)',
            );
          }
        } else if (mockupName.hasMatch(name)) {
          mockups.add((
            file: file,
            width: width.round(),
            height: height.round(),
            name: name,
          ));
        } else {
          skipped.add(name);
        }
      }
    }
    return (mockups: mockups, skipped: skipped);
  }
  throw RenderException('canvas.json has no "boards" and "order"');
}

/// The showcase in [showcaseJson] (the content of doc/image/showcase.json).
/// Throws a [RenderException] for a file without a title, a subtitle, tags
/// or tiles, or with a tile whose mockup is not `<area>/<mockup name>`.
Showcase readShowcase(String showcaseJson) {
  if (jsonDecode(showcaseJson)
      case {
        'title': final String title,
        'subtitle': final String subtitle,
        'tags': final List<Object?> tags,
        'tiles': final List<Object?> tiles,
      }
      when tiles.isNotEmpty) {
    return (
      title: title,
      subtitle: subtitle,
      tags: tags.whereType<String>().toList(),
      tiles: [
        for (final tile in tiles)
          switch (tile) {
            {
              'mockup': final String mockup,
              'title': final String title,
              'caption': final String caption,
            }
                when _isShowcaseMockup(mockup) =>
              (mockup: mockup, title: title, caption: caption),
            _ => throw RenderException(
              '$showcasePath: a tile needs "mockup" as <area>/<mockup name>, '
              '"title" and "caption"',
            ),
          },
      ],
    );
  }
  throw RenderException(
    '$showcasePath needs "title", "subtitle", "tags" and at least one tile',
  );
}

/// The overview sheet of the device folder [folder] (`<area>/<device>`) with
/// [tiles] (its mockups in canvas order), at 1x: a header with the area and
/// the device, then a "Light" block with the mockups without `--dark`
/// and a "Dark" block with the others, each with one row per screen in the
/// order the screens first appear, and the state name under every tile.
/// [css] is the token stylesheet and the font faces.
Page sheetPage(String folder, List<Tile> tiles, {required String css}) {
  final parts = <String>[];
  void text(String kind, int left, int top, String content, [int? width]) =>
      parts.add(
        '<div class="$kind" style="left:${left}px;top:${top}px'
        '${width == null ? '' : ';width:${width}px'}">'
        '${const HtmlEscape().convert(content)}</div>',
      );
  final light = tiles.where((tile) => !tile.name.endsWith(darkSuffix)).toList();
  text('title', _sheetMargin, _sheetMargin, folder.replaceAll('/', ' · '));
  text(
    'sub',
    _sheetMargin,
    _sheetMargin + 52,
    '${light.length} ${light.length == 1 ? 'state' : 'states'} · light, then '
        'dark · $screenDir/$folder/',
  );
  var top = _sheetMargin + _sheetHeader;
  var width = 0;
  for (final (theme, themeTiles) in [
    ('Light', light),
    ('Dark', _inLightOrder(tiles, light)),
  ]) {
    parts.add('<div class="rule" style="top:${top}px"></div>');
    text('theme', _sheetMargin, top + 22, theme);
    top += _sheetTheme;
    final screens = <String, List<Tile>>{};
    for (final tile in themeTiles) {
      screens.putIfAbsent(tile.name.split('--').first, () => []).add(tile);
    }
    for (final MapEntry(key: screen, value: row) in screens.entries) {
      text('screen', _sheetMargin, top, screen);
      top += _sheetScreen;
      var left = _sheetMargin;
      var rowHeight = 0;
      for (final tile in row) {
        parts.add(_image(tile, left, top, 'tile'));
        final state = tile.name.split('--')[1];
        text('caption', left, top + tile.height + 12, state, tile.width);
        left += tile.width + _sheetGap;
        if (tile.height > rowHeight) rowHeight = tile.height;
      }
      if (left - _sheetGap > width) width = left - _sheetGap;
      top += rowHeight + _sheetCaption + _sheetRowGap;
    }
  }
  final size = (
    width: max(width, _sheetMinWidth) + _sheetMargin,
    height: top - _sheetRowGap + _sheetMargin,
  );
  return (
    html: _page(
      css:
          '$css\n$_sheetCss\n.rule { width: ${size.width - 2 * _sheetMargin}px; }',
      body: parts.join('\n'),
      size: size,
    ),
    width: size.width,
    height: size.height,
  );
}

/// The README showcase of [showcase] at 1x, in the dark theme: the title,
/// the subtitle and the tags, then one tile per entry of [tiles] (in the
/// order of `showcase.tiles`), each cut to the phone's height, with its
/// title and caption under it. [css] is the token stylesheet and the font
/// faces.
Page showcasePage(Showcase showcase, List<Tile> tiles, {required String css}) {
  final escape = const HtmlEscape().convert;
  final parts = [
    '<div class="show-title" style="left:${_showMargin}px;top:${_showMargin}px">'
        '${escape(showcase.title)}</div>',
    '<div class="show-sub" style="left:${_showMargin}px;'
        'top:${_showMargin + 84}px">${escape(showcase.subtitle)}</div>',
    '<div class="tags" style="right:${_showMargin}px;'
        'top:${_showMargin + 24}px">'
        '${[for (final tag in showcase.tags) '<span>${escape(tag)}</span>'].join()}'
        '</div>',
  ];
  final top = _showMargin + _showHeader;
  var left = _showMargin;
  for (final (index, tile) in tiles.indexed) {
    final entry = showcase.tiles[index];
    parts.add(
      '<div class="phone" style="left:${left}px;top:${top}px;'
      'width:${tile.width}px;height:${_showPhone}px">'
      '${_image(tile, 0, 0, 'shot')}</div>',
    );
    final labelsTop = top + _showPhone + 24;
    parts
      ..add(
        '<div class="show-tile" style="left:${left}px;top:${labelsTop}px;'
        'width:${tile.width}px">${escape(entry.title)}</div>',
      )
      ..add(
        '<div class="show-caption" style="left:${left}px;'
        'top:${labelsTop + 38}px;width:${tile.width}px">'
        '${escape(entry.caption)}</div>',
      );
    left += tile.width + _showGap;
  }
  final size = (
    width: left - _showGap + _showMargin,
    height: top + _showPhone + _showLabels + _showMargin,
  );
  return (
    html: _page(
      css: '$css\n$_showcaseCss',
      body: parts.join('\n'),
      size: size,
      theme: 'dark',
    ),
    width: size.width,
    height: size.height,
  );
}

/// The HTML pages of doc/image/ in [root] that render to a README image of
/// the same name with `.webp`, by path from the repository root, sorted.
List<String> imagePages(Directory root) {
  final dir = Directory('${root.path}/$imageDir');
  if (!dir.existsSync()) return const [];
  return [
    for (final file in dir.listSync().whereType<File>())
      if (file.path.endsWith('.html'))
        '$imageDir/${file.uri.pathSegments.last}',
  ]..sort();
}

/// The README page [source] (an HTML file of doc/image/) ready to render:
/// [css] (the token stylesheet and the font faces) and the Content Security
/// Policy go first into its head; its size comes from `data-width` and
/// `data-height` on its `<html>`. Throws a [RenderException] for a page
/// without them or without a `<head>`, and for one that is not static and
/// self-contained.
Page imagePage(String source, {required String css}) {
  final html = _htmlTag.firstMatch(source)?[0] ?? '';
  final width = _attributes(html)['data-width'];
  final height = _attributes(html)['data-height'];
  final head = source.indexOf('<head>');
  if (width == null || height == null || head == -1) {
    throw RenderException(
      'a README page needs <html data-width="…" data-height="…"> and a '
      '<head> ($_procedure)',
    );
  }
  if (_script.hasMatch(source) ||
      _externalSource.hasMatch(source) ||
      _headTag.hasMatch(source)) {
    throw RenderException(
      'a README page is static and self-contained: no <script>, <meta>, '
      '<base> or <link>, and no src or url() that is not data:',
    );
  }
  final at = head + '<head>'.length;
  return (
    html:
        '${source.substring(0, at)}<meta charset="utf-8">\n'
        '$_contentSecurityPolicy\n<style>\n$css\n</style>\n'
        '${source.substring(at)}',
    width: int.parse(width),
    height: int.parse(height),
  );
}

/// The width and height in the header of the PNG [bytes], or null when they
/// are not a PNG.
(int, int)? pngSize(List<int> bytes) {
  const signature = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];
  if (bytes.length < 24) return null;
  for (var i = 0; i < signature.length; i++) {
    if (bytes[i] != signature[i]) return null;
  }
  int read(int offset) =>
      bytes[offset] << 24 |
      bytes[offset + 1] << 16 |
      bytes[offset + 2] << 8 |
      bytes[offset + 3];
  return (read(16), read(20));
}

/// The font faces of the `fonts:` section of [pubspec] (the content of
/// pubspec.yaml); a face without `weight` has 400. Comment lines are skipped.
List<FontFace> readFontFaces(String pubspec) {
  final faces = <FontFace>[];
  String? family;
  int? sectionIndent;
  for (final line in const LineSplitter().convert(pubspec)) {
    if (sectionIndent == null) {
      sectionIndent = _fontsKey.firstMatch(line)?[1]!.length;
      continue;
    }
    final text = line.trimLeft();
    if (text.isEmpty || text.startsWith('#')) continue;
    if (line.length - text.length <= sectionIndent) break;
    if (_family.firstMatch(line) case final match?) {
      family = match[1]!.replaceAll(_quotes, '');
    } else if ((_asset.firstMatch(line), family) case (
      final match?,
      final family?,
    )) {
      faces.add((family: family, asset: match[1]!, weight: 400));
    } else if (_weight.firstMatch(line) case final match?
        when faces.isNotEmpty) {
      final face = faces.removeLast();
      faces.add((
        family: face.family,
        asset: face.asset,
        weight: int.parse(match[1]!),
      ));
    }
  }
  return faces;
}

/// The code points of `Icons`, by name, from [iconsDart] (the content of an
/// `icons.dart` that declares them).
Map<String, int> readIconCodepoints(String iconsDart) => {
  for (final match in _iconData.allMatches(iconsDart))
    match[1]!: int.parse(match[2]!.substring(2), radix: 16),
};

/// The file at [path] inside [package], whose root the
/// `.dart_tool/package_config.json` of [root] names. Throws a
/// [RenderException] when the package is not listed.
File packageFile(Directory root, String package, String path) {
  final config = File('${root.path}/.dart_tool/package_config.json');
  final Object? json = jsonDecode(config.readAsStringSync());
  if (json case {'packages': final List<Object?> packages}) {
    for (final entry in packages) {
      if (entry case {'name': final String name, 'rootUri': final String uri}
          when name == package) {
        final packageRoot = config.uri.resolve(
          uri.endsWith('/') ? uri : '$uri/',
        );
        return File.fromUri(packageRoot.resolve(path));
      }
    }
  }
  throw RenderException(
    '$package is not in .dart_tool/package_config.json; run '
    '`fvm flutter pub get`',
  );
}

/// The hrefs of the local stylesheets the head of [artboard] links, in
/// order; a link to `http:` or `https:` is left out.
List<String> linkedStylesheets(String artboard) {
  final headEnd = artboard.indexOf('</head>');
  final head = headEnd == -1 ? '' : artboard.substring(0, headEnd);
  return [
    for (final link in _link.allMatches(head))
      if (_attributes(link[0]!) case {'rel': 'stylesheet', 'href': final href}
          when !href.startsWith('http:') && !href.startsWith('https:'))
        href,
  ];
}

/// The plain page of [artboard]: [stylesheets] (the content of its linked
/// stylesheets, in order) without `@import` rules, then the `<style>`
/// elements of its `<helmet>`, then [fontCss], and the markup inside
/// `<x-dc>`, where the name in every `fs-icon` element becomes its code point
/// in [icons]. Throws a [RenderException] for what a static page cannot show
/// (see the comment at the top).
String buildPage(
  String artboard, {
  required List<String> stylesheets,
  required String fontCss,
  required Map<String, int> icons,
}) {
  final start = artboard.indexOf('<x-dc>');
  final end = artboard.indexOf('</x-dc>');
  if (start == -1 || end < start) {
    throw RenderException('the artboard has no <x-dc> element');
  }
  var markup = artboard.substring(start + '<x-dc>'.length, end);
  if (markup.contains('{{') || markup.contains('<sc-')) {
    throw RenderException(
      'the artboard uses template syntax ({{ or <sc-); only static artboards '
      'render',
    );
  }
  final helmetStyles = [
    for (final helmet in _helmet.allMatches(markup))
      for (final style in _style.allMatches(helmet[1]!)) style[0]!,
  ];
  markup = markup.replaceAll(_helmet, '').trim();
  final css = [for (final sheet in stylesheets) sheet.replaceAll(_import, '')]
      .join('\n');
  for (final text in [markup, css, ...helmetStyles]) {
    if (_script.hasMatch(text)) {
      throw RenderException(
        'the artboard has a <script>; only static '
        'artboards render',
      );
    }
    if (_externalSource.hasMatch(text)) {
      throw RenderException(
        'the artboard loads a file (src or url() that is not data:); only '
        'self-contained artboards render',
      );
    }
  }
  if (_headTag.hasMatch(markup)) {
    throw RenderException(
      'the artboard has a <meta>, <base> or <link> in its markup; only '
      'self-contained artboards render',
    );
  }
  final iconCount = _classAttribute
      .allMatches(markup)
      .where((match) => (match[1] ?? match[2]!).split(' ').contains('fs-icon'))
      .length;
  var replaced = 0;
  markup = markup.replaceAllMapped(_iconSpan, (span) {
    final classes = (_attributes(span[1]!)['class'] ?? '').split(' ');
    if (!classes.contains('fs-icon')) return span[0]!;
    final name = span[2]!;
    final codepoint = classes.contains('fill')
        ? icons[name]
        : icons['${name}_outlined'] ?? icons[name];
    if (codepoint == null) {
      throw RenderException('Flutter has no icon "$name"');
    }
    replaced++;
    return '<span${span[1]}>&#x${codepoint.toRadixString(16)};</span>';
  });
  if (replaced != iconCount) {
    throw RenderException(
      '${iconCount - replaced} fs-icon element(s) hold no single icon name '
      'in a <span>',
    );
  }
  return '<!doctype html>\n<html><head><meta charset="utf-8">\n'
      '$_contentSecurityPolicy\n'
      '<style>\n$css\n</style>\n${helmetStyles.join('\n')}\n'
      '<style>\n$fontCss\n</style>\n</head><body>\n$markup\n</body></html>\n';
}

/// The `@font-face` rules of [faces], read from [root], and of Flutter's
/// Material Icons at [materialIcons], which every `fs-icon` uses.
String fontFaceCss(Directory root, List<FontFace> faces, File materialIcons) {
  String face(String family, File file, int weight) {
    final format = file.path.endsWith('.otf') ? 'opentype' : 'truetype';
    final data = base64Encode(file.readAsBytesSync());
    return "@font-face { font-family: '$family'; font-weight: $weight; "
        "src: url(data:font/$format;base64,$data) format('$format'); }";
  }

  return [
    for (final font in faces)
      face(font.family, File('${root.path}/${font.asset}'), font.weight),
    face('Material Icons', materialIcons, 400),
    ".fs-icon { font-family: 'Material Icons'; font-weight: 400; "
        'font-variation-settings: normal; }',
  ].join('\n');
}

/// Starts a process, as [Process.start] does.
typedef StartProcess = Future<Process> Function(
  String executable,
  List<String> arguments,
);

/// Runs [executable] with [arguments] to its end, started by [start], and
/// returns its result; kills it and throws a [RenderException] when it runs
/// longer than [timeout].
Future<ProcessResult> startProcess(
  String executable,
  List<String> arguments, {
  Duration timeout = const Duration(minutes: 1),
  StartProcess start = Process.start,
}) async {
  final process = await start(executable, arguments);
  final stdoutText = process.stdout.transform(systemEncoding.decoder).join();
  final stderrText = process.stderr.transform(systemEncoding.decoder).join();
  final int code;
  try {
    code = await process.exitCode.timeout(timeout);
  } on TimeoutException {
    process.kill(ProcessSignal.sigkill);
    throw RenderException(
      '$executable did not finish in ${timeout.inSeconds} s',
    );
  }
  return ProcessResult(process.pid, code, await stdoutText, await stderrText);
}

/// The newest chrome-headless-shell that `npx @puppeteer/browsers install`
/// put under [cache], or null.
String? newestBrowser(Directory cache) {
  if (!cache.existsSync()) return null;
  final shells = [
    for (final entity in cache.listSync(recursive: true))
      if (entity is File && entity.path.endsWith('/chrome-headless-shell'))
        entity,
  ]..sort((a, b) => a.lastModifiedSync().compareTo(b.lastModifiedSync()));
  return shells.lastOrNull?.path;
}

/// Writes doc/design/system/tokens.css of [root] from its tokens.json
/// ([tokensCss]).
void writeTokensCss(Directory root) => File('${root.path}/$tokensCssPath')
    .writeAsStringSync(
      tokensCss(File('${root.path}/$designTokensPath').readAsStringSync()),
    );

/// Throws a [RenderException] when a copy of the design system in the
/// canvas folder [project] differs from doc/design/system/ of [root]:
/// `tokens.css` by its variables, `ds/*/tokens.json` as JSON and
/// `ds/*/components/bundle.css` byte for byte. A copy the canvas lacks is
/// not compared.
void checkDesignSystemCopies(Directory project, Directory root) {
  final tokensJson = File('${root.path}/$designTokensPath').readAsStringSync();
  void differs(String copy, String original) => throw RenderException(
    'the canvas\'s $copy differs from $original; install the current design '
    'system into the canvas, or change the design system first '
    '($_procedure)',
  );
  final css = File('${project.path}/tokens.css');
  if (css.existsSync() &&
      jsonEncode(cssVariables(css.readAsStringSync())) !=
          jsonEncode(cssVariables(tokensCss(tokensJson)))) {
    differs('tokens.css', designTokensPath);
  }
  final ds = Directory('${project.path}/ds');
  if (!ds.existsSync()) return;
  for (final folder in ds.listSync().whereType<Directory>()) {
    final name = folder.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
    final tokens = File('${folder.path}/tokens.json');
    if (tokens.existsSync() &&
        jsonEncode(jsonDecode(tokens.readAsStringSync())) !=
            jsonEncode(jsonDecode(tokensJson))) {
      differs('ds/$name/tokens.json', designTokensPath);
    }
    final bundle = File('${folder.path}/components/bundle.css');
    if (bundle.existsSync() &&
        bundle.readAsStringSync() !=
            File('${root.path}/$elementCssPath').readAsStringSync()) {
      differs('ds/$name/components/bundle.css', elementCssPath);
    }
  }
}

/// Copies the canvas saved in [canvas] (its `project/` folder) into the
/// `canvas/` folder of the device folder [deviceDir]: its `canvas.json`, laid out
/// by the template ([laidOutCanvas]), its cover and its artboards under their
/// names; removes the sources of mockups it no longer has.
/// Throws a [RenderException] for a canvas without its cover first, an
/// artboard that is not a mockup named after itself, and a copy of the
/// design system that differs from [root]'s.
void importCanvas(Directory canvas, Directory deviceDir, Directory root) {
  final target = Directory('${deviceDir.path}/$canvasDir');
  final project = Directory('${canvas.path}/project');
  final canvasJson = File('${project.path}/$canvasFile').readAsStringSync();
  final mockups = _mockups(
    canvasJson,
    'every artboard of a canvas but the '
    'cover is a mockup ($_procedure)',
  );
  final cover = File('${project.path}/$coverFile');
  if (!cover.existsSync()) {
    throw RenderException('the canvas has no cover $coverFile ($_procedure)');
  }
  checkDesignSystemCopies(project, root);
  target.createSync(recursive: true);
  for (final file in target.listSync().whereType<File>()) {
    final name = file.uri.pathSegments.last;
    if (name != coverFile &&
        name.endsWith(sourceSuffix) &&
        !mockups.any((board) => board.file == name)) {
      file.deleteSync();
    }
  }
  File('${target.path}/$canvasFile').writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(laidOutCanvas(jsonDecode(canvasJson) as Map<String, Object?>))}\n',
  );
  cover.copySync('${target.path}/$coverFile');
  for (final board in mockups) {
    File('${project.path}/${board.file}')
        .copySync('${target.path}/${board.file}');
  }
}

/// Runs the form of [args] on [root]: `--tokens`; `--all`; `--images`;
/// the sheet of a device folder (`--area` and `--device`), with `--canvas`
/// after its import; or one mockup of it with `--mockup`. Writes what it did
/// to [out] and returns the exit code. [flutterRoot] holds the Material Icons font; [browser] renders and
/// [runProcess] runs it and cwebp.
Future<int> run(
  List<String> args,
  Directory root,
  StringSink out, {
  required Directory flutterRoot,
  required String? browser,
  RunProcess runProcess = startProcess,
}) async {
  if (args case ['--tokens']) {
    try {
      writeTokensCss(root);
    } on FileSystemException catch (error) {
      out.writeln('error: ${error.message}: ${error.path}');
      return 1;
    } on FormatException catch (error) {
      out.writeln('error: ${error.message}');
      return 1;
    }
    out.writeln('$tokensCssPath: written');
    return 0;
  }
  final options = switch (args) {
    ['--all'] => const {'all': ''},
    ['--images'] => const {'images': ''},
    _ => _parseArgs(args),
  };
  final area = options?['area'];
  final device = options?['device'];
  if (options == null ||
      (area == null &&
          !options.containsKey('all') &&
          !options.containsKey('images')) ||
      (area != null && !_areaName.hasMatch(area)) ||
      (area == null) != (device == null) ||
      (device != null && !deviceClasses.contains(device)) ||
      (options.containsKey('canvas') && options.containsKey('mockup'))) {
    out.writeln(
      'usage: dart run tool/render_design.dart [--canvas <dir>] --area <area> '
      '--device <device>\n'
      '       dart run tool/render_design.dart --area <area> --device <device> '
      '--mockup <name>\n'
      '       dart run tool/render_design.dart --images | --all | --tokens\n'
      '<device> is ${deviceClasses.join(' or ')}',
    );
    return 2;
  }
  if (browser == null) {
    out.writeln(
      'error: no chrome-headless-shell under ~/$_browserCache; install it '
      '($_procedure)',
    );
    return 1;
  }
  final temp = Directory.systemTemp.createTempSync('render_design');
  try {
    if (options['canvas'] case final canvas?) {
      importCanvas(
        Directory(canvas),
        Directory('${root.path}/$screenDir/$area/$device'),
        root,
      );
    }
    final renderer = _Renderer.start(
      root,
      out,
      temp,
      flutterRoot: flutterRoot,
      browser: browser,
      runProcess: runProcess,
    );
    if (options['mockup'] case final mockup?) {
      await renderer.mockup('$area/$device', mockup);
    } else if (area != null) {
      await renderer.sheet('$area/$device');
    } else {
      if (options.containsKey('all')) {
        final screens = Directory('${root.path}/$screenDir');
        String name(Directory dir) =>
            dir.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
        final folders = [
          if (screens.existsSync())
            for (final areaDir in screens.listSync().whereType<Directory>())
              for (final deviceDir in areaDir.listSync().whereType<Directory>())
                if (File('${deviceDir.path}/$canvasDir/$canvasFile')
                    .existsSync())
                  '${name(areaDir)}/${name(deviceDir)}',
        ]..sort();
        for (final folder in folders) {
          await renderer.sheet(folder);
        }
      }
      if (options.containsKey('images') ||
          File('${root.path}/$showcasePath').existsSync() ||
          imagePages(root).isNotEmpty) {
        await renderer.images();
      }
    }
  } on RenderException catch (error) {
    out.writeln('error: $error');
    return 1;
  } on FileSystemException catch (error) {
    out.writeln('error: ${error.message}: ${error.path}');
    return 1;
  } on FormatException catch (error) {
    out.writeln('error: ${error.message}');
    return 1;
  } finally {
    temp.deleteSync(recursive: true);
  }
  return 0;
}

Future<void> main(List<String> args) async {
  // <flutter>/bin/cache/dart-sdk/bin/dart runs this tool.
  final flutterRoot = File(Platform.resolvedExecutable)
      .parent
      .parent
      .parent
      .parent
      .parent;
  final home = Platform.environment['HOME'];
  exitCode = await run(
    args,
    Directory.current,
    stdout,
    flutterRoot: flutterRoot,
    browser: home == null
        ? null
        : newestBrowser(Directory('$home/$_browserCache')),
  );
}

/// What every render of one run shares: the fonts, the icons, the
/// stylesheets and the processes.
class _Renderer {
  _Renderer._(
    this._root,
    this._out,
    this._temp, {
    required this._browser,
    required this._runProcess,
    required this._fontCss,
    required this._icons,
    required this._faces,
  });

  /// Checks tokens.css and reads the fonts and icons; throws a
  /// [RenderException] when one of them cannot be used.
  factory _Renderer.start(
    Directory root,
    StringSink out,
    Directory temp, {
    required Directory flutterRoot,
    required String browser,
    required RunProcess runProcess,
  }) {
    if (File('${root.path}/$tokensCssPath').readAsStringSync() !=
        tokensCss(File('${root.path}/$designTokensPath').readAsStringSync())) {
      throw RenderException(
        '$tokensCssPath differs from $designTokensPath; run '
        '`fvm dart run tool/render_design.dart --tokens`',
      );
    }
    final faces = readFontFaces(
      File('${root.path}/pubspec.yaml').readAsStringSync(),
    );
    if (faces.isEmpty) throw RenderException('pubspec.yaml declares no fonts');
    return _Renderer._(
      root,
      out,
      temp,
      browser: browser,
      runProcess: runProcess,
      faces: faces,
      fontCss: fontFaceCss(
        root,
        faces,
        File(
          '${flutterRoot.path}/bin/cache/artifacts/material_fonts/'
          'MaterialIcons-Regular.otf',
        ),
      ),
      icons: readIconCodepoints(
        packageFile(
          root,
          'material_ui',
          'lib/src/icons.dart',
        ).readAsStringSync(),
      ),
    );
  }

  final Directory _root;
  final StringSink _out;
  final Directory _temp;
  final String _browser;
  final RunProcess _runProcess;
  final String _fontCss;
  final Map<String, int> _icons;
  final List<FontFace> _faces;

  /// Renders the sheet of the device folder [folder] (`<area>/<device>`) and
  /// writes its record.
  Future<void> sheet(String folder) async {
    final dir = '$screenDir/$folder';
    final canvas = '$dir/$canvasDir';
    final mockups = _mockups(_read('$canvas/$canvasFile'), '');
    final tiles = [for (final board in mockups) await _tile(folder, board)];
    final sheetPath = '$dir/$sheetFile';
    await _writeImage(sheetPage(folder, tiles, css: _pageCss()), sheetPath);
    _writeRecord('$dir/$recordFile', (
      inputs: _inputs([
        '$canvas/$canvasFile',
        for (final board in mockups) '$canvas/${board.file}',
      ]),
      outputs: {sheetPath: _fingerprint(sheetPath)},
    ));
  }

  /// Renders the README images of doc/image/ (the showcase, when
  /// showcase.json exists, and each HTML page) and writes their record.
  /// Throws a [RenderException] when the folder has none.
  Future<void> images() async {
    final inputs = <String>[];
    final outputs = <String>[];
    if (File('${_root.path}/$showcasePath').existsSync()) {
      final showcase = readShowcase(_read(showcasePath));
      final tiles = <Tile>[];
      inputs.add(showcasePath);
      for (final entry in showcase.tiles) {
        // readShowcase accepts only `<area>/<name>`, a mockup of the
        // showcase's device.
        final [area, name] = entry.mockup.split('/');
        final folder = '$area/$showcaseDevice';
        final board = _board(folder, name);
        tiles.add(await _tile(folder, board));
        inputs.add('$screenDir/$folder/$canvasDir/${board.file}');
      }
      await _writeImage(
        showcasePage(showcase, tiles, css: _pageCss()),
        showcaseImagePath,
      );
      outputs.add(showcaseImagePath);
    }
    for (final page in imagePages(_root)) {
      final image = '${page.substring(0, page.length - '.html'.length)}.webp';
      await _writeImage(imagePage(_read(page), css: _pageCss()), image);
      inputs.add(page);
      outputs.add(image);
    }
    if (outputs.isEmpty) {
      throw RenderException(
        '$imageDir has no showcase.json and no HTML page to render',
      );
    }
    _writeRecord(imageRecordPath, (
      inputs: _inputs(inputs),
      outputs: {for (final path in outputs) path: _fingerprint(path)},
    ));
  }

  /// Renders the mockup [name] of the device folder [folder]
  /// (`<area>/<device>`) at 2x to build/design/, outside what git tracks.
  Future<void> mockup(String folder, String name) async {
    final tile = await _tile(folder, _board(folder, name));
    final path = '$_singleDir/$folder/$name.png';
    File('${_root.path}/$path')
      ..createSync(recursive: true)
      ..writeAsBytesSync(tile.png);
    _out.writeln('$path: ${tile.width * _scale}x${tile.height * _scale}');
  }

  /// The board of the mockup [name] in the canvas of the device folder
  /// [folder] (`<area>/<device>`).
  Board _board(String folder, String name) {
    final mockups = _mockups(
      _read('$screenDir/$folder/$canvasDir/$canvasFile'),
      '',
    );
    for (final board in mockups) {
      if (board.name == name) return board;
    }
    throw RenderException('$folder has no mockup $name');
  }

  /// The mockup [board] of the device folder [folder] rendered at 2x.
  Future<Tile> _tile(String folder, Board board) async {
    final source = _read('$screenDir/$folder/$canvasDir/${board.file}');
    final page = File('${_temp.path}/${board.name}.html')
      ..writeAsStringSync(
        buildPage(
          source,
          stylesheets: [
            for (final href in linkedStylesheets(source))
              _stylesheet(href, board.file),
          ],
          fontCss: _fontCss,
          icons: _icons,
        ),
      );
    final png = await _screenshot(
      page,
      board.name,
      width: board.width,
      height: board.height,
      scale: _scale,
    );
    return (
      name: board.name,
      width: board.width,
      height: board.height,
      png: png,
    );
  }

  /// Screenshots [page] at 1x and writes it as lossless WebP to [path].
  Future<void> _writeImage(Page page, String path) async {
    final name = path.split('/').last;
    final html = File('${_temp.path}/$name.html')..writeAsStringSync(page.html);
    final png = File('${_temp.path}/$name.png')
      ..writeAsBytesSync(
        await _screenshot(
          html,
          name,
          width: page.width,
          height: page.height,
          scale: 1,
        ),
      );
    await _step('cwebp', [
      '-lossless',
      '-quiet',
      png.path,
      '-o',
      '${_root.path}/$path',
    ]);
    _out.writeln('$path: ${page.width}x${page.height}');
  }

  /// The PNG the browser writes of [page] at [scale]; throws a
  /// [RenderException] when it writes none or one of another size.
  Future<List<int>> _screenshot(
    File page,
    String name, {
    required int width,
    required int height,
    required int scale,
  }) async {
    final png = '${_temp.path}/$name.shot.png';
    await _step(_browser, [
      '--single-process',
      '--disable-gpu',
      '--no-first-run',
      '--disable-crash-reporter',
      '--hide-scrollbars',
      '--user-data-dir=${_temp.path}/profile',
      '--window-size=$width,$height',
      '--force-device-scale-factor=$scale',
      '--screenshot=$png',
      page.uri.toString(),
    ]);
    final file = File(png);
    if (!file.existsSync()) {
      throw RenderException('the browser wrote no PNG for $name');
    }
    final bytes = file.readAsBytesSync();
    final size = (width * scale, height * scale);
    final written = pngSize(bytes);
    if (written != size) {
      throw RenderException(
        'the PNG of $name is ${written ?? 'not a PNG'}, not $size',
      );
    }
    file.deleteSync();
    return bytes;
  }

  /// The fingerprints of [paths] and of what every render reads: both
  /// stylesheets and the font files.
  Map<String, String> _inputs(List<String> paths) => {
    for (final path in [
      ...paths,
      tokensCssPath,
      elementCssPath,
      for (final face in _faces) face.asset,
    ])
      path: _fingerprint(path),
  };

  void _writeRecord(String path, RenderRecord record) {
    File('${_root.path}/$path').writeAsStringSync(encodeRecord(record));
    _out.writeln('$path: written');
  }

  /// The token stylesheet and the font faces, for a sheet or the showcase.
  String _pageCss() => '${_read(tokensCssPath)}\n$_fontCss';

  String _stylesheet(String href, String board) => _read(switch (href) {
    'tokens.css' => tokensCssPath,
    _ when _elementSheet.hasMatch(href) => elementCssPath,
    _ => throw RenderException(
      '$board links $href; an artboard links only tokens.css and '
      'ds/<folder>/components/bundle.css',
    ),
  });

  String _read(String path) => File('${_root.path}/$path').readAsStringSync();

  String _fingerprint(String path) =>
      fingerprint(File('${_root.path}/$path').readAsBytesSync());

  Future<void> _step(String executable, List<String> args) async {
    final ProcessResult result;
    try {
      result = await _runProcess(executable, args);
    } on ProcessException catch (error) {
      throw RenderException(
        'cannot run $executable, install it ($_procedure): ${error.message}',
      );
    }
    if (result.exitCode != 0) {
      throw RenderException(
        '$executable exited with ${result.exitCode}: ${result.stderr}',
      );
    }
  }
}

const _sheetCss = '''
body { margin: 0; position: relative; background: var(--surface-container-high);
  color: var(--on-surface); font-family: var(--font-sans); }
body > * { position: absolute; white-space: nowrap; }
.title { font-size: 40px; line-height: 48px; font-weight: 600; }
.sub { font-family: var(--font-mono); font-size: 20px; line-height: 28px;
  color: var(--on-surface-variant); }
.rule { left: 64px; height: 2px; background: var(--outline); }
.theme { font-size: 34px; line-height: 56px; font-weight: 600; }
.screen { font-family: var(--font-mono); font-size: 28px; line-height: 60px;
  font-weight: 500; }
.tile { display: block; outline: 1px solid var(--outline-variant); }
.caption { font-family: var(--font-mono); font-size: 22px; line-height: 30px;
  font-weight: 500; text-align: center; }''';

const _showcaseCss = '''
body { margin: 0; position: relative; background: var(--surface);
  color: var(--on-surface); font-family: var(--font-sans); }
body > * { position: absolute; }
.show-title { font-size: 64px; line-height: 76px; font-weight: 600; }
.show-sub { font-size: 28px; line-height: 36px; color: var(--on-surface-variant); }
.tags { display: flex; gap: 12px; }
.tags span { font-size: 22px; line-height: 30px; font-weight: 500;
  padding: 8px 18px; border: 1px solid var(--outline-variant);
  border-radius: 999px; color: var(--primary); }
.phone { overflow: hidden; border-radius: 24px;
  outline: 1px solid var(--outline-variant); }
.shot { display: block; }
.show-tile { font-size: 26px; line-height: 34px; font-weight: 600;
  text-align: center; }
.show-caption { font-size: 20px; line-height: 28px; text-align: center;
  color: var(--on-surface-variant); }''';

/// A page of [body] (absolutely placed elements) at [size], with [css] and
/// the Content Security Policy; [theme] sets `data-theme` on its root.
String _page({
  required String css,
  required String body,
  required ({int width, int height}) size,
  String? theme,
}) =>
    '<!doctype html>\n<html${theme == null ? '' : ' data-theme="$theme"'}>'
    '<head><meta charset="utf-8">\n$_contentSecurityPolicy\n'
    '<style>\n$css\n</style>\n</head>'
    '<body style="width:${size.width}px;height:${size.height}px">\n'
    '$body\n</body></html>\n';

/// An `<img>` of [tile]'s PNG at its CSS size, placed at [left] and [top].
String _image(Tile tile, int left, int top, String kind) =>
    '<img class="$kind" style="left:${left}px;top:${top}px;'
    'width:${tile.width}px;height:${tile.height}px" '
    'src="data:image/png;base64,${base64Encode(tile.png)}">';

/// The mockups of [canvasJson] after the checks every render makes: no
/// artboard but the cover that is not a mockup ([hint] follows that error),
/// at least one mockup, the cover first in the order and each artboard named
/// after its mockup.
List<Board> _mockups(String canvasJson, String hint) {
  final (:mockups, :skipped) = readBoards(canvasJson);
  if (skipped.isNotEmpty) {
    throw RenderException(
      'not mockup names: ${skipped.join(', ')}${hint.isEmpty ? '' : '; $hint'}',
    );
  }
  if (mockups.isEmpty) throw RenderException('the canvas has no mockup');
  final opensOnCover = switch (jsonDecode(canvasJson)) {
    {'order': [final first, ...]} => first == coverFile,
    _ => false,
  };
  if (!opensOnCover) {
    throw RenderException(
      'the canvas does not open on its cover: $coverFile is not first in '
      'the order of $canvasFile ($_procedure)',
    );
  }
  for (final board in mockups) {
    if (board.file != '${board.name}$sourceSuffix') {
      throw RenderException(
        'the artboard ${board.file} is not named ${board.name}$sourceSuffix',
      );
    }
  }
  return mockups;
}

/// The dark tiles of [tiles], each in the place of its pair in [light], so a
/// dark tile lies under its light one; a dark tile without a pair comes
/// last.
List<Tile> _inLightOrder(List<Tile> tiles, List<Tile> light) {
  final dark = {
    for (final tile in tiles)
      if (tile.name.endsWith(darkSuffix)) tile.name: tile,
  };
  return [
    for (final tile in light) ?dark.remove('${tile.name}$darkSuffix'),
    ...dark.values,
  ];
}

/// Whether [mockup] is `<area>/<mockup name>`.
bool _isShowcaseMockup(String mockup) => switch (mockup.split('/')) {
  [final area, final name] =>
    _areaName.hasMatch(area) && mockupName.hasMatch(name),
  _ => false,
};

/// The name of a canvas.json board entry: its title, else its file name
/// without `.dc.html`.
String _boardName(String file, Map<String, Object?> entry) =>
    switch (entry['title']) {
      final String title => title,
      _ => file.split('/').last.replaceFirst(RegExp(r'\.dc\.html$'), ''),
    };

Map<String, String> _attributes(String tag) => {
  for (final match in _attribute.allMatches(tag))
    match[1]!: match[2] ?? match[3]!,
};

/// The value of each `--name value` pair of [args]; null for anything else.
Map<String, String>? _parseArgs(List<String> args) {
  if (args.length.isOdd) return null;
  final options = <String, String>{};
  for (var i = 0; i < args.length; i += 2) {
    final name = args[i];
    if (!const ['--canvas', '--area', '--device', '--mockup'].contains(name)) {
      return null;
    }
    options[name.substring(2)] = args[i + 1];
  }
  return options;
}
