import 'package:test/test.dart';
import 'package:inkdart_runtime/inkdart_runtime.dart';
import 'common/test_convenience_methods.dart';

void main() {
  group('Variable Tests', () {
    test('variable_declaration_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/variable/variable-declaration.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(
        text[0],
        equals(
          '"My name is Jean Passepartout, but my friend\'s call me Jackie. '
          'I\'m 23 years old."',
        ),
      );
    });

    test('var_calc_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/variable/varcalc.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('The values are true and -1 and -6 and aa.'));
    });

    test('var_string_ink_bug_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/variable/varstringinc.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      story.chooseChoiceIndex(0);
      text.clear();
      nextAll(story, text);

      expect(text.length, equals(2));
      expect(text[1], equals('ab.'));
    });

    test('var_divert_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/variable/var-divert.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      story.chooseChoiceIndex(1);

      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('Everybody dies.'));
    });
  });
}
