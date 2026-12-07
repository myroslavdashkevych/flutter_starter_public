// Checks that the design files and the code are in step
// (doc/spec/design.md, Design and code in step):
// - tokens: every token of doc/design/system/tokens.json has a Dart constant
//   with the same value in its token class, and every constant of a token
//   class has a token. A name is the token name in lowerCamelCase; a field of
//   a record is the token `<constant>-<field>`. The colors of each theme are
//   the record named after the theme id in `AppColor`; `type.families` are the
//   `AppFont` strings (the first family of each stack); `type.groups` styles
//   are the `AppTypeScale` text styles, with `height` written as lineHeight /
//   fontSize; `spacing`, `radius` and `size` are numbers in px;
// - elements: every row of doc/design/element.md names a file that exists
//   and a class, function, extension member or `ThemeData` component theme
//   that it declares or sets;
// - widgets: every public widget class under lib/presentation/_shared/ and
//   every component theme that `AppTheme` sets has a row;
// - used by: the "Used by" cell of every row but a `ThemeData` one lists
//   the consumers whose files import the row's file: a feature by its
//   folder, `app`, and `_shared` with the element of the importing file
//   (`_shared` (`CharacterTile`)); the features after "for" are not checked;
// - design lines: every item on a `Design:` line of doc/spec/behavior/ is
//   the source of a mockup, lies in doc/design/screen/<area>/<device>/canvas/
//   and exists, and its pair of the other theme is on the same line
//   (`x.dc.html` and `x--dark.dc.html`); the line may follow other text, as
//   in a dialog item. With the Devices table of doc/spec/product.md
//   (tool/src/devices.dart): every device of a line is declared, the devices
//   come in the order phone, tablet, and every declared device has a light
//   mockup of every `<screen>--<state>` of the line in each orientation it
//   has mockups for (a phone: portrait; a tablet: each declared one);
// - design order: the light mockups of a line, and its dark ones, come in
//   the order of their device folder's canvas.json;
// - literals: no widget file under lib/presentation/ outside _shared/theme/
//   holds a literal design value (doc/spec/code-style.md, Widgets): a
//   `Color` built from a literal, `Colors.<name>` other than
//   `Colors.transparent`, a number other than 0 in `EdgeInsets…`,
//   `SizedBox…`, `BorderRadius(Directional).circular` or `Radius.circular`,
//   or a literal `fontSize:` or `fontFamily:`. Strings and comments are not
//   code (tool/dart_source.dart);
// - renders: doc/design/system/tokens.css is what
//   `tool/render_design.dart --tokens` writes from tokens.json;
//   doc/design/screen/ holds only area folders (hidden files such as .gitkeep
//   are skipped), an area folder only device folders (`phone`, `tablet`) of
//   devices that product.md declares, and every device folder only its
//   sheet.webp, its render.json and canvas/ with its canvas.json, its cover
//   and its mockup sources, each drawn in an orientation the device has
//   mockups for; the fingerprints of its
//   render.json match its inputs (canvas.json, every mockup source,
//   tokens.css, element.css and the fonts) and its sheet; its canvas.json is laid out by
//   the template (doc/spec/design.md, Screens); its cover (`Main.dc.html`,
//   never rendered) links every mockup of the folder (`href="<name>.dc.html"`)
//   and no other artboard; when doc/image/ holds showcase.json or an HTML
//   page, doc/image/render.json matches them, the phone sources the showcase
//   names, the stylesheets, the fonts, screen.webp and the `<page>.webp` of
//   each page.
// Add new rules here with a unit test.
//
// Usage: fvm dart run tool/check_design.dart
// Exit codes: 0 when clean, 1 with violations.
import 'dart:convert';
import 'dart:io';

import 'dart_source.dart';
import 'src/design_files.dart';
import 'src/devices.dart';
import 'src/project.dart';

const tokensPath = 'doc/design/system/tokens.json';
const elementPath = 'doc/design/element.md';
const behaviorDir = 'doc/spec/behavior';
const tokenDir = 'lib/presentation/_shared/theme/const';

const _sharedDir = 'lib/presentation/_shared/';
const _presentationDir = 'lib/presentation/';
const _screenDir = 'doc/design/screen/';
const _themePath = 'lib/presentation/_shared/theme/app_theme.dart';
const _themeDir = 'lib/presentation/_shared/theme/';
const _widgetsDocs = 'doc/spec/code-style.md, Widgets';

/// Arguments of a length call that hold no length.
const _notLengthArguments = {'child', 'key'};

/// Arguments of `ThemeData` that end in `Theme` but set no component.
const _notComponentThemes = {'textTheme', 'primaryTextTheme'};

/// The token families other than `color` and `type`, each with the file and
/// class that mirror it. A new family is added here and in a class of its own.
const _lengthFamilies = {
  'spacing': ('app_spacing.dart', 'AppSpacing'),
  'radius': ('app_radius.dart', 'AppRadius'),
  'size': ('app_size.dart', 'AppSize'),
};
const _colorFile = ('app_color.dart', 'AppColor');
const _fontFile = ('app_font.dart', 'AppFont');
const _typeScaleFile = ('app_type_scale.dart', 'AppTypeScale');

/// Top-level keys of tokens.json that are not token families.
const _metaKeys = {'name', 'version', 'meta'};

final _declaration = RegExp(
  r'static\s+const\s+(?:[A-Za-z_][\w<>?]*\s+)?([A-Za-z_]\w*)\s*=',
);
final _call = RegExp(r'^([A-Za-z_][\w.]*)\s*\(');
final _namedArgument = RegExp(r'^([A-Za-z_]\w*)\s*:\s*([\s\S]*)$');
final _number = RegExp(r'^-?\d+(?:\.\d+)?$');
final _length = RegExp(r'^(-?\d+(?:\.\d+)?)(px)?$');
final _hexColor = RegExp(
  r'^#([0-9a-fA-F]{3,4}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$',
);
final _alias = RegExp(r'^\{([^{}]+)\}$');
final _dartColor = RegExp(r'^Color\(\s*0x([0-9a-fA-F]{8})\s*\)$');
final _dartString = RegExp(r'''^(?:'([^'\\]*)'|"([^"\\]*)")$''');
final _fontWeight = RegExp(r'^FontWeight\.w(\d{3})$');
final _fontFamily = RegExp(r'^AppFont\.([A-Za-z_]\w*)$');
final _height = RegExp(r'^(\d+(?:\.\d+)?)\s*/\s*(\d+(?:\.\d+)?)$');
final _tableRow = RegExp(r'^\|(.*)\|\s*$');
final _code = RegExp('`([^`]+)`');
final _widgetClass = RegExp(
  r'class\s+([A-Z]\w*)(?:<[^>{]*>)?\s+extends\s+(?:StatelessWidget|StatefulWidget)\b',
);
final _componentTheme = RegExp(r'\b([a-z]\w*Theme)\s*:');
final _importDirective = RegExp(
  '^[ \\t]*import\\s+[\'"]([^\'"]+)[\'"]',
  multiLine: true,
);
final _sharedConsumer = RegExp(r'`_shared`\s*\(`([^`]+)`\)');
final _artboardLink = RegExp(r'''href=["']([^"'/]+)\.dc\.html["']''');
final _designLine = RegExp(r'(?:^|\s)Design:\s*(.*)$');
final _newline = RegExp(r'\r?\n');
final _colorCall = RegExp(
  r'\bColor\s*(?:\.\s*(?:fromARGB|fromRGBO|from)\s*)?\(',
);

