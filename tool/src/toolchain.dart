// The Verified toolchain table of doc/spec/tech-stack.md, which
// tool/check_setup.dart compares with the SDK it runs on and
// tool/check_spec.dart with `.fvmrc`. Add new helpers here with a unit test.

const techStackPath = 'doc/spec/tech-stack.md';
const toolchainHeading = 'Verified toolchain';

final _heading = RegExp(r'^#{1,6} +(.*?)(?: +#+)? *$');
final _anyHeading = RegExp(r'^#{1,6} ');
final _newline = RegExp(r'\r?\n');
final _headingNumber = RegExp(r'^\d+\. +');
final _hashes = RegExp(r'^#+');
final _row = RegExp(r'^\| *(Flutter|Dart) *\| *([^|]*?) *\|');

/// A row of the Verified toolchain table: its line (from 1) and version.
typedef ToolchainRow = ({int line, String version});

/// The Verified toolchain section of [techStack] (the content of
/// doc/spec/tech-stack.md): the line of its heading (from 1), or null without
/// the section, and its Flutter and Dart rows by tool, the first of each. The
/// heading may carry a number (`## 4. Verified toolchain`); the section ends
/// at the next heading of the same or a higher level, as in
/// doc/agent-reading.md.
({int? heading, Map<String, ToolchainRow> rows}) readToolchain(
  String techStack,
) {
  final lines = techStack.split(_newline);
  final start = lines.indexWhere(_isToolchainHeading);
  if (start == -1) return (heading: null, rows: const {});

  final level = _headingLevel(lines[start]);
  final rows = <String, ToolchainRow>{};
  for (var i = start + 1; i < lines.length; i++) {
    if (_anyHeading.hasMatch(lines[i]) && _headingLevel(lines[i]) <= level) {
      break;
    }
    if (_row.firstMatch(lines[i]) case final match?) {
      rows.putIfAbsent(match[1]!, () => (line: i + 1, version: match[2]!));
    }
  }
  return (heading: start + 1, rows: rows);
}

/// The number of `#` of a heading [line].
int _headingLevel(String line) =>
    line.length - line.replaceFirst(_hashes, '').length;

bool _isToolchainHeading(String line) {
  final match = _heading.firstMatch(line);
  return match != null &&
      match[1]!.replaceFirst(_headingNumber, '') == toolchainHeading;
}
