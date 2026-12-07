// What tool/render_design.dart and tool/check_design.dart share about the
// design files (doc/spec/design.md): the token stylesheet that mirrors
// tokens.json, the render record of an area's sheet and of the showcase,
// and the fingerprint it holds.
// Add new helpers here with a unit test.
import 'dart:convert';

const designTokensPath = 'doc/design/system/tokens.json';
const tokensCssPath = 'doc/design/system/tokens.css';
const elementCssPath = 'doc/design/system/element.css';
const screenDir = 'doc/design/screen';
const canvasFile = 'canvas.json';
const recordFile = 'render.json';
const sourceSuffix = '.dc.html';

/// The overview sheet of an area, in its folder.
const sheetFile = 'sheet.webp';

/// The folder of a device folder (`<area>/<device>/`) that holds its canvas:
/// [canvasFile], the cover ([coverFile]) and the mockup sources.
const canvasDir = 'canvas';

/// The device whose mockups the showcase shows: its tiles are phone frames.
const showcaseDevice = 'phone';

/// The folder of the README images: the showcase (from [showcasePath]), a
/// WebP of each HTML page there, and [imageRecordPath], the record of them
/// all.
const imageDir = 'doc/image';
const showcasePath = '$imageDir/showcase.json';
const showcaseImagePath = '$imageDir/screen.webp';
const imageRecordPath = '$imageDir/render.json';

/// The canvas's entry artboard: the cover of its area, not a mockup.
const coverFile = 'Main.dc.html';

/// The end of the name of a dark mockup.
const darkSuffix = '--dark';

/// The modifier of a mockup drawn in landscape, before [darkSuffix].
const landscapeSuffix = '--landscape';

/// A mockup name: `<screen>--<state>` with an optional `--landscape`, then
/// an optional `--dark`.
final mockupName = RegExp(
  r'^[a-z0-9]+(?:-[a-z0-9]+)*--[a-z0-9]+(?:-[a-z0-9]+)*(?:--landscape)?'
  r'(?:--dark)?$',
);

final _alias = RegExp(r'^\{([^{}]+)\}$');

/// The orientation a mockup [name] is drawn in: `landscape` with
/// [landscapeSuffix], else `portrait`.
String orientationOf(String name) {
  final light = name.endsWith(darkSuffix)
      ? name.substring(0, name.length - darkSuffix.length)
      : name;
  return light.endsWith(landscapeSuffix) ? 'landscape' : 'portrait';
}

/// The `<screen>--<state>` of a mockup [name], without its modifiers.
String stateOf(String name) {
  var state = name;
  for (final suffix in const [darkSuffix, landscapeSuffix]) {
    if (state.endsWith(suffix)) {
      state = state.substring(0, state.length - suffix.length);
    }
  }
  return state;
}

/// The 64-bit FNV-1a hash of [bytes] in hex: it tells a changed file from
/// an unchanged one, which needs no cryptographic hash.
String fingerprint(List<int> bytes) {
  var hash = 0xcbf29ce484222325;
  for (final byte in bytes) {
    hash = (hash ^ byte) * 0x100000001b3;
  }
  // An int is signed, so each 32-bit half is written on its own.
  String half(int value) =>
      (value & 0xffffffff).toRadixString(16).padLeft(8, '0');
  return '${half(hash >> 32)}${half(hash)}';
}

