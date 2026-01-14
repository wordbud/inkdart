import 'package:test/test.dart';
import 'package:inkdart/src/compiler/parser/ink_parser.dart';

void main() {
  group('Core parsers', () {
    test('parses moo', () {
      final parser = CompilerInkParser(
        'moo text and then an arrow\n-> happens ',
        null,
        null,
        null,
        null,
      );
      final ret = parser.parseString('moo');
      expect(ret, equals('moo'));
      expect(parser.index, equals(3));
    });

    test('parses moo until', () {
      final parser = CompilerInkParser(
        'moo text -> and then an -> happens ',
        null,
        null,
        null,
        null,
      );

      final ret = parser.parseUntilCharactersFromString('->');
      expect(ret, equals('moo text '));
      expect(parser.index, equals(9));

      parser.parseString('->');

      final ret2 = parser.parseUntilCharactersFromString('->');
      expect(ret2, equals(' and then an '));
      expect(parser.index, equals(24));
    });

    test('parses newLine', () {
      final parser = CompilerInkParser(
        'moo text and \nthen an -> happens\nand what ?',
        null,
        null,
        null,
        null,
      );
      parser.index = 13;

      final ret = parser.parseNewline();
      expect(ret, equals('\n'));
      expect(parser.index, equals(14));

      final ret2 = parser.parseUntilCharactersFromString('->');
      expect(ret2, equals('then an '));
      expect(parser.index, equals(22));

      // Note: The following tests use private methods (_newline, _endOfFile)
      // which are not accessible from outside the library in Dart.
      // These tests are commented out but kept for reference.
      // To test these, the methods would need to be made public or tested
      // at a higher level of abstraction.

      // final ret2b = parser.parseUntil(
      //   parser._newline,
      //   CompilerCharacterSet('\n\r'),
      // );
      // expect(ret2b, equals('-> happens'));
      // expect(parser.index, equals(32));
      // parser.index = 22;

      // final ret2t = parser.parseUntil(
      //   parser._endOfFile,
      //   CompilerCharacterSet('\n\r'),
      // );
      // expect(ret2t, equals('-> happens\nand what ?'));
      // expect(parser.index, equals(43));
      // parser.index = 22;

      // final ret3 = parser.parseUntil(
      //   () => parser.oneOf([parser._newline, parser._endOfFile]),
      //   CompilerCharacterSet('\n\r'),
      // );
      // expect(ret3, equals('-> happens'));
      // expect(parser.index, equals(32));
    });

    test('parses interleave simple', () {
      final parser = CompilerInkParser('ABABA', null, null, null, null);
      final ret = parser.interleave<String>(
        () => parser.parseString('A'),
        () => parser.parseString('B'),
      );
      expect(ret, equals(['A', 'B', 'A', 'B', 'A']));
    });

    // Note: This test uses private method _multilineWhitespace which is not
    // accessible from outside the library in Dart. Commented out but kept
    // for reference.
    // test('parses interleave complex 1', () {
    //   final parser = CompilerInkParser(
    //     'A\n\n    \nB\nA\nC   \n\nA\nB\nD\nA\nB\n',
    //     null,
    //     null,
    //     null,
    //     null,
    //   );
    //   final ret = parser.interleave<String>(
    //     parser.optional(parser._multilineWhitespace),
    //     () => parser.oneOf([
    //       () => parser.parseString('A'),
    //       () => parser.parseString('B'),
    //       () => parser.parseString('C'),
    //     ]),
    //     () => parser.parseString('D'),
    //   );
    //   expect(ret, equals(['A', 'B', 'A', 'C', 'A', 'B']));
    //   expect(parser.index, equals(22));
    // });
  });
}
