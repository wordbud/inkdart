import 'package:test/test.dart';
import 'package:inkdart_compiler/src/compiler.dart';

Compiler _compile(String source) => Compiler(source);

void main() {
  group('Japanese & CJK identifier support', () {
    // Ports upstream ink commit 95296dc ("Renaming Chinese char range to
    // CJKUnifiedIdeographs"). Confirms the U+4E00–U+9FFF block is still
    // accepted in identifiers after the rename. The block name change is
    // semantic only; the accepted code points are unchanged.
    test('CJK Unified Ideographs are accepted in identifiers', () {
      final source = '''
CONST 日本語pi = 3.1415
VAR 中文a = "hello"

== 漢字divert ==
-> END
''';

      final compiler = _compile(source);
      final story = compiler.compile();

      expect(story, isNotNull);
      expect(compiler.errors, isEmpty);
    });

    // Ports upstream ink commit 798dc1e ("Add Hiragana and Katakana character
    // ranges"). Confirms hiragana (U+3041–U+3096) is now permitted inside
    // identifiers; before this change the compiler would reject it.
    test('Hiragana characters are accepted in identifiers', () {
      final source = '''
CONST ひらがなpi = 3.1415
VAR あいうえお = "hello"

== さしすせそdivert ==
-> END
''';

      final compiler = _compile(source);
      final story = compiler.compile();

      expect(story, isNotNull);
      expect(compiler.errors, isEmpty);
    });

    // Ports upstream ink commit 798dc1e ("Add Hiragana and Katakana character
    // ranges"). Confirms katakana (U+30A0–U+30FC) is now permitted inside
    // identifiers; before this change the compiler would reject it.
    test('Katakana characters are accepted in identifiers', () {
      final source = '''
CONST カタカナpi = 3.1415
VAR アイウエオ = "hello"

== サシスセソdivert ==
-> END
''';

      final compiler = _compile(source);
      final story = compiler.compile();

      expect(story, isNotNull);
      expect(compiler.errors, isEmpty);
    });

    // Ports upstream ink commit 798dc1e. The Hiragana range deliberately
    // excludes the trailing sound marks (U+3097, U+3099–U+309F). Spot-check
    // that the documented upper bound U+3096 is accepted.
    test('Hiragana upper bound (U+3096) is in range', () {
      final source =
          '''
VAR foo${String.fromCharCode(0x3096)} = 1
''';

      final compiler = _compile(source);
      final story = compiler.compile();

      expect(story, isNotNull);
      expect(compiler.errors, isEmpty);
    });

    // Ports upstream ink commit 798dc1e. The Katakana range includes the
    // prolonged sound mark U+30FC at the upper bound. Spot-check that the
    // documented lower (U+30A0) and upper (U+30FC) bounds are accepted.
    test('Katakana bounds (U+30A0 and U+30FC) are in range', () {
      final source =
          '''
VAR foo${String.fromCharCode(0x30A0)} = 1
VAR bar${String.fromCharCode(0x30FC)} = 2
''';

      final compiler = _compile(source);
      final story = compiler.compile();

      expect(story, isNotNull);
      expect(compiler.errors, isEmpty);
    });
  });
}
