import 'package:test/test.dart';
import '../common/test_utils.dart';

void main() {
  group('Choices', () {
    late TestContext context;

    void compileStory({
      required String name,
      bool countAllVisits = false,
      bool testingErrors = false,
    }) {
      context = makeDefaultTestContext(
        name,
        'choices',
        countAllVisits: countAllVisits,
        testingErrors: testingErrors,
      );
    }

    tearDown(() {
      context = TestContext();
    });

    // TestChoiceCount
    test('tests choice count', () {
      compileStory(name: 'choice_count');
      expect(context.story!.continue_(), equals('2\n'));
    });

    // TestChoiceDivertsToDone
    test('tests choice divert to done', () {
      compileStory(name: 'choice_diverts_to_done');
      context.story!.continue_();

      expect(context.story!.currentChoices.length, equals(1));
      context.story!.chooseChoiceIndex(0);

      expect(context.story!.continue_(), equals('choice'));
    });

    // TestChoiceWithBracketsOnly
    test('tests choice with brackets only', () {
      compileStory(name: 'choice_with_brackets_only');
      context.story!.continue_();

      expect(context.story!.currentChoices.length, equals(1));
      expect(context.story!.currentChoices[0].text, equals('Option'));
      context.story!.chooseChoiceIndex(0);

      expect(context.story!.continue_(), equals('Text\n'));
    });

    // TestChoiceThreadForking
    test('tests choice thread forking', () {
      compileStory(name: 'choice_thread_forking');
      context.story!.continue_();
      final savedState = context.story!.state.toJson();

      compileStory(name: 'choice_thread_forking');
      context.story!.state.loadJson(savedState);

      context.story!.chooseChoiceIndex(0);
      context.story!.continueMaximally();

      expect(context.story!.hasWarning, equals(false));
    });

    // TestConditionalChoices
    test('tests conditional choices', () {
      compileStory(name: 'conditional_choices');
      context.story!.continueMaximally();

      expect(context.story!.currentChoices.length, equals(4));
      expect(context.story!.currentChoices[0].text, equals('one'));
      expect(context.story!.currentChoices[1].text, equals('two'));
      expect(context.story!.currentChoices[2].text, equals('three'));
      expect(context.story!.currentChoices[3].text, equals('four'));
    });

    // TestDefaultChoices
    test('tests default choice', () {
      compileStory(name: 'default_choices');

      expect(context.story!.continue_(), equals(''));
      expect(context.story!.currentChoices.length, equals(2));

      context.story!.chooseChoiceIndex(0);
      expect(context.story!.continue_(), equals('After choice\n'));

      expect(context.story!.currentChoices.length, equals(1));

      context.story!.chooseChoiceIndex(0);
      expect(
        context.story!.continueMaximally(),
        equals('After choice\nThis is default.\n'),
      );
    });

    // TestDefaultSimpleGather
    test('tests default simple gather', () {
      compileStory(name: 'default_simple_gather');

      expect(context.story!.continue_(), equals('x\n'));
    });

    // TestFallbackChoiceOnThread
    test('tests fallback choice on thread', () {
      compileStory(name: 'fallback_choice_on_thread');

      expect(context.story!.continue_(), equals('Should be 1 not 0: 1.\n'));
    });

    // TestGatherChoiceSameLine
    test('tests gather choice same line', () {
      compileStory(name: 'gather_choice_same_line');

      context.story!.continue_();
      expect(context.story!.currentChoices[0].text, equals('hello'));

      context.story!.chooseChoiceIndex(0);
      context.story!.continue_();

      expect(context.story!.currentChoices[0].text, equals('world'));
    });

    // TestHasReadOnChoice
    test('tests has read on choice', () {
      compileStory(name: 'has_read_on_choice');

      context.story!.continueMaximally();
      expect(context.story!.currentChoices.length, equals(1));
      expect(context.story!.currentChoices[0].text, equals('visible choice'));
    });

    // TestLogicInChoices
    test('tests logic in choices', () {
      compileStory(name: 'logic_in_choices');

      context.story!.continueMaximally();
      expect(
        context.story!.currentChoices[0].text,
        equals("'Hello Joe, your name is Joe.'"),
      );
      context.story!.chooseChoiceIndex(0);
      expect(
        context.story!.continueMaximally(),
        equals(
          "'Hello Joe,' I said, knowing full well that his name was Joe.\n",
        ),
      );
    });

    // TestNonTextInChoiceInnerContent
    test('tests non text in choice inner content', () {
      compileStory(name: 'non_text_in_choice_inner_content');

      context.story!.continue_();
      context.story!.chooseChoiceIndex(0);

      expect(
        context.story!.continue_(),
        equals('option text. Conditional bit. Next.\n'),
      );
    });

    // TestOnceOnlyChoicesCanLinkBackToSelf
    test('tests test once only choices can link back to self', () {
      compileStory(name: 'once_only_choices_can_link_back_to_self');

      context.story!.continueMaximally();

      expect(context.story!.currentChoices.length, equals(1));
      expect(context.story!.currentChoices[0].text, equals('First choice'));

      context.story!.chooseChoiceIndex(0);
      context.story!.continueMaximally();

      expect(context.story!.currentChoices.length, equals(1));
      expect(context.story!.currentChoices[0].text, equals('Second choice'));

      context.story!.chooseChoiceIndex(0);
      context.story!.continueMaximally();

      expect(context.story!.hasError, equals(false));
    });

    // TestOnceOnlyChoicesWithOwnContent
    test('tests test once only choices with own content', () {
      compileStory(name: 'once_only_choices_with_own_content');

      context.story!.continueMaximally();

      expect(context.story!.currentChoices.length, equals(3));

      context.story!.chooseChoiceIndex(0);
      context.story!.continueMaximally();

      expect(context.story!.currentChoices.length, equals(2));

      context.story!.chooseChoiceIndex(0);
      context.story!.continueMaximally();

      expect(context.story!.currentChoices.length, equals(1));

      context.story!.chooseChoiceIndex(0);
      context.story!.continueMaximally();

      expect(context.story!.currentChoices.length, equals(0));
    });

    // TestShouldntGatherDueToChoice
    test('tests should not gather due to choice', () {
      compileStory(name: 'should_not_gather_due_to_choice');

      context.story!.continueMaximally();
      context.story!.chooseChoiceIndex(0);

      expect(context.story!.continueMaximally(), equals('opt\ntext\n'));
    });

    // TestStickyChoicesStaySticky
    test('tests sticky choices stay sticky', () {
      compileStory(name: 'sticky_choices_stay_sticky');

      context.story!.continueMaximally();
      expect(context.story!.currentChoices.length, equals(2));

      context.story!.chooseChoiceIndex(0);
      context.story!.continueMaximally();
      expect(context.story!.currentChoices.length, equals(2));
    });

    // TestVariousDefaultChoices
    test('tests various default choices', () {
      compileStory(name: 'various_default_choices');

      expect(context.story!.continueMaximally(), equals('1\n2\n3\n'));
    });

    // TestStateRollbackOverDefaultChoice
    test('tests state rollback over default choice', () {
      compileStory(name: 'state_rollback_over_default_choice');

      expect(context.story!.continue_(), equals('Text.\n'));
      expect(context.story!.continue_(), equals('5\n'));
    });

    // TestNestedChoiceError
    test('tests nested choice error', () {
      compileStory(name: 'nested_choice_error', testingErrors: true);

      expect(
        context.errorMessages.any(
          (msg) => msg.contains('need to explicitly divert'),
        ),
        isTrue,
      );
    });

    // TestEmptyChoice
    test('tests empty choice', () {
      compileStory(name: 'empty_choice', testingErrors: true);

      expect(context.errorMessages.length, equals(0));
      expect(context.warningMessages.length, equals(1));
      expect(
        context.warningMessages.any((msg) => msg.contains('completely empty')),
        isTrue,
      );
    });

    // TestVariousBlankChoiceWarning
    test('tests various blank choice warning', () {
      compileStory(name: 'various_blank_choice_warning', testingErrors: true);

      expect(
        context.warningMessages.any((msg) => msg.contains('Blank choice')),
        isTrue,
      );
    });

    //TestTagsInChoice
    test('tests tags in choice', () {
      compileStory(name: 'tags_in_choice', countAllVisits: true);
      context.story!.continue_();

      expect(context.story!.currentTags.length, equals(0));
      expect(context.story!.currentChoices.length, equals(1));
      expect(context.story!.currentChoices[0].tags, equals(['one', 'two']));

      context.story!.chooseChoiceIndex(0);
      expect(context.story!.continue_(), equals('one three'));
      expect(context.story!.currentTags, equals(['one', 'three']));
    });

    //TestDynanicTagsInChoice
    test('tests tags in choice', () {
      compileStory(name: 'dynamic_tags_in_choice', countAllVisits: true);
      context.story!.continue_();

      expect(context.story!.currentTags.length, equals(0));
      expect(context.story!.currentChoices.length, equals(1));
      expect(context.story!.currentChoices[0].text, equals('choice'));
      expect(context.story!.currentChoices[0].tags, equals(['tag aaabbb']));
    });

    test('tests newline after choice name', () {
      compileStory(name: 'newline_after_choice', countAllVisits: true);
      context.story!.continue_();

      expect(context.story!.currentChoices.length, equals(1));
      expect(
        context.story!.currentChoices[0].text,
        equals(
          "I did have one interesting fact about bricklaying, if you don't mind me spending taking a fair bit of time to lay the groundwork for it.",
        ),
      );
    });

    // TestFallbackChoicesHiddenAfterLoad
    test('tests fallback choices remain hidden after load', () {
      compileStory(name: 'default_choices');
      context.story!.continue_();

      expect(context.story!.currentChoices.length, equals(2));
      expect(context.story!.currentChoices[0].text, equals('Choice 1'));
      expect(context.story!.currentChoices[1].text, equals('Choice 2'));

      final savedState = context.story!.state.toJson();
      context.story!.state.loadJson(savedState);

      expect(context.story!.currentChoices.length, equals(2));
      expect(context.story!.currentChoices[0].text, equals('Choice 1'));
      expect(context.story!.currentChoices[1].text, equals('Choice 2'));
    });
  });
}
