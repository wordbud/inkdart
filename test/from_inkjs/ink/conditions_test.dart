import 'package:test/test.dart';
import '../common/test_utils.dart';

void main() {
  group('Conditions', () {
    late TestContext context;

    void compileStory({
      required String name,
      bool countAllVisits = false,
      bool testingErrors = false,
    }) {
      context = makeDefaultTestContext(
        name,
        'conditions',
        countAllVisits: countAllVisits,
        testingErrors: testingErrors,
      );
    }

    tearDown(() {
      context = TestContext();
    });

    // TestAllSwitchBranchesFailIsClean
    test('tests all switch branches fail is clean', () {
      compileStory(name: 'all_switch_branches_fail_is_clean');

      context.story!.continue_();
      expect(context.story!.state.evaluationStack.length, equals(0));
    });

    // TestConditionals
    test('tests conditionals', () {
      compileStory(name: 'conditionals');

      expect(
        context.story!.continueMaximally(),
        equals('true\ntrue\ntrue\ntrue\ntrue\ngreat\nright?\n'),
      );
    });

    // TestElseBranches
    test('tests else branches', () {
      compileStory(name: 'else_branches');

      expect(
        context.story!.continueMaximally(),
        equals('other\nother\nother\nother\n'),
      );
    });

    // TestEmptyMultilineConditionalBranch
    test('tests empty multiline conditional branch', () {
      compileStory(name: 'empty_multiline_conditional_branch');

      expect(context.story!.continue_(), equals(''));
    });

    // TestTrivialCondition
    test('tests trivial condition', () {
      compileStory(name: 'trivial_condition');

      context.story!.continue_();
    });
  });
}
