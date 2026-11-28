// Enforces the test rules of doc/spec/architecture.md, Testing: every page has
// a page test that calls testAccessibility; in test/, no `skip:` on a test,
// testWidgets or group (the `skip:` of blocTest skips states and stays), no
// `// ignore` comment, and every test asserts (checkTestFile).
// Every violation names the rule; add new rules here with a unit test.
//
// Usage: fvm dart run tool/check_test_lint.dart
import 'dart:io';

import 'dart_source.dart';
import 'review_diff.dart' show isNeverRead;
import 'src/project.dart';

/// Every page has a page test that checks the accessibility requirements
/// (doc/spec/architecture.md, Testing).
const _testingDocs = 'doc/spec/architecture.md, Testing';
final _pagePath = RegExp(r'^lib/(presentation/(?:.+/)?\w+_page)\.dart$');
const _accessibilityCall = 'testAccessibility(';

/// A call of a test or group function; a type before it makes it a
/// declaration (`void test(`), but a keyword that starts an expression does
/// not.
final _testCall = RegExp(r'(?<![\w$.])(test|testWidgets|group|blocTest)\b');
final _callKeywords = {'await', 'return', 'else', 'yield', 'throw', 'do', 'in'};
final _wordChar = RegExp(r'[\w$]');

/// An assertion: `expect`, `expectLater`, a verify function of mocktail, or a
/// helper whose name starts with `expect` or `_expect`.
final _assertionCall = RegExp(
  r'(?<![\w$.])(?:_?expect\w*|verify|verifyNever|verifyInOrder'
  r'|verifyNoMoreInteractions|verifyZeroInteractions)\s*\(',
);
const _blocTestAssertions = {'expect', 'verify', 'errors'};
final _ignoreComment = RegExp(r'^//\s*ignore(?:_for_file)?\s*:');
final _namedArgument = RegExp(r'^(\w+)\s*:(?!:)');

/// Returns a violation for each page in [libPaths] whose page test in
/// [pageTests] (path to content) is missing or does not call
/// `testAccessibility` outside a comment.
List<Violation> checkPageTests(
  Iterable<String> libPaths,
  Map<String, String> pageTests,
) => [
  for (final path in libPaths)
    if (_pagePath.firstMatch(path) case final match?)
      if (_pageTestRule('test/${match[1]}_test.dart', pageTests)
          case final rule?)
        Violation(path, 1, rule),
];

/// The test lints of the test file at [path] with [content]: no `skip:` on a
/// test, testWidgets or group, no `// ignore` comment, and every test,
/// testWidgets and blocTest asserts. Strings and comments are not code, so
/// the fixtures of tool tests pass.
List<Violation> checkTestFile(String path, String content) {
  final source = DartSource(content);
  final code = source.masked;
  final violations = <Violation>[
    for (final comment in source.comments)
      if (_ignoreComment.hasMatch(comment.text))
        Violation(
          path,
          source.lineAt(comment.start),
          'tests have no // ignore comment: fix what the analyzer reports '
          '($_testingDocs)',
        ),
  ];
  for (final match in _testCall.allMatches(code)) {
    if (_isDeclaration(code, match.start)) continue;
    final arguments = _callArguments(code, match.end);
    if (arguments == null) continue;
    final function = match[1]!;
    final named = {
      for (final argument in arguments)
        ?_namedArgument.firstMatch(argument.trim())?[1],
    };
    final line = source.lineAt(match.start);
    if (function != 'blocTest' && named.contains('skip')) {
      violations.add(
        Violation(
          path,
          line,
          '$function has no skip:: a test that cannot pass is fixed, or '
          'removed with a record ($_testingDocs)',
        ),
      );
    }
    final asserts = switch (function) {
      'group' => true,
      'blocTest' => named.any(_blocTestAssertions.contains),
      _ => _assertionCall.hasMatch(arguments.join(',')),
    };
    if (!asserts) {
      violations.add(
        Violation(
          path,
          line,
          function == 'blocTest'
              ? 'a blocTest asserts: it passes expect:, verify: or errors: '
                    '($_testingDocs)'
              : 'a $function asserts: it calls expect, expectLater, a verify '
                    'function of mocktail or a helper whose name starts with '
                    'expect or _expect ($_testingDocs)',
        ),
      );
    }
  }
  return violations;
}

/// Checks the page tests of the pages under `lib/` of [root] and the test
/// lints of every Dart file under `test/`; never-read files are never opened.
List<Violation> checkProject(Directory root) {
  final libPaths = readLibFiles(root).keys;
  final testPaths = [
    for (final path in listTestPaths(root))
      if (path.endsWith('.dart') && !isNeverRead(path)) path,
  ];
  String read(String path) => File('${root.path}/$path').readAsStringSync();
  return [
    ...checkPageTests(libPaths, {
      for (final path in testPaths)
        if (path.endsWith('_page_test.dart')) path: read(path),
    }),
    for (final path in testPaths) ...checkTestFile(path, read(path)),
  ];
}

/// Writes the report for [root] to [out] and returns the exit code.
int run(Directory root, StringSink out) =>
    report(checkProject(root), 'test lint', out);

void main() {
  exitCode = run(Directory.current, stdout);
}

String? _pageTestRule(String testPath, Map<String, String> pageTests) {
  final content = pageTests[testPath];
  if (content == null) {
    return '$testPath is missing: every page test calls testAccessibility '
        '($_testingDocs)';
  }
  return DartSource(content).masked.contains(_accessibilityCall)
      ? null
      : '$testPath does not call testAccessibility ($_testingDocs)';
}

/// Whether the name at [index] in [code] is declared, not called: a type ends
/// right before it, whitespace skipped. A type ends in a word that is not in
/// [_callKeywords], in a `>` that is not part of `=>`, or in a `?` right after
/// a word or a `>` (a `?` after a space is a conditional).
bool _isDeclaration(String code, int index) {
  var end = index;
  while (end > 0 && code[end - 1].trim().isEmpty) {
    end--;
  }
  if (end > 0 && code[end - 1] == '?') {
    return end > 1 &&
        (_wordChar.hasMatch(code[end - 2]) || code[end - 2] == '>');
  }
  if (end > 0 && code[end - 1] == '>') {
    return !code.startsWith('=>', end - 2);
  }
  var start = end;
  while (start > 0 && _wordChar.hasMatch(code[start - 1])) {
    start--;
  }
  final word = code.substring(start, end);
  return word.isNotEmpty && !_callKeywords.contains(word);
}

/// The arguments, split at their top-level commas, of the call whose name
/// ends at [start] in [code] (type arguments allowed), or null when no call
/// follows.
List<String>? _callArguments(String code, int start) {
  var i = start;
  while (i < code.length && code[i].trim().isEmpty) {
    i++;
  }
  if (i < code.length && code[i] == '<') {
    var depth = 0;
    for (; i < code.length; i++) {
      if (code[i] == '<') depth++;
      if (code[i] == '>' && --depth == 0) break;
    }
    i++;
    while (i < code.length && code[i].trim().isEmpty) {
      i++;
    }
  }
  if (i >= code.length || code[i] != '(') return null;
  final arguments = <String>[];
  var depth = 0;
  var argumentStart = i + 1;
  for (; i < code.length; i++) {
    final char = code[i];
    if ('([{'.contains(char)) depth++;
    if (')]}'.contains(char) && --depth == 0) {
      arguments.add(code.substring(argumentStart, i));
      return arguments;
    }
    if (depth == 1 && char == ',') {
      arguments.add(code.substring(argumentStart, i));
      argumentStart = i + 1;
    }
  }
  arguments.add(code.substring(argumentStart));
  return arguments;
}