/// `Colors.transparent` is allowed: it draws nothing, so it has no role in the
/// design.
final _colorsMember = RegExp(r'\bColors\s*\.\s*(?!transparent\b)[a-z]\w*');
final _lengthCall = RegExp(
  r'\b(?:(?:EdgeInsets(?:Directional)?|SizedBox)(?:\s*\.\s*\w+)?|'
  r'(?:BorderRadius(?:Directional)?|Radius)\s*\.\s*circular)\s*\(',
);
final _numberLiteral = RegExp(
  r'(?<![\w$.])(?:0[xX][0-9a-fA-F]+|\d+(?:\.\d+)?(?:[eE][+-]?\d+)?|\.\d+)'
  r'(?![\w$])',
);
final _literalFontSize = RegExp(r'\bfontSize\s*:\s*-?\.?\d');
final _fontFamilyArgument = RegExp(r'\bfontFamily\s*:');
final _whitespace = RegExp(r'\s');

/// A constant of a token class: its value expression and its line.
typedef _Constant = ({String value, int line});

/// The token rule: compares [tokensJson] (the content of tokens.json) with
/// [tokenFiles], the files of the token classes by file name.
List<Violation> checkTokens(String tokensJson, Map<String, String> tokenFiles) {
  final Object? json;
  try {
    json = jsonDecode(tokensJson);
  } on FormatException catch (error) {
    return [
      Violation(tokensPath, 1, 'tokens: not valid JSON: ${error.message}'),
    ];
  }
  if (json is! Map<String, Object?>) {
    return const [Violation(tokensPath, 1, 'tokens: not a JSON object')];
  }
  final violations = <Violation>[];
  for (final MapEntry(key: family, value: content) in json.entries) {
    if (_metaKeys.contains(family)) continue;
    if (family == 'color') {
      violations.addAll(_checkColors(tokensJson, content, tokenFiles));
    } else if (family == 'type') {
      violations.addAll(_checkType(tokensJson, content, tokenFiles));
    } else if (_lengthFamilies[family] case final file?) {
      violations.addAll(
        _checkLengths(tokensJson, family, content, file, tokenFiles),
      );
    } else {
      violations.add(
        Violation(
          tokensPath,
          _jsonKeyLine(tokensJson, family),
          'tokens: the family "$family" has no Dart class '
          '(_lengthFamilies in tool/check_design.dart)',
        ),
      );
    }
  }
  return violations;
}

/// The element rule and the widget rule: checks the rows of [elementMd] (the
/// content of doc/design/element.md) against [libFiles] (path under `lib/` to
/// content).
List<Violation> checkElements(String elementMd, Map<String, String> libFiles) {
  final violations = <Violation>[];
  final rowsByFile = <String, Set<String>>{};
  final themeRows = <String>{};
  for (final (:line, :builder, :path, usedBy: _) in _elementRows(elementMd)) {
    if (builder == null || path == null) {
      violations.add(
        Violation(
          elementPath,
          line,
          'elements: a row names what builds it and its file in backticks',
        ),
      );
      continue;
    }
    final content = libFiles[path];
    if (content == null) {
      violations.add(
        Violation(elementPath, line, 'elements: $path does not exist'),
      );
      continue;
    }
    rowsByFile.putIfAbsent(path, () => {}).add(builder.split('.').first);
    if (builder.startsWith('ThemeData.')) {
      themeRows.add(builder.substring('ThemeData.'.length));
    }
    if (!_builds(builder, _withoutComments(content))) {
      violations.add(
        Violation(
          elementPath,
          line,
          'elements: $path does not ${builder.startsWith('ThemeData.') ? 'set' : 'declare'} '
          '`$builder`',
        ),
      );
    }
  }
  for (final MapEntry(key: path, value: content) in libFiles.entries) {
    if (!path.startsWith(_sharedDir) || isGenerated(path)) continue;
    final source = DartSource(content);
    for (final match in _widgetClass.allMatches(source.masked)) {
      if (rowsByFile[path]?.contains(match[1]) ?? false) continue;
      violations.add(
        Violation(
          path,
          lineOf(content, match.start),
          'widgets: the public widget ${match[1]} has no row in $elementPath',
        ),
      );
    }
  }
  if (libFiles[_themePath] case final theme?) {
    for (final match in _componentTheme.allMatches(DartSource(theme).masked)) {
      final name = match[1]!;
      if (_notComponentThemes.contains(name) || themeRows.contains(name)) {
        continue;
      }
      violations.add(
        Violation(
          _themePath,
          lineOf(theme, match.start),
          'widgets: the component theme $name has no row '
          '`ThemeData.$name` in $elementPath',
        ),
      );
    }
  }
  return violations;
}

/// The used-by rule: the "Used by" cell of every row of [elementMd] (the
/// content of doc/design/element.md) but a `ThemeData` one lists the
/// consumers whose files in [libFiles] (path under `lib/` to content) import
/// the row's file. Only `package:flutter_starter/` imports count: the lints
/// require them (`always_use_package_imports`).
List<Violation> checkUsedBy(String elementMd, Map<String, String> libFiles) {
  final rows = [
    for (final row in _elementRows(elementMd))
      if ((row.builder, row.path) case (final builder?, final path?))
        (line: row.line, builder: builder, path: path, usedBy: row.usedBy),
  ];
  final elementByPath = {
    for (final row in rows) row.path: row.builder.split('.').first,
  };
  final importers = <String, Set<String>>{};
  for (final MapEntry(key: path, value: content) in libFiles.entries) {
    if (isGenerated(path)) continue;
    for (final match in codeMatches(DartSource(content), _importDirective)) {
      final uri = match[1]!;
      if (!uri.startsWith(ownPackage)) continue;
      importers
          .putIfAbsent('lib/${uri.substring(ownPackage.length)}', () => {})
          .add(path);
    }
  }
  final violations = <Violation>[];
  for (final row in rows) {
    if (row.builder.startsWith('ThemeData.')) continue;
    final imported = {
      for (final importer in importers[row.path] ?? const <String>{})
        if (importer != row.path) _consumer(importer, elementByPath),
    };
    final listed = _listedConsumers(row.usedBy);
    if (imported.length == listed.length && imported.containsAll(listed)) {
      continue;
    }
    String names(Set<String> consumers) =>
        consumers.isEmpty ? 'none' : (consumers.toList()..sort()).join(', ');
    violations.add(
      Violation(
        elementPath,
        row.line,
        'used by: the row of `${row.builder}` lists ${names(listed)}; its '
        'file is imported by ${names(imported)}',
      ),
    );
  }
  return violations;
}

