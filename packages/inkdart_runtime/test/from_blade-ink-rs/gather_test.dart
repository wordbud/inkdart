import 'package:test/test.dart';
import 'package:inkdart_runtime/inkdart_runtime.dart';
import 'common/test_convenience_methods.dart';

void main() {
  group('Gather Tests', () {
    test('gather_basic_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/gather/gather-basic.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      story.chooseChoiceIndex(1);

      text.clear();
      nextAll(story, text);

      expect(text.length, equals(3));
      expect(text[0], equals('"Nothing, Monsieur!" I replied.'));
      expect(text[1], equals('"Very good, then."'));
      expect(text[2], equals('With that Monsieur Fogg left the room.'));
    });

    test('gather_chain_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/gather/gather-chain.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      expect(story.currentChoices.length, equals(3));
      story.chooseChoiceIndex(1);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(1));
      expect(
        text[0],
        equals(
          'I did not pause for breath but kept on running. The road could not '
          'be much further! Mackie would have the engine running, and then '
          'I\'d be safe.',
        ),
      );
      expect(story.currentChoices.length, equals(2));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(2));
      expect(
        text[0],
        equals(
          'I reached the road and looked about. And would you believe it?',
        ),
      );
      expect(
        text[1],
        equals('The road was empty. Mackie was nowhere to be seen.'),
      );
    });

    test('nested_flow_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/gather/nested-flow.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      story.chooseChoiceIndex(2);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(2));
      expect(text[0], equals('"Myself!"'));
      expect(
        text[1],
        equals(
          'Mrs. Christie lowered her manuscript a moment. The rest of the '
          'writing group sat, open-mouthed.',
        ),
      );
    });

    test('deep_nesting_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/gather/deep-nesting.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(2));
      expect(text[0], equals('"...Tell us a tale Captain!"'));
      expect(text[1], equals('To a man, the crew began to yawn.'));
    });

    test('complex_flow1_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/gather/complex-flow.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      story.chooseChoiceIndex(1);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(1));
      expect(
        text[0],
        equals('... but I said nothing and we passed the day in silence.'),
      );
    });

    test('complex_flow2_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/gather/complex-flow.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(3));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(2));
      story.chooseChoiceIndex(1);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(2));
      story.chooseChoiceIndex(1);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(3));
    });
  });
}
