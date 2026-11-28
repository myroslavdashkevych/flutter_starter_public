// A small lexer for the text checks of Dart code in tool/: it finds string
// literals and comments, so a check reads only code, or only a test name.
// It knows raw strings, triple quotes, escapes, `$name` and `${…}`
// interpolations (with strings and comments inside), line comments and
// nested block comments. Anything else is code.
//
// Used by tool/check_architecture.dart and tool/check_naming.dart (code),
// tool/check_test_lint.dart (test lints) and tool/red_first.dart (test
// names), and by codeMatches in tool/src/project.dart. Add new cases here
// with a unit test.

/// A string literal, or adjacent literals that Dart joins into one string.
class DartString {
  const DartString(this.start, this.end, this.value);

  /// Offsets in the source: the first quote (or `r`) and after the last quote.
  final int start;
  final int end;

  /// The source text between the quotes, interpolations as written; adjacent
  /// literals are joined.
  final String value;
}

/// A `//` or `/* */` comment.
class DartComment {
  const DartComment(this.start, this.text);

  final int start;

  /// The source text, with its `//` or `/*`.
  final String text;
}

/// The string literals and comments of a Dart [source].
class DartSource {
  DartSource(this.source) {
    _lexCode(0, insideInterpolation: false);
    masked = String.fromCharCodes(_masked);
  }

  final String source;

  /// [source] with every string literal (its quotes included) and comment
  /// replaced by spaces; line breaks stay, so offsets and lines match.
  late final String masked;

  final List<DartComment> comments = [];
  final List<({int start, int end, String value})> _literals = [];
  late final List<int> _masked = source.codeUnits.toList();

  /// The top-level string literals, adjacent ones joined.
  List<DartString> get strings => _joinAdjacent();

  /// The 1-based line of [offset].
  int lineAt(int offset) =>
      '\n'.allMatches(source.substring(0, offset)).length + 1;

  /// Lexes code from [start]; inside an interpolation it stops after the
  /// `}` that closes it. Returns the offset where it stopped.
  int _lexCode(int start, {required bool insideInterpolation}) {
    var depth = 0;
    var i = start;
    while (i < source.length) {
      final char = source[i];
      if (source.startsWith('//', i)) {
        i = _lexLineComment(i);
      } else if (source.startsWith('/*', i)) {
        i = _lexBlockComment(i);
      } else if (char == "'" || char == '"') {
        i = _lexString(i, raw: false, record: !insideInterpolation);
      } else if ((char == 'r' || char == 'R') &&
          i + 1 < source.length &&
          (source[i + 1] == "'" || source[i + 1] == '"') &&
          (i == 0 || !_identifierChar.hasMatch(source[i - 1]))) {
        i = _lexString(i, raw: true, record: !insideInterpolation);
      } else if (char == '{') {
        depth++;
        i++;
      } else if (char == '}') {
        i++;
        if (insideInterpolation && depth-- == 0) return i;
      } else {
        i++;
      }
    }
    return i;
  }

  int _lexLineComment(int start) {
    var end = source.indexOf('\n', start);
    if (end == -1) end = source.length;
    comments.add(DartComment(start, source.substring(start, end)));
    _mask(start, end);
    return end;
  }

  int _lexBlockComment(int start) {
    var depth = 0;
    var i = start;
    while (i < source.length) {
      if (source.startsWith('/*', i)) {
        depth++;
        i += 2;
      } else if (source.startsWith('*/', i)) {
        i += 2;
        if (--depth == 0) break;
      } else {
        i++;
      }
    }
    comments.add(DartComment(start, source.substring(start, i)));
    _mask(start, i);
    return i;
  }

  /// Lexes the literal at [start] (its `r` when [raw]); returns its end.
  int _lexString(int start, {required bool raw, required bool record}) {
    final open = raw ? start + 1 : start;
    final quote = source[open];
    final triple = source.startsWith(quote * 3, open);
    final delimiter = triple ? quote * 3 : quote;
    final contentStart = open + delimiter.length;
    var i = contentStart;
    var contentEnd = source.length;
    while (i < source.length) {
      if (source.startsWith(delimiter, i)) {
        contentEnd = i;
        i += delimiter.length;
        break;
      }
      final char = source[i];
      if (!triple && char == '\n') {
        // An unclosed one-line string ends at the line break.
        contentEnd = i;
        break;
      }
      if (!raw && char == r'\') {
        i += 2;
      } else if (!raw && source.startsWith(r'${', i)) {
        i = _lexCode(i + 2, insideInterpolation: true);
      } else {
        i++;
      }
    }
    final end = i > source.length ? source.length : i;
    if (record) {
      _literals.add((
        start: start,
        end: end,
        value: source.substring(contentStart, contentEnd),
      ));
    }
    _mask(start, end);
    return end;
  }

  void _mask(int start, int end) {
    for (var i = start; i < end && i < source.length; i++) {
      if (_masked[i] != _newline) _masked[i] = _space;
    }
  }

  List<DartString> _joinAdjacent() {
    final joined = <DartString>[];
    for (final literal in _literals) {
      final last = joined.lastOrNull;
      if (last != null &&
          masked.substring(last.end, literal.start).trim().isEmpty) {
        joined[joined.length - 1] = DartString(
          last.start,
          literal.end,
          '${last.value}${literal.value}',
        );
      } else {
        joined.add(DartString(literal.start, literal.end, literal.value));
      }
    }
    return joined;
  }
}

final _identifierChar = RegExp(r'[\w$]');
const _space = 0x20;
const _newline = 0x0A;
