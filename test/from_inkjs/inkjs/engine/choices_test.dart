import 'package:test/test.dart';
import '../../common/test_utils.dart';

void main() {
  group('Choices', () {
    late TestContext context;

    setUp(() {
      context = makeDefaultTestContext('tests', 'inkjs', countAllVisits: true);
      context.story!.allowExternalFunctionFallbacks = true;
    });

    test('should offer a single choice', () {
      context.story!.choosePathString('choices.basic_choice');

      context.story!.continue_();
      expect(context.story!.currentChoices.length, equals(1));
      expect(context.story!.canContinue, isFalse);
    });

    test('should offer multiple choices', () {
      context.story!.choosePathString('choices.multiple_choices');

      context.story!.continue_();
      expect(context.story!.currentChoices.length, equals(3));
      expect(context.story!.canContinue, isFalse);
    });

    test('should select a choice', () {
      context.story!.choosePathString('choices.multiple_choices');

      context.story!.continue_();
      context.story!.chooseChoiceIndex(0);
      expect(context.story!.continue_(), equals('choice 1\n'));
      expect(context.story!.canContinue, isFalse);
    });

    test('should throw when selecting an invalid choice', () {
      context.story!.choosePathString('choices.multiple_choices');

      context.story!.continue_();
      expect(() => context.story!.chooseChoiceIndex(10), throwsA(anything));
    });

    test('should suppress parts of choice text', () {
      context.story!.choosePathString('choices.choice_text');

      context.story!.continue_();
      expect(context.story!.currentChoices.length, equals(1));
      expect(context.story!.canContinue, isFalse);

      expect(
        context.story!.currentChoices[0].text,
        equals('always choice only'),
      );
      context.story!.chooseChoiceIndex(0);
      expect(context.story!.canContinue, isTrue);
      expect(context.story!.continue_(), equals('always output only\n'));
      expect(context.story!.canContinue, isFalse);
    });

    test('should suppress choices after they have been selected', () {
      context.story!.choosePathString('choices.suppression');
      expect(context.story!.canContinue, isTrue);
      context.story!.continue_();

      expect(context.story!.currentChoices.length, equals(2));
      expect(context.story!.currentChoices[0].text, equals('choice 1'));
      expect(context.story!.currentChoices[1].text, equals('choice 2'));

      context.story!.chooseChoiceIndex(1);
      expect(context.story!.continue_(), equals('choice 2\n'));
      expect(context.story!.canContinue, isFalse);

      context.story!.choosePathString('choices.suppression');
      expect(context.story!.canContinue, isTrue);
      context.story!.continue_();

      expect(context.story!.currentChoices.length, equals(1));
      expect(context.story!.currentChoices[0].text, equals('choice 1'));

      context.story!.chooseChoiceIndex(0);
      expect(context.story!.continue_(), equals('choice 1\n'));
      expect(context.story!.canContinue, isFalse);

      context.story!.choosePathString('choices.suppression');
      expect(context.story!.canContinue, isTrue);

      // After both choices have been selected, calling continue_() should throw
      // an exception because there are no choices available and the story
      // runs out of content.
      expect(() => context.story!.continue_(), throwsA(anything));
    });

    test('should select the fallback choice', () {
      context.story!.choosePathString('choices.fallback');
      expect(context.story!.canContinue, isTrue);
      context.story!.continue_();

      expect(context.story!.currentChoices.length, equals(1));
      expect(context.story!.currentChoices[0].text, equals('choice 1'));
      context.story!.chooseChoiceIndex(0);
      context.story!.continue_();

      context.story!.choosePathString('choices.fallback');
      expect(context.story!.canContinue, isTrue);
      context.story!.continue_();

      expect(context.story!.currentChoices.length, equals(0));
      expect(context.story!.canContinue, isFalse);
    });

    test('should keep a sticky choice', () {
      context.story!.choosePathString('choices.sticky');
      expect(context.story!.canContinue, isTrue);
      context.story!.continue_();

      expect(context.story!.currentChoices.length, equals(2));
      expect(context.story!.currentChoices[0].text, equals('disapears'));
      expect(context.story!.currentChoices[1].text, equals('stays'));

      context.story!.chooseChoiceIndex(0);
      context.story!.continue_();

      for (int i = 0; i < 3; ++i) {
        context.story!.choosePathString('choices.sticky');
        expect(context.story!.canContinue, isTrue);
        context.story!.continue_();

        expect(context.story!.currentChoices.length, equals(1));
        expect(context.story!.currentChoices[0].text, equals('stays'));
        context.story!.chooseChoiceIndex(0);
        expect(context.story!.continue_(), equals('stays\n'));
      }
    });

    test('should handle conditional choices', () {
      context.story!.choosePathString('choices.conditional');
      expect(context.story!.canContinue, isTrue);
      context.story!.continue_();

      expect(context.story!.currentChoices.length, equals(3));
      expect(context.story!.currentChoices[0].text, equals('no condition'));
      expect(context.story!.currentChoices[1].text, equals('available'));
      expect(
        context.story!.currentChoices[2].text,
        equals('multi condition available'),
      );
    });
  });
}