/// The stylesheet of [tokensJson] (the content of tokens.json) that every
/// artboard links as `tokens.css`: the colors of the first theme, the font
/// families and the `spacing`, `radius` and `size` tokens as CSS variables on
/// `:root`, and the colors of every other theme under
/// `[data-theme="<id>"]`. Throws a [FormatException] for a file that is not
/// JSON, not an object, or has no themes.
String tokensCss(String tokensJson) {
  final json = switch (jsonDecode(tokensJson)) {
    final Map<String, Object?> object => object,
    _ => throw const FormatException('tokens.json is not an object'),
  };
  final color = _object(json['color']);
  final themes = [
    if (color['themes'] case final List<Object?> list)
      for (final theme in list)
        if (theme case {'id': final String id}) id,
  ];
  if (themes.isEmpty) throw const FormatException('tokens.json has no themes');
  final colors = _tokens(color);
  String colorOf(String name, String theme, [int depth = 0]) {
    final value = switch (colors[name]) {
      final Map<String, Object?> byTheme =>
        byTheme[theme] ?? byTheme[themes.first],
      final other => other,
    };
    if (value case final String text when depth < 8) {
      if (_alias.firstMatch(text) case final alias?) {
        return colorOf(alias[1]!, theme, depth + 1);
      }
      return text;
    }
    throw FormatException('the color $name has no value for $theme');
  }

  String block(String selector, Map<String, String> variables) =>
      '$selector { ${[for (final MapEntry(:key, :value) in variables.entries) '--$key: $value;'].join(' ')} }';

  final families = switch (json['type']) {
    {'families': final Map<String, Object?> families} => families,
    _ => const <String, Object?>{},
  };
  return [
    '/* The tokens of tokens.json as CSS variables: light on :root, dark '
        'under [data-theme="dark"]. */',
    block(':root', {
      for (final name in colors.keys) name: colorOf(name, themes.first),
      for (final MapEntry(:key, :value) in families.entries)
        'font-$key': '$value',
      for (final family in const ['spacing', 'radius', 'size'])
        for (final MapEntry(:key, :value) in _tokens(
          _object(json[family]),
        ).entries)
          key: '$value',
    }),
    for (final theme in themes.skip(1))
      block('[data-theme="$theme"]', {
        for (final name in colors.keys) name: colorOf(name, theme),
      }),
    '',
  ].join('\n');
}

/// The CSS variables of [css] by selector, each `--name` without its dashes
/// to its value; comments are left out.
Map<String, Map<String, String>> cssVariables(String css) {
  final result = <String, Map<String, String>>{};
  final text = css.replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), '');
  for (final rule in RegExp(r'([^{}]+)\{([^{}]*)\}').allMatches(text)) {
    final variables = result.putIfAbsent(rule[1]!.trim(), () => {});
    for (final declaration in rule[2]!.split(';')) {
      final colon = declaration.indexOf(':');
      final name = declaration.substring(0, colon < 0 ? 0 : colon).trim();
      if (!name.startsWith('--')) continue;
      variables[name.substring(2)] = declaration.substring(colon + 1).trim();
    }
  }
  return result;
}

/// The render record of an area's sheet or of the showcase: the fingerprint
/// of each file the render read and of each image it wrote, by path from the
/// repository root.
typedef RenderRecord = ({
  Map<String, String> inputs,
  Map<String, String> outputs,
});

/// [record] as the content of `render.json`.
String encodeRecord(RenderRecord record) {
  Map<String, String> sorted(Map<String, String> map) => Map.fromEntries(
    map.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
  );
  return '${const JsonEncoder.withIndent('  ').convert({'inputs': sorted(record.inputs), 'outputs': sorted(record.outputs)})}\n';
}

/// The record in [content] (of `render.json`), or null when it is not one.
RenderRecord? decodeRecord(String content) {
  final Object? json;
  try {
    json = jsonDecode(content);
  } on FormatException {
    return null;
  }
  Map<String, String> strings(Map<String, Object?> map) => {
    for (final MapEntry(:key, :value) in map.entries)
      if (value is String) key: value,
  };
  if (json case {
    'inputs': final Map<String, Object?> inputs,
    'outputs': final Map<String, Object?> outputs,
  }) {
    return (inputs: strings(inputs), outputs: strings(outputs));
  }
  return null;
}