/// The design-line rule: every item on a `Design:` line of [behaviorFiles]
/// (path to content) is the source of a mockup (`<name>.dc.html` with a
/// mockup name), lies in the canvas of a device folder
/// (`doc/design/screen/<area>/<device>/canvas/`), [exists] and has its pair
/// of the other theme on the same line. With [devices] (the Devices table of
/// product.md), every device of a line is declared and every declared device
/// has the line's states ([_checkLineDevices]). A line that starts with
/// `pending` or `package (` names no files (doc/workflow.md, Screens).
List<Violation> checkDesignLines(
  Map<String, String> behaviorFiles,
  bool Function(String path) exists, {
  Map<String, List<String>>? devices,
}) {
  final violations = <Violation>[];
  for (final MapEntry(key: path, value: content) in behaviorFiles.entries) {
    final lines = content.split(_newline);
    for (var i = 0; i < lines.length; i++) {
      final items = _designItems(lines[i]);
      for (final item in items ?? const <String>[]) {
        if (item.isEmpty) continue;
        if (!mockupName.hasMatch(_mockupOf(item) ?? '')) {
          violations.add(
            Violation(
              path,
              i + 1,
              'design lines: $item is not the source of a mockup '
              '(<screen>--<state>$sourceSuffix; doc/spec/design.md, Screens)',
            ),
          );
          continue;
        }
        if (_themePair(item) case (final pair, final theme)
            when !items!.contains(pair)) {
          violations.add(
            Violation(
              path,
              i + 1,
              'design lines: $item has no $theme file $pair on the line '
              '(doc/spec/design.md, Screens)',
            ),
          );
        }
        final folder = _deviceFolderOf(item);
        if (folder == null) {
          violations.add(
            Violation(
              path,
              i + 1,
              'design lines: $item does not lie under '
              '$_screenDir<area>/<device>/$canvasDir/',
            ),
          );
        } else if (!exists(item)) {
          violations.add(
            Violation(path, i + 1, 'design lines: $item does not exist'),
          );
        }
      }
      if (devices != null && items != null) {
        violations.addAll(_checkLineDevices(path, i + 1, items, devices));
      }
    }
  }
  return violations;
}

/// The device part of the design-line rule for the [items] of one line:
/// every device of the line is declared in [devices], the devices come in
/// the order of [deviceClasses], and every declared device has a light
/// mockup of every state the line names, in each orientation it has mockups
/// for ([_mockupOrientations]).
List<Violation> _checkLineDevices(
  String path,
  int line,
  List<String> items,
  Map<String, List<String>> devices,
) {
  final violations = <Violation>[];
  final namesByDevice = <String, Set<String>>{};
  var order = 0;
  var ordered = true;
  for (final item in items) {
    final folder = _deviceFolderOf(item);
    final name = _mockupOf(item);
    if (folder == null || name == null || !mockupName.hasMatch(name)) continue;
    final index = deviceClasses.indexOf(folder.device);
    if (index < order) ordered = false;
    if (index > order) order = index;
    namesByDevice.putIfAbsent(folder.device, () => {}).add(name);
  }
  if (namesByDevice.isEmpty) return violations;
  for (final device in namesByDevice.keys) {
    if (!devices.containsKey(device)) {
      violations.add(
        Violation(
          path,
          line,
          'design lines: names mockups of $device, which $productPath, '
          'Devices does not declare',
        ),
      );
    }
  }
  if (!ordered) {
    violations.add(
      Violation(
        path,
        line,
        'design lines: the mockups of each device come together, in the '
        'order ${deviceClasses.join(', ')} (doc/spec/design.md, Screens)',
      ),
    );
  }
  final states = {
    for (final names in namesByDevice.values)
      for (final name in names) stateOf(name),
  };
  for (final MapEntry(key: device, value: orientations) in devices.entries) {
    final names = namesByDevice[device] ?? const <String>{};
    final missing = [
      for (final state in states)
        for (final orientation in _mockupOrientations(device, orientations))
          if (!names.contains(
            orientation == 'landscape' ? '$state$landscapeSuffix' : state,
          ))
            orientation == 'landscape' ? '$state$landscapeSuffix' : state,
    ];
    if (missing.isNotEmpty) {
      violations.add(
        Violation(
          path,
          line,
          'design lines: the line has no $device mockup ${missing.join(', ')} '
          '(every declared device has each state; doc/spec/design.md, '
          'Screens)',
        ),
      );
    }
  }
  return violations;
}

/// The orientations [device] has mockups for when it declares
/// [orientations]: a phone only portrait, whose design a phone in landscape
/// shows; a tablet each declared one (doc/spec/design.md, Screens).
List<String> _mockupOrientations(String device, List<String> orientations) =>
    device == 'phone' ? const ['portrait'] : orientations;

/// The area and device of a mockup source [path] that lies in
/// `doc/design/screen/<area>/<device>/canvas/` with a device of
/// [deviceClasses], or null.
({String area, String device})? _deviceFolderOf(String path) {
  if (!path.startsWith(_screenDir)) return null;
  final segments = path.substring(_screenDir.length).split('/');
  return switch (segments) {
    [final area, final device, canvasDir, _]
        when deviceClasses.contains(device) =>
      (area: area, device: device),
    _ => null,
  };
}

