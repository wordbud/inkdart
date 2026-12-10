import 'package:test/test.dart';
import 'package:inkdart_runtime/inkdart_runtime.dart';
import 'common/test_convenience_methods.dart';

void main() {
  group('Knot Tests', () {
    test('single_line_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/knot/single-line.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('Hello, world!'));
    });

    test('multi_line_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/knot/multi-line.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);

      expect(text.length, equals(3));
      expect(text[0], equals('Hello, world!'));
      expect(text[1], equals('Hello?'));
      expect(text[2], equals('Hello, are you there?'));
    });

    test('strip_empty_lines_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/knot/strip-empty-lines.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);

      expect(text.length, equals(3));
      expect(text[0], equals('Hello, world!'));
      expect(text[1], equals('Hello?'));
      expect(text[2], equals('Hello, are you there?'));
    });

    test('param_strings_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/knot/param-strings.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      story.chooseChoiceIndex(2);

      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('"I accuse myself!" Poirot declared.'));
    });

    test('param_ints_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/knot/param-ints.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      story.chooseChoiceIndex(1);

      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('You give 2 dollars.'));
    });

    test('param_floats_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/knot/param-floats.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      story.chooseChoiceIndex(1);

      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('You give 2.5 dollars.'));
    });

    test('param_vars_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/knot/param-vars.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      story.chooseChoiceIndex(1);

      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('You give 2 dollars.'));
    });

    test('param_multi_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/knot/param-multi.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('You give 1 or 2 dollars. Hmm.'));
    });

    test('param_recurse_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/knot/param-recurse.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);

      expect(text.length, equals(2));
      expect(text[0], equals('"The result is 120!" you announce.'));
    });
  });
}
