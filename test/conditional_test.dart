import 'package:test/test.dart';
import 'package:inkdart/inkdart.dart';
import 'common/mod.dart';

void main() {
  group('Conditional Tests', () {
    test('iftrue_test', () {
      final jsonString = getJsonString(
        'test/inkfiles/conditional/iftrue.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      print(story.buildStringOfHierarchy());

      final text = <String>[];
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('The value is 1.'));
    });

    test('iffalse_test', () {
      final jsonString = getJsonString(
        'test/inkfiles/conditional/iffalse.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      print(story.buildStringOfHierarchy());

      final text = <String>[];
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('The value is 3.'));
    });

    test('ifelse_test', () {
      final jsonString = getJsonString(
        'test/inkfiles/conditional/ifelse.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      print(story.buildStringOfHierarchy());

      final text = <String>[];
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('The value is 1.'));
    });

    test('ifelse_ext_test', () {
      final jsonString = getJsonString(
        'test/inkfiles/conditional/ifelse-ext.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      print(story.buildStringOfHierarchy());

      final text = <String>[];
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('The value is -1.'));
    });

    test('ifelse_ext_text1_test', () {
      final jsonString = getJsonString(
        'test/inkfiles/conditional/ifelse-ext-text1.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      print(story.buildStringOfHierarchy());

      final text = <String>[];
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('This is text 1.'));
      expect(story.currentChoices.length, equals(1));
      story.chooseChoiceIndex(0);

      nextAll(story, text);
      expect(text.length, equals(2));
      expect(text[1], equals('This is the end.'));
    });

    test('ifelse_ext_text2_test', () {
      final jsonString = getJsonString(
        'test/inkfiles/conditional/ifelse-ext-text2.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      print(story.buildStringOfHierarchy());

      final text = <String>[];
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('This is text 2.'));
      expect(story.currentChoices.length, equals(1));
      story.chooseChoiceIndex(0);

      nextAll(story, text);
      expect(text.length, equals(2));
      expect(text[1], equals('This is the end.'));
    });

    test('ifelse_ext_text3_test', () {
      final jsonString = getJsonString(
        'test/inkfiles/conditional/ifelse-ext-text3.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      print(story.buildStringOfHierarchy());

      final text = <String>[];
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('This is text 3.'));
      expect(story.currentChoices.length, equals(1));
      story.chooseChoiceIndex(0);

      nextAll(story, text);
      expect(text.length, equals(2));
      expect(text[1], equals('This is the end.'));
    });

    test('cond_text1_test', () {
      final jsonString = getJsonString(
        'test/inkfiles/conditional/condtext.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      print(story.buildStringOfHierarchy());
      final text = <String>[];

      nextAll(story, text);
      story.chooseChoiceIndex(0);
      text.clear();
      nextAll(story, text);

      expect(text.length, equals(3));
      expect(
        text[1],
        equals(
          'I stared at Monsieur Fogg. "But surely you are not serious?" I demanded.',
        ),
      );
    });

    test('cond_text2_test', () {
      final jsonString = getJsonString(
        'test/inkfiles/conditional/condtext.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      print(story.buildStringOfHierarchy());
      final text = <String>[];

      nextAll(story, text);
      story.chooseChoiceIndex(1);
      text.clear();
      nextAll(story, text);

      expect(text.length, equals(2));
      expect(
        text[0],
        equals(
          'I stared at Monsieur Fogg. "But there must be a reason for this trip," I observed.',
        ),
      );
    });

    test('cond_opt1_test', () {
      final jsonString = getJsonString(
        'test/inkfiles/conditional/condopt.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      print(story.buildStringOfHierarchy());
      final text = <String>[];

      nextAll(story, text);
      story.chooseChoiceIndex(0);
      text.clear();
      nextAll(story, text);

      expect(story.currentChoices.length, equals(1));
    });

    test('cond_opt2_test', () {
      final jsonString = getJsonString(
        'test/inkfiles/conditional/condopt.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      print(story.buildStringOfHierarchy());
      final text = <String>[];

      nextAll(story, text);
      story.chooseChoiceIndex(1);
      text.clear();
      nextAll(story, text);

      expect(story.currentChoices.length, equals(2));
    });

    test('stopping_test', () {
      final jsonString = getJsonString(
        'test/inkfiles/conditional/stopping.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      print(story.buildStringOfHierarchy());
      final text = <String>[];

      nextAll(story, text);
      expect(text.length, equals(1));
      expect(text[0], equals('I entered the casino.'));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(1));
      expect(text[0], equals('I entered the casino again.'));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(1));
      expect(text[0], equals('Once more, I went inside.'));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(1));
      expect(text[0], equals('Once more, I went inside.'));
      story.chooseChoiceIndex(0);
    });

    test('cycle_test', () {
      final jsonString = getJsonString(
        'test/inkfiles/conditional/cycle.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      print(story.buildStringOfHierarchy());
      final text = <String>[];

      nextAll(story, text);
      expect(text.length, equals(1));
      expect(text[0], equals('I held my breath.'));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(1));
      expect(text[0], equals('I waited impatiently.'));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(1));
      expect(text[0], equals('I paused.'));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(1));
      expect(text[0], equals('I held my breath.'));
      story.chooseChoiceIndex(0);
    });

    test('once_test', () {
      final jsonString = getJsonString(
        'test/inkfiles/conditional/once.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      print(story.buildStringOfHierarchy());
      final text = <String>[];

      nextAll(story, text);
      expect(text.length, equals(1));
      expect(text[0], equals('Would my luck hold?'));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(1));
      expect(text[0], equals('Could I win the hand?'));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(0));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(0));
    });

    test('shuffle_test', () {
      final jsonString = getJsonString(
        'test/inkfiles/conditional/shuffle.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      print(story.buildStringOfHierarchy());
      final text = <String>[];

      nextAll(story, text);
      expect(text.length, equals(1));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(1));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(1));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(1));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(1));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(1));

      // No check of the result, as that is random
    });

    test('shuffle_stopping', () {
      final jsonString = getJsonString(
        'test/inkfiles/conditional/shuffle_stopping.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      print(story.buildStringOfHierarchy());
      final text = <String>[];

      nextAll(story, text);
      expect(text.length, equals(1));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(1));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(1));
      expect(text[0], equals('final'));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(1));
      expect(text[0], equals('final'));

      // No check of the result, as that is random
    });

    test('shuffle_once', () {
      final jsonString = getJsonString(
        'test/inkfiles/conditional/shuffle_once.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      print(story.buildStringOfHierarchy());
      final text = <String>[];

      nextAll(story, text);
      expect(text.length, equals(1));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(1));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(0));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(0));

      // No check of the result, as that is random
    });

    test('multiline_test', () {
      final jsonString = getJsonString(
        'test/inkfiles/conditional/multiline.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      print(story.buildStringOfHierarchy());
      final text = <String>[];

      nextAll(story, text);
      expect(text.length, equals(1));
      expect(text[0], equals('At the table, I drew a card. Ace of Hearts.'));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(2));
      expect(text[0], equals('I drew a card. 2 of Diamonds.'));
      expect(text[1], equals('"Should I hit you again," the croupier asks.'));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(2));
      expect(text[0], equals('I drew a card. King of Spades.'));
      expect(text[1], equals('"You lose," he crowed.'));
    });

    test('multiline_divert_test', () {
      final jsonString = getJsonString(
        'test/inkfiles/conditional/multiline-divert.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      print(story.buildStringOfHierarchy());
      final text = <String>[];

      nextAll(story, text);
      expect(text.length, equals(1));
      expect(text[0], equals('At the table, I drew a card. Ace of Hearts.'));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(2));
      expect(text[0], equals('I drew a card. 2 of Diamonds.'));
      expect(text[1], equals('"Should I hit you again," the croupier asks.'));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(2));
      expect(text[0], equals('I drew a card. King of Spades.'));
      expect(text[1], equals('"You lose," he crowed.'));
    });

    test('multiline_choice_test', () {
      final jsonString = getJsonString(
        'test/inkfiles/conditional/multiline-choice.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      print(story.buildStringOfHierarchy());
      final text = <String>[];

      nextAll(story, text);
      expect(text.length, equals(1));
      expect(text[0], equals('At the table, I drew a card. Ace of Hearts.'));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(story.currentChoices.length, equals(2));
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);
      expect(text.length, equals(1));
      expect(text[0], equals('I left the table.'));
    });
  });
}