/// The render rule: tokens.css matches tokens.json; every file of
/// [screenPaths] (every file under doc/design/screen/, by its path from the
/// repository root) lies in a device folder `<area>/<device>/` of a device
/// that [devices] (the Devices table of product.md; null: any) declares;
/// every device folder holds only its design files, each mockup in an
/// orientation the device has mockups for, its render.json matches its
/// inputs and its sheet, its canvas.json is laid out by the template
/// ([laidOutCanvas]) and its cover links each of its mockups and no other;
/// when doc/image/ holds showcase.json or HTML pages ([imagePages], by path
/// from the repository root), its render.json matches them, the sources the
/// showcase shows and their images. [read] gives the bytes of a file of the
/// repository, or null when it does not exist.
List<Violation> checkRenders(
  Iterable<String> screenPaths,
  List<int>? Function(String path) read, {
  List<String> imagePages = const [],
  Map<String, List<String>>? devices,
}) {
  final violations = <Violation>[];
  const rerender = 'run `fvm dart run tool/render_design.dart --area';
  final expectedCss = _expectedTokensCss(read(tokensPath));
  final css = read(tokensCssPath);
  if (expectedCss != null && (css == null || utf8.decode(css) != expectedCss)) {
    violations.add(
      const Violation(
        tokensCssPath,
        1,
        'renders: tokens.css differs from tokens.json; run '
        '`fvm dart run tool/render_design.dart --tokens`',
      ),
    );
  }
  final folders = <String, Set<String>>{};
  final undeclared = <String>{};
  for (final path in screenPaths) {
    final segments = path.substring(screenDir.length + 1).split('/');
    // Hidden files (.gitkeep, the .DS_Store of macOS) are no design files.
    if (segments.last.startsWith('.')) continue;
    if (segments.length < 3 || !deviceClasses.contains(segments[1])) {
      violations.add(
        Violation(
          path,
          1,
          'renders: not in a device folder: $screenDir/ holds area folders, '
          'an area folder one folder per device (${deviceClasses.join(', ')}); '
          'a single mockup renders to build/design/ (doc/spec/design.md, '
          'Layout)',
        ),
      );
      continue;
    }
    final [area, device, ...rest] = segments;
    if (devices != null && !devices.containsKey(device)) {
      if (undeclared.add('$area/$device')) {
        violations.add(
          Violation(
            '$screenDir/$area/$device',
            1,
            'renders: $device is not declared in $productPath, Devices',
          ),
        );
      }
      continue;
    }
    folders.putIfAbsent('$area/$device', () => {}).add(rest.join('/'));
  }
  for (final MapEntry(key: folder, value: files) in folders.entries) {
    final [area, device] = folder.split('/');
    final dir = '$screenDir/$folder';
    final canvasPath = '$dir/$canvasDir';
    void report(String path, String rule) =>
        violations.add(Violation(path, 1, 'renders: $rule'));
    final orientations = _mockupOrientations(
      device,
      devices?[device] ?? deviceOrientations,
    );
    final names = <String>{};
    for (final file in files) {
      final inCanvas = file.startsWith('$canvasDir/')
          ? file.substring(canvasDir.length + 1)
          : null;
      if (_mockupOf(inCanvas ?? '') case final name?
          when mockupName.hasMatch(name)) {
        names.add(name);
        if (!orientations.contains(orientationOf(name))) {
          report(
            '$canvasPath/$name$sourceSuffix',
            'a $device has no mockups in ${orientationOf(name)} '
                '(doc/spec/design.md, Screens)',
          );
        }
      } else if (!const {sheetFile, recordFile}.contains(file) &&
          !const {canvasFile, coverFile}.contains(inCanvas)) {
        report(
          '$dir/$file',
          'not a file of a device folder: it holds $sheetFile, '
              '$recordFile and $canvasDir/ with its $canvasFile, cover and '
              'mockup sources; a single mockup renders to build/design/ '
              '(doc/spec/design.md, Layout)',
        );
      }
    }
    _checkRecord(
      '$dir/$recordFile',
      inputs: [
        '$canvasPath/$canvasFile',
        for (final name in names) '$canvasPath/$name$sourceSuffix',
      ],
      outputs: ['$dir/$sheetFile'],
      rerender: '$rerender $area --device $device`',
      read: read,
      report: report,
    );
    if (read('$canvasPath/$canvasFile') case final bytes?) {
      final Object? canvas;
      try {
        canvas = jsonDecode(utf8.decode(bytes));
      } on FormatException {
        report('$canvasPath/$canvasFile', 'not JSON');
        continue;
      }
      if (canvas is! Map<String, Object?> ||
          !_sameJson(laidOutCanvas(canvas), canvas)) {
        report(
          '$canvasPath/$canvasFile',
          'not laid out by the template (doc/spec/design.md, Screens); import '
              'the canvas again with `--canvas`',
        );
      }
    }
    final cover = read('$canvasPath/$coverFile');
    if (cover == null) {
      report('$canvasPath/$coverFile', 'the area has no cover');
      continue;
    }
    final linked = {
      for (final link in _artboardLink.allMatches(utf8.decode(cover))) link[1]!,
    };
    for (final name in names.difference(linked)) {
      report(
        '$canvasPath/$coverFile',
        'the cover does not link $name$sourceSuffix',
      );
    }
    for (final name in linked.difference(names)) {
      report(
        '$canvasPath/$coverFile',
        'the cover links $name$sourceSuffix, which '
            'is no mockup of the area',
      );
    }
  }
  final showcase = read(showcasePath);
  if (showcase != null || imagePages.isNotEmpty) {
    Object? json;
    try {
      json = showcase == null ? null : jsonDecode(utf8.decode(showcase));
    } on FormatException {
      // The record then lacks no tile; the render reports the file.
    }
    String imageOf(String page) =>
        '${page.substring(0, page.length - '.html'.length)}.webp';
    _checkRecord(
      imageRecordPath,
      inputs: [
        if (showcase != null) showcasePath,
        if (json case {'tiles': final List<Object?> tiles})
          for (final tile in tiles)
            if (tile case {'mockup': final String mockup}
                when mockup.contains('/'))
              '$screenDir/'
                  '${mockup.replaceFirst('/', '/$showcaseDevice/$canvasDir/')}'
                  '$sourceSuffix',
        ...imagePages,
      ],
      outputs: [
        if (showcase != null) showcaseImagePath,
        for (final page in imagePages) imageOf(page),
      ],
      rerender: 'run `fvm dart run tool/render_design.dart --images`',
      read: read,
      report: (path, rule) =>
          violations.add(Violation(path, 1, 'renders: $rule')),
    );
  }
  return violations;
}

/// The design-order rule: the light mockups of every `Design:` line of
/// [behaviorFiles] (path to content), and the dark ones, come in the order of
/// their device folder's canvas.json, which [read] gives (null when it does
/// not exist), so a sheet shows the states in the order of the spec.
List<Violation> checkDesignOrder(
  Map<String, String> behaviorFiles,
  List<int>? Function(String path) read,
) {
  final violations = <Violation>[];
  for (final MapEntry(key: path, value: content) in behaviorFiles.entries) {
    final lines = content.split(_newline);
    for (var i = 0; i < lines.length; i++) {
      final items = [
        for (final item in _designItems(lines[i]) ?? const <String>[])
          if (_deviceFolderOf(item) != null && _mockupOf(item) != null) item,
      ];
      String folderOf(String item) => switch (_deviceFolderOf(item)!) {
        (:final area, :final device) => '$area/$device',
      };
      final folders = {for (final item in items) folderOf(item)};
      for (final folder in folders) {
        final canvasJson = '$screenDir/$folder/$canvasDir/$canvasFile';
        final bytes = read(canvasJson);
        if (bytes == null) continue;
        final Object? canvas;
        try {
          canvas = jsonDecode(utf8.decode(bytes));
        } on FormatException {
          continue; // The render rule reports a canvas.json that is not JSON.
        }
        final order = switch (canvas) {
          {'order': final List<Object?> order} => [
            for (final file in order.whereType<String>()) _mockupOf(file),
          ],
          _ => const <String?>[],
        };
        final listed = [
          for (final item in items)
            if (folderOf(item) == folder) _mockupOf(item)!,
        ];
        for (final dark in [false, true]) {
          final line = [
            for (final name in listed)
              if (name.endsWith(darkSuffix) == dark) name,
          ];
          final canvas = [
            for (final name in order)
              if (line.contains(name)) name!,
          ];
          if (canvas.join(',') != line.join(',')) {
            violations.add(
              Violation(
                path,
                i + 1,
                'design lines: the ${dark ? 'dark' : 'light'} mockups are not '
                'in the order of $canvasJson: '
                '${canvas.join(', ')} (doc/spec/design.md, Screens)',
              ),
            );
          }
        }
      }
    }
  }
  return violations;
}