/// [canvas] (the decoded `canvas.json`) laid out by the template of
/// doc/spec/design.md, Screens: the order is the cover, then the light
/// mockups grouped by screen (in the order the screens first appear, each
/// screen's states in their canvas order), then the dark mockups, each in
/// the place of its light pair. Each screen of each theme is one row with a
/// note above it (`<screen> · light`), the light rows above the dark ones,
/// [canvasGap] between artboards and rows; a dark artboard lies in the column
/// of its light pair, and the cover left of the first row. Other keys are
/// kept; artboards that are neither the cover nor a mockup keep their place
/// after the mockups.
Map<String, Object?> laidOutCanvas(Map<String, Object?> canvas) {
  final boards = _object(canvas['boards']);
  final order = [
    if (canvas['order'] case final List<Object?> list)
      ...list.whereType<String>(),
  ];
  String nameOf(String file) => switch (boards[file]) {
    {'title': final String title} => title,
    _ =>
      file.endsWith(sourceSuffix)
          ? file.substring(0, file.length - sourceSuffix.length)
          : file,
  };
  final mockups = [
    for (final file in order)
      if (file != coverFile && mockupName.hasMatch(nameOf(file))) file,
  ];
  final others = [
    for (final file in order)
      if (file != coverFile && !mockups.contains(file)) file,
  ];
  final dark = {
    for (final file in mockups)
      if (nameOf(file).endsWith(darkSuffix)) nameOf(file): file,
  };
  final lightRows = <String, List<String>>{};
  for (final file in mockups) {
    if (!nameOf(file).endsWith(darkSuffix)) {
      lightRows.putIfAbsent(nameOf(file).split('--').first, () => []).add(file);
    }
  }
  final darkRows = <String, List<String?>>{
    for (final MapEntry(key: screen, value: row) in lightRows.entries)
      screen: [
        for (final file in row) dark.remove('${nameOf(file)}$darkSuffix'),
      ],
  };
  for (final file in dark.values) {
    darkRows.putIfAbsent(nameOf(file).split('--').first, () => []).add(file);
  }
  int size(String file, String key) => switch (_object(boards[file])[key]) {
    final num value => value.round(),
    _ => 0,
  };
  final placed = <String, (int, int)>{};
  final notes = <String, Object?>{};
  // The left edge of each light column and the end of each light row.
  final columns = <String, ({List<int> lefts, int end})>{};
  var top = 0;
  for (final (theme, rows) in [('light', lightRows), ('dark', darkRows)]) {
    for (final MapEntry(key: screen, value: row) in rows.entries) {
      final rowTop = top + _noteSpace;
      final light = columns[screen];
      final lefts = <int>[];
      var left = light?.end ?? 0;
      var width = 0;
      var height = 0;
      for (final (index, file) in row.indexed) {
        if (file == null) continue;
        final paired = light != null && index < light.lefts.length;
        final x = paired ? light.lefts[index] : left;
        if (!paired) left += size(file, 'w') + canvasGap;
        lefts.add(x);
        placed[file] = (x, rowTop);
        if (size(file, 'h') > height) height = size(file, 'h');
        if (x + size(file, 'w') > width) width = x + size(file, 'w');
      }
      columns[screen] ??= (lefts: lefts, end: left);
      notes['$theme${screen.replaceAll('-', '')}'] = {
        'x': 0,
        'y': top,
        'text': '$screen · $theme',
        'kind': 'title1',
        'maxW': width,
      };
      top = rowTop + height + canvasGap;
    }
  }
  final newBoards = <String, Object?>{
    for (final MapEntry(key: file, value: entry) in boards.entries)
      file: switch (placed[file] ??
          (file == coverFile
              ? (-size(coverFile, 'w') - canvasGap, _noteSpace)
              : null)) {
        (final x, final y) => {..._object(entry), 'x': x, 'y': y},
        null => entry,
      },
  };
  return {
    ...canvas,
    'boards': newBoards,
    'order': [
      if (boards.containsKey(coverFile)) coverFile,
      for (final rows in [lightRows, darkRows])
        for (final row in rows.values) ...row.whereType<String>(),
      ...others,
    ],
    'notes': notes,
  };
}

/// The distance between two artboards, and between two rows, of a canvas.
const canvasGap = 80;

/// The room above a canvas row for its note.
const _noteSpace = 300;

/// The values of a family `{"tokens": [{"name", "value"}]}` by name.
Map<String, Object?> _tokens(Map<String, Object?> family) => {
  if (family['tokens'] case final List<Object?> tokens)
    for (final token in tokens)
      if (token case {'name': final String name, 'value': final value})
        name: value,
};

/// [value] when it is a JSON object, else an empty one.
Map<String, Object?> _object(Object? value) => switch (value) {
  final Map<String, Object?> object => object,
  _ => const {},
};
