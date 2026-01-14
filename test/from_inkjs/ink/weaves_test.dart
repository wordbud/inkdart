import 'package:test/test.dart';
import '../common/test_utils.dart';

void main() {
  group('Weaves', () {
    late TestContext context;

    void compileStory({
      required String name,
      bool countAllVisits = false,
      bool testingErrors = false,
    }) {
      context = makeDefaultTestContext(
        name,
        'weaves',
        countAllVisits: countAllVisits,
        testingErrors: testingErrors,
      );
    }

    tearDown(() {
      context = TestContext();
    });

    // TestConditionalChoiceInWeave
    test('tests conditional choice in weave', () {
      compileStory(name: 'conditional_choice_in_weave');

      expect(
        context.story!.continueMaximally(),
        equals('start\ngather should be seen\n'),
      );
      expect(context.story!.currentChoices.length, equals(1));
      expect(context.story!.currentChoices[0].text, equals('go to a stitch'));

      context.story!.chooseChoiceIndex(0);

      expect(context.story!.continueMaximally(), equals('result\n'));
    });

    // TestConditionalChoiceInWeave2
    test('tests conditional choice in weave 2', () {
      compileStory(name: 'conditional_choice_in_weave_2');

      expect(context.story!.continue_(), equals('first gather\n'));
      expect(context.story!.currentChoices.length, equals(2));

      context.story!.chooseChoiceIndex(0);

      expect(
        context.story!.continueMaximally(),
        equals('the main gather\nbottom gather\n'),
      );
      expect(context.story!.currentChoices.length, equals(0));
    });

    // TestUnbalancedWeaveIndentation
    test('tests unbalanced weave indentation', () {
      compileStory(name: 'unbalanced_weave_indentation');

      context.story!.continueMaximally();

      expect(context.story!.currentChoices.length, equals(1));
      expect(context.story!.currentChoices[0].text, equals('First'));

      context.story!.chooseChoiceIndex(0);
      expect(context.story!.continueMaximally(), equals('First\n'));
      expect(context.story!.currentChoices.length, equals(1));
      expect(context.story!.currentChoices[0].text, equals('Very indented'));

      context.story!.chooseChoiceIndex(0);
      expect(
        context.story!.continueMaximally(),
        equals('Very indented\nEnd\n'),
      );
      expect(context.story!.currentChoices.length, equals(0));
    });

    // TestWeaveGathers
    test('tests weave gathers', () {
      compileStory(name: 'weave_gathers');

      context.story!.continueMaximally();

      expect(context.story!.currentChoices.length, equals(2));
      expect(context.story!.currentChoices[0].text, equals('one'));
      expect(context.story!.currentChoices[1].text, equals('four'));

      context.story!.chooseChoiceIndex(0);
      context.story!.continueMaximally();

      expect(context.story!.currentChoices.length, equals(1));
      expect(context.story!.currentChoices[0].text, equals('two'));

      context.story!.chooseChoiceIndex(0);
      expect(context.story!.continueMaximally(), equals('two\nthree\nsix\n'));
    });

    // TestWeaveOptions
    test('tests weave options', () {
      compileStory(name: 'weave_options');

      context.story!.continueMaximally();
      expect(context.story!.currentChoices[0].text, equals('Hello.'));

      context.story!.chooseChoiceIndex(0);
      expect(context.story!.continue_(), equals('Hello, world.\n'));
    });

    // TestWeaveWithinSequence
    test('tests weave within sequence', () {
      compileStory(name: 'weave_within_sequence');

      context.story!.continue_();
      expect(context.story!.currentChoices.length, equals(1));

      context.story!.chooseChoiceIndex(0);
      expect(context.story!.continueMaximally(), equals('choice\nnextline\n'));
    });

    // TestWeavePointNamingCollision
    test('tests weave point naming collision', () {
      compileStory(name: 'weave_point_naming_collision', testingErrors: true);

      expect(
        context.errorMessages.any((msg) => msg.contains('with the same label')),
        isTrue,
      );
    });
  });
}