/// Reports through [report] when the render record at [recordPath] is
/// missing, lacks one of [inputs] (and the stylesheets every render reads),
/// or holds a fingerprint of an input or of one of [outputs] that differs
/// from the file; [rerender] says how to render again.
void _checkRecord(
  String recordPath, {
  required List<String> inputs,
  required List<String> outputs,
  required String rerender,
  required List<int>? Function(String path) read,
  required void Function(String path, String rule) report,
}) {
  final bytes = read(recordPath);
  final record = bytes == null ? null : decodeRecord(utf8.decode(bytes));
  if (record == null) {
    report(recordPath, 'no render record; $rerender');
    return;
  }
  for (final input in [...inputs, tokensCssPath, elementCssPath]) {
    if (!record.inputs.containsKey(input)) {
      report(recordPath, 'the record lacks $input; $rerender');
    }
  }
  for (final MapEntry(key: path, value: hash) in {
    ...record.inputs,
    for (final output in outputs) output: record.outputs[output],
  }.entries) {
    final file = read(path);
    if (file == null || hash == null || fingerprint(file) != hash) {
      report(path, 'missing or changed since the last render; $rerender');
    }
  }
}

/// Whether [a] and [b], decoded JSON, hold the same values, whatever the
/// order of their keys.
bool _sameJson(Object? a, Object? b) => switch ((a, b)) {
  (final Map<String, Object?> x, final Map<String, Object?> y) =>
    x.length == y.length &&
        x.keys.every((key) => y.containsKey(key) && _sameJson(x[key], y[key])),
  (final List<Object?> x, final List<Object?> y) =>
    x.length == y.length &&
        [for (var i = 0; i < x.length; i++) i]
            .every((i) => _sameJson(x[i], y[i])),
  _ => a == b,
};

/// The literal rule: no file of [libFiles] (path under `lib/` to content) in
/// lib/presentation/ outside its theme folder holds a literal design value
/// (doc/spec/code-style.md, Widgets).
List<Violation> checkLiterals(Map<String, String> libFiles) {
  final violations = <Violation>[];
  for (final MapEntry(key: path, value: content) in libFiles.entries) {
    if (!path.startsWith(_presentationDir) ||
        path.startsWith(_themeDir) ||
        isGenerated(path)) {
      continue;
    }
    final source = DartSource(content);
    final code = source.masked;
    void add(int offset, String message) => violations.add(
      Violation(
        path,
        lineOf(content, offset),
        'literals: $message ($_widgetsDocs)',
      ),
    );

    for (final match in _colorCall.allMatches(code)) {
      final arguments = _topLevelArguments(code, match.end - 1);
      if (arguments.any((argument) => _numberLiteral.hasMatch(argument.text))) {
        add(
          match.start,
          '${_callName(match[0]!)}(...) is a literal color; take colors from '
          'the theme',
        );
      }
    }
    for (final match in _colorsMember.allMatches(code)) {
      add(
        match.start,
        '${match[0]!.replaceAll(_whitespace, '')} is a literal color; take '
        'colors from the theme',
      );
    }
    for (final match in _lengthCall.allMatches(code)) {
      for (final argument in _topLevelArguments(code, match.end - 1)) {
        final name = _namedArgument.firstMatch(argument.text.trim())?[1];
        if (_notLengthArguments.contains(name)) continue;
        for (final literal in _numberLiteral.allMatches(argument.text)) {
          if (num.tryParse(literal[0]!) == 0) continue;
          add(
            argument.start + literal.start,
            '${_callName(match[0]!)}(...) holds the literal ${literal[0]}; '
            'take lengths from AppSpacing, AppSize or AppRadius',
          );
        }
      }
    }
    for (final match in _literalFontSize.allMatches(code)) {
      add(match.start, 'a literal fontSize; take text styles from textTheme');
    }
    final stringStarts = {for (final string in source.strings) string.start};
    for (final match in _fontFamilyArgument.allMatches(code)) {
      // The masked code shows a string as spaces, so the value starts at the
      // first character of the source after the colon that is no space.
      var value = match.end;
      while (value < content.length && content[value].trim().isEmpty) {
        value++;
      }
      if (!stringStarts.contains(value)) continue;
      add(match.start, 'a literal fontFamily; take text styles from textTheme');
    }
  }
  return violations;
}

/// The top-level arguments of the call whose `(` is at [open] in the masked
/// [code], each with its offset.
List<({int start, String text})> _topLevelArguments(String code, int open) {
  final arguments = <({int start, String text})>[];
  var depth = 0;
  var start = open + 1;
  for (var i = open; i < code.length; i++) {
    final char = code[i];
    if (char == '(' || char == '[' || char == '{') depth++;
    if (char == ')' || char == ']' || char == '}') depth--;
    if ((char == ',' && depth == 1) || depth == 0) {
      arguments.add((start: start, text: code.substring(start, i)));
      start = i + 1;
      if (depth == 0) break;
    }
  }
  return arguments;
}

/// The name of a call as matched (`EdgeInsets . all (`), without spaces and
/// its `(`.
String _callName(String match) =>
    match.substring(0, match.length - 1).replaceAll(_whitespace, '');

/// The data rows of the tables of [elementMd]: the line, what builds the
/// element and its path under `lib/` (null when not in backticks), and the
/// "Used by" cell (empty when the row has none).
List<({int line, String? builder, String? path, String usedBy})> _elementRows(
  String elementMd,
) {
  final rows = <({int line, String? builder, String? path, String usedBy})>[];
  final lines = elementMd.split(_newline);
  for (var i = 0; i < lines.length; i++) {
    final row = _tableRow.firstMatch(lines[i]);
    if (row == null) continue;
    final cells = row[1]!.split('|').map((cell) => cell.trim()).toList();
    if (cells.length < 3 || cells[0] == 'Element' || cells[0].startsWith('-')) {
      continue;
    }
    final file = _code.firstMatch(cells[2])?[1];
    rows.add((
      line: i + 1,
      builder: _code.firstMatch(cells[1])?[1],
      path: file == null ? null : '$_presentationDir$file',
      usedBy: cells.length > 3 ? cells[3] : '',
    ));
  }
  return rows;
}

/// The tokens.css that [tokensJson] (the bytes of tokens.json) gives, or null
/// without the file or for one tokensCss cannot read, which the token rule
/// reports.
String? _expectedTokensCss(List<int>? tokensJson) {
  if (tokensJson == null) return null;
  try {
    return tokensCss(utf8.decode(tokensJson));
  } on FormatException {
    return null;
  }
}

