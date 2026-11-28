import 'package:flutter_test/flutter_test.dart';

import '../../tool/dart_source.dart';

List<String> _values(String source) => [
  for (final string in DartSource(source).strings) string.value,
];

List<String> _comments(String source) => [
  for (final comment in DartSource(source).comments) comment.text,
];

void main() {
  group('strings', () {
    test('reads single and double quotes with escapes', () {
      expect(_values(r'''f('a\'b', "c\"d");'''), [r"a\'b", r'c\"d']);
    });

    test('reads raw strings without escapes or interpolation', () {
      expect(_values(r"""f(r'a\', r"$b");"""), [r'a\', r'$b']);
    });

    test('reads triple quotes with quotes and line breaks inside', () {
      const source = "f('''a ' \"\n'' b''', \"\"\"c \"\" d\"\"\");";

      expect(_values(source), ["a ' \"\n'' b", 'c "" d']);
    });

    test('reads a raw triple-quoted string', () {
      expect(_values("f(r'''a\\'''); g('b');"), [r'a\', 'b']);
    });

    test(r'reads ${…} with nested quotes and braces', () {
      const source =
          r"f('a ${m['k']} b ${{'x': 1}['x']} c', 'd');"
          '\n';

      expect(_values(source), [r"a ${m['k']} b ${{'x': 1}['x']} c", 'd']);
    });

    test(r'reads a nested string with its own ${…}', () {
      const source = r"""f("a ${g('b ${h("c")}')} d");""";

      expect(_values(source), [r"""a ${g('b ${h("c")}')} d"""]);
    });

    test(r'reads $name without braces', () {
      expect(_values(r"f('a $b c', 'd');"), [r'a $b c', 'd']);
    });

    test('joins adjacent literals, also across lines and comments', () {
      const source = "f('a '\n    'b ' // note\n    \"c\", 'd');\n";

      expect(_values(source), ['a b c', 'd']);
    });

    test('ends an unclosed one-line string at the line break', () {
      expect(_values("f('a\ng('b');"), ['a', 'b']);
    });

    test('a quote in a comment starts no string', () {
      expect(_values("// it's\n/* don't */ f('a');"), ['a']);
    });

    test(r'r at the end of a name is not a raw prefix', () {
      expect(_values(r"""f(bar, r'a\', 'b\'c');"""), [r'a\', r"b\'c"]);
    });
  });

  group('comments', () {
    test('reads line and block comments', () {
      const source = 'a(); // one\n/* two */ b(); /// three\n';

      expect(_comments(source), ['// one', '/* two */', '/// three']);
    });

    test('reads nested block comments as one', () {
      expect(_comments('/* a /* b */ c */ d();'), ['/* a /* b */ c */']);
    });

    test('comment markers in a string start no comment', () {
      expect(_comments("f('// a', '/* b */'); // c"), ['// c']);
    });

    test('an unclosed block comment ends the file', () {
      expect(_comments('a(); /* b'), ['/* b']);
    });
  });

  group('masked', () {
    test('replaces strings and comments with spaces, keeping lines', () {
      const source = "f('a', // b\n  '''c\nd''');";
      final masked = DartSource(source).masked;

      expect(masked, 'f(   ,     \n      \n    );');
      expect(masked.length, source.length);
    });

    test(r'masks the code of a ${…} interpolation', () {
      expect(DartSource(r"f('${expect(a)}');").masked, 'f(              );');
    });

    test('lineAt counts from 1', () {
      final source = DartSource("a;\nb('x');\n");

      expect(source.lineAt(0), 1);
      expect(source.lineAt(source.strings.single.start), 2);
    });
  });
}
