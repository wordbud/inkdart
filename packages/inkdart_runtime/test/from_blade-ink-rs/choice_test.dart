import 'package:test/test.dart';
import 'package:inkdart_runtime/inkdart_runtime.dart';
import 'common/test_convenience_methods.dart';

void main() {
  group('Choice Tests', () {
    test('no choice test', () {
      final errors = <String>[];

      final text = runStory(
        'test/from_blade-ink-rs/inkfiles/choices/no-choice-text.ink.json',
        null,
        errors,
      );

      expect(errors.length, equals(0));
      expect(joinText(text), equals('Hello world!\nHello back!\n'));
    });

    test('one test', () {
      final errors = <String>[];

      final text = runStory(
        'test/from_blade-ink-rs/inkfiles/choices/one.ink.json',
        null,
        errors,
      );

      expect(errors.length, equals(0));
      expect(
        joinText(text),
        equals('Hello world!\nHello back!\nHello back!\n'),
      );
    });

    test('multi choice test', () {
      final errors = <String>[];

      var text = runStory(
        'test/from_blade-ink-rs/inkfiles/choices/multi-choice.ink.json',
        [0],
        errors,
      );

      expect(errors.length, equals(0));
      expect(
        joinText(text),
        equals(
          'Hello, world!\nHello back!\nGoodbye\nHello back!\nNice to hear from you\n',
        ),
      );

      // Select second choice
      text = runStory(
        'test/from_blade-ink-rs/inkfiles/choices/multi-choice.ink.json',
        [1],
        errors,
      );

      expect(errors.length, equals(0));
      expect(
        joinText(text),
        equals('Hello, world!\nHello back!\nGoodbye\nGoodbye\nSee you later\n'),
      );
    });

    test('single choice1 test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/choices/single-choice.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('Hello, world!'));
    });

    test('single choice2 test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/choices/single-choice.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];
      nextAll(story, text);
      story.chooseChoiceIndex(0);
      text.clear();
      nextAll(story, text);

      expect(text.length, equals(2));
      expect(text[0], equals('Hello back!'));
      expect(text[1], equals('Nice to hear from you'));
    });

    test('suppress choice test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/choices/suppress-choice.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      expect(story.currentChoices[0].text, equals('Hello back!'));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('Nice to hear from you.'));
    });

    test('mixed choice test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/choices/mixed-choice.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      expect(story.currentChoices[0].text, equals('Hello back!'));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);

      expect(text.length, equals(2));
      expect(text[0], equals('Hello right back to you!'));
      expect(text[1], equals('Nice to hear from you.'));
    });

    test('varying choice test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/choices/varying-choice.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      expect(story.currentChoices.length, equals(2));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);

      expect(story.currentChoices.length, equals(1));
      expect(
        story.currentChoices[0].text,
        equals('The man with the briefcase?'),
      );
    });

    test('sticky choice test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/choices/sticky-choice.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      expect(story.currentChoices.length, equals(2));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);

      expect(story.currentChoices.length, equals(2));
    });

    test('fallback choice test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/choices/fallback-choice.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      expect(story.currentChoices.length, equals(2));
    });

    test('fallback choice2 test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/choices/fallback-choice.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      expect(story.currentChoices.length, equals(2));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);

      expect(isEnded(story), isTrue);
    });

    test('conditional choice test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/choices/conditional-choice.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      expect(story.currentChoices.length, equals(4));
    });

    test('label flow test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/choices/label-flow.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      expect(story.currentChoices.length, equals(2));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);

      expect(story.currentChoices.length, equals(2));
      expect(story.currentChoices[0].text, equals('\'Having a nice day?\''));
    });

    test('label flow2 test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/choices/label-flow.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      expect(story.currentChoices.length, equals(2));
      story.chooseChoiceIndex(1);

      text.clear();
      nextAll(story, text);

      expect(story.currentChoices.length, equals(2));
      expect(story.currentChoices[1].text, equals('Shove him aside'));
    });

    test('label scope test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/choices/label-scope.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);

      expect(story.currentChoices.length, equals(1));
      expect(story.currentChoices[0].text, equals('Found gatherpoint'));
    });

    test('divert choice test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/choices/divert-choice.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      expect(story.currentChoices.length, equals(2));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(2));
      expect(
        text[0],
        equals(
          'You pull a face, and the soldier comes at you! You shove the guard to one side, but he comes back swinging.',
        ),
      );

      expect(story.currentChoices.length, equals(1));
      expect(story.currentChoices[0].text, equals('Grapple and fight'));
    });
  });
}