/// The name element.md gives the consumer file at [path] (under `lib/`):
/// `app`, a feature folder, or `_shared (<element>)` with the element whose
/// row names that file in [elementByPath] (else the path).
String _consumer(String path, Map<String, String> elementByPath) {
  if (path.startsWith(_sharedDir)) {
    return '_shared (${elementByPath[path] ?? path})';
  }
  final segments = libSegments(path)!;
  return switch (segments) {
    ['presentation', final feature, _, ...] => feature,
    ['main.dart'] || ['app', ...] => 'app',
    _ => path,
  };
}

/// The consumers a "Used by" [cell] lists, in the form of [_consumer]; the
/// features after "for" are left out.
Set<String> _listedConsumers(String cell) {
  final forIndex = cell.indexOf(' for ');
  final consumers = forIndex == -1 ? cell : cell.substring(0, forIndex);
  return {
    for (final match in _sharedConsumer.allMatches(consumers))
      '_shared (${match[1]})',
    for (final match in _code.allMatches(
      consumers.replaceAll(_sharedConsumer, ''),
    ))
      match[1]!,
  };
}

/// The other theme's source of a mockup source [file] and that theme's name:
/// `x.dc.html` pairs with `x--dark.dc.html`, and the other way round; null
/// for a file that is not a source.
(String, String)? _themePair(String file) {
  if (!file.endsWith(sourceSuffix)) return null;
  final name = file.substring(0, file.length - sourceSuffix.length);
  return name.endsWith(darkSuffix)
      ? (
          '${name.substring(0, name.length - darkSuffix.length)}$sourceSuffix',
          'light',
        )
      : ('$name$darkSuffix$sourceSuffix', 'dark');
}

/// The items of the `Design:` line [line] names, or null for another line
/// and for a `pending` or `package (…)` line.
List<String>? _designItems(String line) {
  final match = _designLine.firstMatch(line);
  if (match == null ||
      match[1]!.startsWith('pending') ||
      match[1]!.startsWith('package (')) {
    return null;
  }
  return [for (final item in match[1]!.split(',')) item.trim()];
}

/// The mockup name of a source [path] (its file name without `.dc.html`), or
/// null for a path that is not a source.
String? _mockupOf(String path) {
  final file = path.split('/').last;
  return file.endsWith(sourceSuffix)
      ? file.substring(0, file.length - sourceSuffix.length)
      : null;
}

/// Every rule on the project at [root].
List<Violation> checkProject(Directory root) {
  final libFiles = readLibFiles(root);
  final tokens = File('${root.path}/$tokensPath');
  final element = File('${root.path}/$elementPath');
  final elementMd = element.existsSync() ? element.readAsStringSync() : null;
  final behavior = Directory('${root.path}/$behaviorDir');
  final behaviorFiles = {
    if (behavior.existsSync())
      for (final file in behavior.listSync())
        if (file is File && file.path.endsWith('.md'))
          '$behaviorDir/${file.uri.pathSegments.last}': file.readAsStringSync(),
  };
  List<int>? read(String path) => switch (File('${root.path}/$path')) {
    final file when file.existsSync() => file.readAsBytesSync(),
    _ => null,
  };
  // tool/check_spec.dart reports a table it cannot read; without one, the
  // rules that need the declared devices are skipped.
  final devices = switch (read(productPath)) {
    final bytes? => switch (readDevices(utf8.decode(bytes))) {
      (:final devices, errors: []) => devices,
      _ => null,
    },
    null => null,
  };
  return [
    if (tokens.existsSync())
      ...checkTokens(tokens.readAsStringSync(), {
        for (final MapEntry(key: path, value: content) in libFiles.entries)
          if (path.startsWith('$tokenDir/'))
            path.substring(tokenDir.length + 1): content,
      })
    else
      const Violation(tokensPath, 1, 'tokens: the file does not exist'),
    if (elementMd != null) ...[
      ...checkElements(elementMd, libFiles),
      ...checkUsedBy(elementMd, libFiles),
    ] else
      const Violation(elementPath, 1, 'elements: the file does not exist'),
    ...checkLiterals(libFiles),
    ...checkDesignLines(
      behaviorFiles,
      (path) => File('${root.path}/$path').existsSync(),
      devices: devices,
    ),
    ...checkDesignOrder(behaviorFiles, read),
    ...checkRenders(
      [
        if (Directory('${root.path}/$screenDir') case final screen
            when screen.existsSync())
          for (final file in screen.listSync(recursive: true))
            if (file is File) file.path.substring(root.path.length + 1),
      ],
      read,
      imagePages: [
        if (Directory('${root.path}/$imageDir') case final images
            when images.existsSync())
          for (final file in images.listSync().whereType<File>())
            if (file.path.endsWith('.html'))
              '$imageDir/${file.uri.pathSegments.last}',
      ]..sort(),
      devices: devices,
    ),
  ];
}

/// Writes the report for [root] to [out] and returns the exit code.
int run(Directory root, StringSink out) =>
    report(checkProject(root), 'design', out);

void main() {
  exitCode = run(Directory.current, stdout);
}

List<Violation> _checkColors(
  String tokensJson,
  Object? content,
  Map<String, String> tokenFiles,
) {
  final (fileName, className) = _colorFile;
  final themes = switch (content) {
    {'themes': final List<Object?> list} => [
      for (final theme in list)
        if (theme case {'id': final String id}) id,
    ],
    _ => const <String>[],
  };
  final tokens = _tokenList(content);
  if (themes.isEmpty || tokens == null) {
    return [
      Violation(
        tokensPath,
        _jsonKeyLine(tokensJson, 'color'),
        'tokens: color needs a list of themes with ids and a list of tokens',
      ),
    ];
  }
  final file = tokenFiles[fileName];
  if (file == null) return [_missingFile(fileName)];
  final constants = _constants(file);
  final values = {for (final token in tokens) token.name: token.value};
  final violations = <Violation>[];
  for (final theme in themes) {
    final record = constants[theme];
    if (record == null) {
      violations.add(
        Violation(
          '$tokenDir/$fileName',
          1,
          'tokens: $className has no record `$theme` for the theme "$theme"',
        ),
      );
      continue;
    }
    final fields = _arguments(record.value) ?? const {};
    for (final token in tokens) {
      final name = _camelCase(token.name);
      final expected = _resolveColor(values, token.name, theme, themes.first);
      final actual = fields[name];
      if (actual == null) {
        violations.add(
          _missingConstant(tokensJson, token.name, '$className.$theme.$name'),
        );
      } else if (expected == null) {
        violations.add(
          Violation(
            tokensPath,
            _tokenLine(tokensJson, token.name),
            'tokens: the color "${token.name}" in the theme "$theme" is not a '
            'hex color or an alias of one',
          ),
        );
      } else if (_dartColor.firstMatch(actual)?[1]?.toUpperCase() != expected) {
        violations.add(
          Violation(
            '$tokenDir/$fileName',
            record.line,
            'tokens: $className.$theme.$name is $actual, the token '
                '"${token.name}" is 0x$expected',
          ),
        );
      }
    }
    final names = {for (final token in tokens) _camelCase(token.name)};
    for (final field in fields.keys) {
      if (!names.contains(field)) {
        violations.add(
          _extraConstant(fileName, record.line, '$className.$theme.$field'),
        );
      }
    }
  }
  for (final MapEntry(key: name, value: constant) in constants.entries) {
    if (!themes.contains(name)) {
      violations.add(
        Violation(
          '$tokenDir/$fileName',
          constant.line,
          'tokens: $className.$name is not a theme id of $tokensPath',
        ),
      );
    }
  }
  return violations;
}

