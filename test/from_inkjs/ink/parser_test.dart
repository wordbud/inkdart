import 'package:test/test.dart';
import 'package:inkdart/src/compiler/parser/ink_parser.dart';
import 'package:inkdart/src/compiler/parser/string_parser/string_parser.dart';
import 'package:inkdart/src/compiler/parser/character_range.dart';

void main() {
  group('Parser', () {
    // TestStringParserA
    test('tests string parser A', () {
      final parser = CompilerStringParser('A');
      final results = parser.interleave<String>(
        () => parser.parseString('A'),
        () => parser.parseString('B'),
      );

      expect(results, equals(['A']));
    });

    // TestStringParserABAB
    test('tests string parser ABAB', () {
      final parser = CompilerStringParser('ABAB');
      final results = parser.interleave<String>(
        () => parser.parseString('A'),
        () => parser.parseString('B'),
      );

      expect(results, equals(['A', 'B', 'A', 'B']));
    });

    // TestStringParserABAOptional
    test('tests string parser ABA optional', () {
      final parser = CompilerStringParser('ABAA');
      final results = parser.interleave<String>(
        () => parser.parseString('A'),
        parser.optional(() => parser.parseString('B')),
      );

      expect(results, equals(['A', 'B', 'A', 'A']));
    });

    // TestStringParserABAOptional2
    test('tests string parser ABA optional 2', () {
      final parser = CompilerStringParser('BABB');
      final results = parser.interleave<String>(
        parser.optional(() => parser.parseString('A')),
        () => parser.parseString('B'),
      );

      expect(results, equals(['B', 'A', 'B', 'B']));
    });

    // TestStringParserB
    test('tests string parser B', () {
      final parser = CompilerStringParser('B');
      final result = parser.interleave<String>(
        () => parser.parseString('A'),
        () => parser.parseString('B'),
      );

      expect(result, isNull);
    });

    // TestCharacterRangeIdentifiersForConstNamesWithAsciiPrefix
    test(
      'tests character range identifier for const names with ASCII prefix',
      () {
        final ranges = CompilerInkParser.listAllCharacterRanges();
        for (final range in ranges) {
          final identifier = _generateIdentifierFromCharacterRange(range);
          final storyString =
              '''
CONST pi$identifier = 3.1415
CONST a$identifier = "World"
CONST b$identifier = 3
''';
          final parser = CompilerInkParser(storyString, null, null, null, null);
          final compiledStory = parser.parseStory();

          expect(compiledStory, isNotNull);
        }
      },
    );

    // TestCharacterRangeIdentifiersForConstNamesWithAsciiSuffix
    test(
      'tests character range identifier for const names with ASCII suffix',
      () {
        final ranges = CompilerInkParser.listAllCharacterRanges();
        for (final range in ranges) {
          final identifier = _generateIdentifierFromCharacterRange(range);
          final storyString =
              '''
CONST ${identifier}pi = 3.1415
CONST ${identifier}a = "World"
CONST ${identifier}b = 3
''';
          final parser = CompilerInkParser(storyString, null, null, null, null);
          final compiledStory = parser.parseStory();

          expect(compiledStory, isNotNull);
        }
      },
    );

    // TestCharacterRangeIdentifiersForSimpleVariableNamesWithAsciiPrefix
    test(
      'tests character range identifier for simple variable names with ASCII prefix',
      () {
        final ranges = CompilerInkParser.listAllCharacterRanges();
        for (final range in ranges) {
          final identifier = _generateIdentifierFromCharacterRange(range);
          final storyString =
              '''
VAR ${identifier}pi = 3.1415
VAR ${identifier}a = "World"
VAR ${identifier}b = 3
''';
          final parser = CompilerInkParser(storyString, null, null, null, null);
          final compiledStory = parser.parseStory();

          expect(compiledStory, isNotNull);
        }
      },
    );

    // TestCharacterRangeIdentifiersForSimpleVariableNamesWithAsciiSuffix
    test(
      'tests character range identifier for simple variable names with ASCII suffix',
      () {
        final ranges = CompilerInkParser.listAllCharacterRanges();
        for (final range in ranges) {
          final identifier = _generateIdentifierFromCharacterRange(range);
          final storyString =
              '''
VAR pi$identifier = 3.1415
VAR a$identifier = "World"
VAR b$identifier = 3
''';
          final parser = CompilerInkParser(storyString, null, null, null, null);
          final compiledStory = parser.parseStory();

          expect(compiledStory, isNotNull);
        }
      },
    );

    // TestCharacterRangeIdentifiersForDivertNamesWithAsciiPrefix
    test(
      'tests character range identifier for divert names with ASCII prefix',
      () {
        final ranges = CompilerInkParser.listAllCharacterRanges();
        for (final range in ranges) {
          final rangeString = _generateIdentifierFromCharacterRange(range);
          final storyString =
              '''
VAR ${rangeString}z = -> ${rangeString}divert

== ${rangeString}divert ==
-> END
''';
          final parser = CompilerInkParser(storyString, null, null, null, null);
          final compiledStory = parser.parseStory();

          expect(compiledStory, isNotNull);
        }
      },
    );

    // TestCharacterRangeIdentifiersForDivertNamesWithAsciiSuffix
    test(
      'tests character range identifier for divert names with ASCII suffix',
      () {
        final ranges = CompilerInkParser.listAllCharacterRanges();
        for (final range in ranges) {
          final rangeString = _generateIdentifierFromCharacterRange(range);
          final storyString =
              '''
VAR z$rangeString = -> divert$rangeString

== divert$rangeString ==
-> END
''';
          final parser = CompilerInkParser(storyString, null, null, null, null);
          final compiledStory = parser.parseStory();

          expect(compiledStory, isNotNull);
        }
      },
    );
  });
}

String _generateIdentifierFromCharacterRange(
  CompilerCharacterRange range, [
  String? varNameUniquePart,
]) {
  final buffer = StringBuffer();
  if (varNameUniquePart != null && varNameUniquePart.isNotEmpty) {
    buffer.write(varNameUniquePart);
  }

  final charset = range.toCharacterSet();

  for (final c in charset.set) {
    buffer.write(c);
  }

  return buffer.toString();
}
