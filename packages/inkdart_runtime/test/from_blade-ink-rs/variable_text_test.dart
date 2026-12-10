import 'package:test/test.dart';
import 'package:inkdart_runtime/inkdart_runtime.dart';
import 'common/test_convenience_methods.dart';

void main() {
  group('Variable Text Tests', () {
    test('sequence_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/variabletext/sequence.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('The radio hissed into life. "Three!"'));

      story.chooseChoiceIndex(0);
      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('The radio hissed into life. "Two!"'));

      story.chooseChoiceIndex(0);
      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('The radio hissed into life. "One!"'));

      story.chooseChoiceIndex(0);
      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(
        text[0],
        equals(
          'The radio hissed into life. There was the white noise racket of an '
          'explosion.',
        ),
      );

      story.chooseChoiceIndex(0);
      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(
        text[0],
        equals(
          'The radio hissed into life. There was the white noise racket of an '
          'explosion.',
        ),
      );
    });

    test('cycle_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/variabletext/cycle.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('The radio hissed into life. "Three!"'));

      story.chooseChoiceIndex(0);
      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('The radio hissed into life. "Two!"'));

      story.chooseChoiceIndex(0);
      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('The radio hissed into life. "One!"'));

      story.chooseChoiceIndex(0);
      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('The radio hissed into life. "Three!"'));

      story.chooseChoiceIndex(0);
      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('The radio hissed into life. "Two!"'));
    });

    test('once_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/variabletext/once.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('The radio hissed into life. "Three!"'));

      story.chooseChoiceIndex(0);
      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('The radio hissed into life. "Two!"'));

      story.chooseChoiceIndex(0);
      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('The radio hissed into life. "One!"'));

      story.chooseChoiceIndex(0);
      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('The radio hissed into life.'));

      story.chooseChoiceIndex(0);
      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('The radio hissed into life.'));
    });

    test('empty_elements_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/variabletext/empty-elements.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('The radio hissed into life.'));

      story.chooseChoiceIndex(0);
      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('The radio hissed into life.'));

      story.chooseChoiceIndex(0);
      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('The radio hissed into life. "One!"'));
    });

    test('list_in_choice_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/variabletext/list-in-choice.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      expect(text.length, equals(1));
      expect(story.currentChoices[0].text, equals('"Hello, Master!"'));

      story.chooseChoiceIndex(0);
      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(story.currentChoices[0].text, equals('"Hello, Monsieur!"'));

      story.chooseChoiceIndex(0);
      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(story.currentChoices[0].text, equals('"Hello, you!"'));
    });
  });
}