List<Violation> _checkType(
  String tokensJson,
  Object? content,
  Map<String, String> tokenFiles,
) {
  final violations = <Violation>[];
  final families = switch (content) {
    {'families': final Map<String, Object?> map} => map,
    _ => const <String, Object?>{},
  };
  final (fontFileName, fontClass) = _fontFile;
  final fontFile = tokenFiles[fontFileName];
  if (fontFile == null) {
    violations.add(_missingFile(fontFileName));
  } else {
    final constants = _constants(fontFile);
    for (final MapEntry(key: key, value: stack) in families.entries) {
      final name = _camelCase(key);
      final expected = stack is String ? _firstFamily(stack) : null;
      final constant = constants[name];
      final actual = constant == null
          ? null
          : _dartString.firstMatch(constant.value.trim());
      if (constant == null) {
        violations.add(_missingConstant(tokensJson, key, '$fontClass.$name'));
      } else if (actual == null || (actual[1] ?? actual[2]) != expected) {
        violations.add(
          Violation(
            '$tokenDir/$fontFileName',
            constant.line,
            'tokens: $fontClass.$name is ${constant.value.trim()}, the family '
                '"$key" starts with "$expected"',
          ),
        );
      }
    }
    final keys = {for (final key in families.keys) _camelCase(key)};
    for (final MapEntry(key: name, value: constant) in constants.entries) {
      if (!keys.contains(name)) {
        violations.add(
          _extraConstant(fontFileName, constant.line, '$fontClass.$name'),
        );
      }
    }
  }

  final (scaleFileName, scaleClass) = _typeScaleFile;
  final scaleFile = tokenFiles[scaleFileName];
  if (scaleFile == null) return [...violations, _missingFile(scaleFileName)];
  final constants = _constants(scaleFile);
  final styleNames = <String>{};
  final groups = switch (content) {
    {'groups': final List<Object?> list} => list,
    _ => const <Object?>[],
  };
  for (final group in groups) {
    if (group is! Map<String, Object?>) continue;
    final styles = group['styles'];
    if (styles is! List<Object?>) continue;
    for (final style in styles) {
      if (style is! Map<String, Object?>) continue;
      final styleName = style['name'];
      if (styleName is! String) continue;
      final name = _camelCase(styleName);
      styleNames.add(name);
      final constant = constants[name];
      if (constant == null) {
        violations.add(
          _missingConstant(tokensJson, styleName, '$scaleClass.$name'),
        );
        continue;
      }
      final expected = {
        'family': switch (style['family'] ?? group['family']) {
          final String family => _camelCase(family),
          _ => null,
        },
        'fontSize': _lengthOf(style['fontSize']),
        'lineHeight': _lengthOf(style['lineHeight']),
        'fontWeight': switch (style['fontWeight']) {
          final int weight
              when weight % 100 == 0 && weight >= 100 && weight <= 900 =>
            '$weight',
          _ => null,
        },
        'letterSpacing': _lengthOf(style['letterSpacing'] ?? 0),
      };
      final actual = _textStyle(constant.value);
      for (final MapEntry(key: property, value: value) in expected.entries) {
        if (value == null) {
          violations.add(
            Violation(
              tokensPath,
              _tokenLine(tokensJson, styleName),
              'tokens: the style "$styleName" has no $property that '
              'AppTypeScale can mirror (a family key, a number of px, or a '
              'weight from 100 to 900)',
            ),
          );
        } else if (actual[property] != value) {
          violations.add(
            Violation(
              '$tokenDir/$scaleFileName',
              constant.line,
              'tokens: $scaleClass.$name has $property ${actual[property]}, '
                  'the style "$styleName" has $value',
            ),
          );
        }
      }
    }
  }
  for (final MapEntry(key: name, value: constant) in constants.entries) {
    if (!styleNames.contains(name)) {
      violations.add(
        _extraConstant(scaleFileName, constant.line, '$scaleClass.$name'),
      );
    }
  }
  return violations;
}

List<Violation> _checkLengths(
  String tokensJson,
  String family,
  Object? content,
  (String, String) file,
  Map<String, String> tokenFiles,
) {
  final (fileName, className) = file;
  final tokens = _tokenList(content);
  if (tokens == null) {
    return [
      Violation(
        tokensPath,
        _jsonKeyLine(tokensJson, family),
        'tokens: $family needs a list of tokens',
      ),
    ];
  }
  final source = tokenFiles[fileName];
  if (source == null) return [_missingFile(fileName)];
  // A record constant becomes one entry per field, `<constant>-<field>`.
  final constants = <String, _Constant>{};
  for (final MapEntry(key: name, value: constant) in _constants(
    source,
  ).entries) {
    final fields = constant.value.trim().startsWith('(')
        ? _arguments(constant.value)
        : null;
    if (fields == null) {
      constants[name] = constant;
    } else {
      for (final MapEntry(key: field, value: value) in fields.entries) {
        constants['$name${field[0].toUpperCase()}${field.substring(1)}'] = (
          value: value,
          line: constant.line,
        );
      }
    }
  }
  final violations = <Violation>[];
  final names = <String>{};
  for (final token in tokens) {
    final name = _camelCase(token.name);
    names.add(name);
    final constant = constants[name];
    final expected = _lengthOf(token.value);
    if (constant == null) {
      violations.add(
        _missingConstant(tokensJson, token.name, '$className.$name'),
      );
    } else if (expected == null) {
      violations.add(
        Violation(
          tokensPath,
          _tokenLine(tokensJson, token.name),
          'tokens: the $family token "${token.name}" is not a number of px',
        ),
      );
    } else if (_numberOf(constant.value) != expected) {
      violations.add(
        Violation(
          '$tokenDir/$fileName',
          constant.line,
          'tokens: $className.$name is ${constant.value.trim()}, the token '
              '"${token.name}" is $expected',
        ),
      );
    }
  }
  for (final MapEntry(key: name, value: constant) in constants.entries) {
    if (!names.contains(name)) {
      violations.add(
        _extraConstant(fileName, constant.line, '$className.$name'),
      );
    }
  }
  return violations;
}

/// The tokens of a family `{"tokens": [{"name", "value"}]}`, or null.
List<({String name, Object? value})>? _tokenList(Object? family) {
  if (family case {'tokens': final List<Object?> list}) {
    return [
      for (final token in list)
        if (token case {'name': final String name})
          (name: name, value: (token as Map<String, Object?>)['value']),
    ];
  }
  return null;
}

/// The value of the color [name] in [theme] as `AARRGGBB`, following
/// aliases; a theme without a value takes the [firstTheme]'s.
String? _resolveColor(
  Map<String, Object?> values,
  String name,
  String theme,
  String firstTheme, [
  int depth = 0,
]) {
  if (depth > 16) return null;
  final value = switch (values[name]) {
    final String plain => plain,
    final Map<String, Object?> themed => themed[theme] ?? themed[firstTheme],
    _ => null,
  };
  if (value is! String) return null;
  if (_alias.firstMatch(value) case final alias?) {
    return _resolveColor(values, alias[1]!, theme, firstTheme, depth + 1);
  }
  final hex = _hexColor.firstMatch(value)?[1];
  if (hex == null) return null;
  final digits = hex.length <= 4
      ? hex.split('').map((digit) => '$digit$digit').join()
      : hex;
  final rgb = digits.substring(0, 6);
  final alpha = digits.length == 8 ? digits.substring(6) : 'ff';
  return '$alpha$rgb'.toUpperCase();
}

/// The `static const` declarations of a Dart [content], by name.
Map<String, _Constant> _constants(String content) {
  final code = _withoutComments(content);
  final masked = DartSource(content).masked;
  final constants = <String, _Constant>{};
  for (final match in _declaration.allMatches(masked)) {
    final end = _expressionEnd(masked, match.end);
    constants[match[1]!] = (
      value: code.substring(match.end, end),
      line: lineOf(content, match.start),
    );
  }
  return constants;
}

/// The offset of the `;` that ends the expression starting at [start].
int _expressionEnd(String masked, int start) {
  var depth = 0;
  for (var i = start; i < masked.length; i++) {
    final char = masked[i];
    if (char == '(' || char == '[' || char == '{') depth++;
    if (char == ')' || char == ']' || char == '}') depth--;
    if (char == ';' && depth == 0) return i;
  }
  return masked.length;
}

/// The named fields of a record `(a: 1, b: 2)` or the named arguments of a
/// call `Name(a: 1)`, or null for another expression.
Map<String, String>? _arguments(String expression) {
  var text = expression.trim();
  if (_call.firstMatch(text) case final call?) {
    text = text.substring(call.end - 1);
  }
  if (!text.startsWith('(') || !text.endsWith(')')) return null;
  final inner = text.substring(1, text.length - 1);
  final arguments = <String, String>{};
  var depth = 0;
  var start = 0;
  void add(int end) {
    final part = inner.substring(start, end).trim();
    if (_namedArgument.firstMatch(part) case final named?) {
      arguments[named[1]!] = named[2]!.trim();
    }
  }

  for (var i = 0; i < inner.length; i++) {
    final char = inner[i];
    if (char == '(' || char == '[' || char == '{') depth++;
    if (char == ')' || char == ']' || char == '}') depth--;
    if (char == ',' && depth == 0) {
      add(i);
      start = i + 1;
    }
  }
  add(inner.length);
  return arguments;
}

/// The properties of a `TextStyle(...)` constant in the units of tokens.json.
Map<String, String?> _textStyle(String expression) {
  final arguments = _arguments(expression) ?? const {};
  final fontSize = _numberOf(arguments['fontSize'] ?? '');
  final height = _height.firstMatch(arguments['height'] ?? '');
  return {
    'family': _fontFamily.firstMatch(arguments['fontFamily'] ?? '')?[1],
    'fontSize': fontSize,
    'lineHeight': height != null && _numberOf(height[2]!) == fontSize
        ? _numberOf(height[1]!)
        : null,
    'fontWeight': _fontWeight.firstMatch(arguments['fontWeight'] ?? '')?[1],
    'letterSpacing': _numberOf(arguments['letterSpacing'] ?? '0'),
  };
}

/// A length of tokens.json (`16px`, `16`, `0`) as a normalized number.
String? _lengthOf(Object? value) {
  if (value is num) return _normalize(value);
  if (value is! String) return null;
  final match = _length.firstMatch(value.trim());
  return match == null ? null : _normalize(num.parse(match[1]!));
}

/// A Dart number literal as a normalized number.
String? _numberOf(String literal) {
  final text = literal.trim();
  return _number.hasMatch(text) ? _normalize(num.parse(text)) : null;
}

String _normalize(num value) {
  final number = value.toDouble();
  return number == number.roundToDouble()
      ? number.toInt().toString()
      : number.toString();
}

/// The first family of a CSS font-family [stack], without quotes.
String _firstFamily(String stack) =>
    stack.split(',').first.trim().replaceAll('"', '').replaceAll("'", '');

/// Whether the code of a file builds [builder]: `ThemeData.x` sets `x:`,
/// `A.b` declares `A` with a member `b`, a name declares a class or a
/// top-level function.
bool _builds(String builder, String code) {
  final parts = builder.split('.');
  if (parts.length == 2 && parts.first == 'ThemeData') {
    return RegExp('\\b${parts[1]}\\s*:').hasMatch(code);
  }
  final declared = RegExp('(?:class|extension|mixin|enum)\\s+${parts.first}\\b')
      .hasMatch(code);
  if (parts.length == 2) {
    return declared && RegExp('\\b${parts[1]}\\s*\\(').hasMatch(code);
  }
  return declared ||
      RegExp(
        '^[A-Za-z].*\\b${parts.first}\\s*\\(',
        multiLine: true,
      ).hasMatch(code);
}

/// [content] with its comments replaced by spaces; strings stay.
String _withoutComments(String content) {
  final buffer = content.split('');
  for (final comment in DartSource(content).comments) {
    for (var i = comment.start; i < comment.start + comment.text.length; i++) {
      if (buffer[i] != '\n') buffer[i] = ' ';
    }
  }
  return buffer.join();
}

String _camelCase(String kebab) {
  final parts = kebab.split(RegExp('[-_.]'));
  return parts.first +
      parts
          .skip(1)
          .map(
            (part) =>
                part.isEmpty ? '' : part[0].toUpperCase() + part.substring(1),
          )
          .join();
}

Violation _missingFile(String fileName) => Violation(
  '$tokenDir/$fileName',
  1,
  'tokens: the token class file does not exist',
);

Violation _missingConstant(String tokensJson, String token, String constant) =>
    Violation(
      tokensPath,
      _tokenLine(tokensJson, token),
      'tokens: "$token" has no Dart constant $constant',
    );

Violation _extraConstant(String fileName, int line, String constant) =>
    Violation(
      '$tokenDir/$fileName',
      line,
      'tokens: $constant has no token in $tokensPath',
    );

int _tokenLine(String tokensJson, String name) =>
    _lineOfText(tokensJson, '"name": "$name"') ??
    _lineOfText(tokensJson, '"$name"') ??
    1;

int _jsonKeyLine(String tokensJson, String key) =>
    _lineOfText(tokensJson, '"$key":') ?? 1;

int? _lineOfText(String content, String text) {
  final index = content.indexOf(text);
  return index == -1 ? null : lineOf(content, index);
}
