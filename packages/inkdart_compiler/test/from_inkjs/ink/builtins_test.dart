import 'package:test/test.dart';
import '../common/test_utils.dart';

void main() {
  group('Builtins', () {
    late TestContext context;

    void compileStory({
      required String name,
      bool countAllVisits = false,
      bool testingErrors = false,
    }) {
      context = makeDefaultTestContext(
        name,
        'builtins',
        countAllVisits: countAllVisits,
        testingErrors: testingErrors,
      );
    }

    tearDown(() {
      context = TestContext();
    });

    // TestFloorCeilingAndCasts
    test('tests floor, ceiling and casts', () {
      compileStory(name: 'floor_ceiling_and_casts');
      expect(
        context.story!.continueMaximally(),
        equals('1\n1\n2\n0.6666667\n0\n1\n'),
      );
    });

    // TestReadCountAcrossCallstack
    test('tests read count accross callstack', () {
      compileStory(name: 'read_count_across_callstack');
      expect(
        context.story!.continueMaximally(),
        equals('1) Seen first 1 times.\nIn second.\n2) Seen first 1 times.\n'),
      );
    });

    // TestReadCountAcrossThreads
    test('tests read count accross threads', () {
      compileStory(name: 'read_count_across_threads');
      expect(context.story!.continueMaximally(), equals('1\n1\n'));
    });

    // TestReadCountDotSeparatedPath
    test('tests read count dot deperated path', () {
      compileStory(name: 'read_count_dot_separated_path');
      expect(context.story!.continueMaximally(), equals('hi\nhi\nhi\n3\n'));
    });

    // TestReadCountVariableTarget
    test('tests read count variable target', () {
      compileStory(name: 'read_count_variable_target', countAllVisits: true);
      expect(
        context.story!.continueMaximally(),
        equals('Count start: 0 0 0\n1\n2\n3\nCount end: 3 3 3\n'),
      );
    });

    // TestTurnsSinceNested
    test('tests turns since nested', () {
      compileStory(name: 'turns_since_nested');

      expect(context.story!.continueMaximally(), equals('-1 = -1\n'));

      expect(context.story!.currentChoices.length, equals(1));
      context.story!.chooseChoiceIndex(0);
      expect(context.story!.continueMaximally(), equals('stuff\n0 = 0\n'));

      expect(context.story!.currentChoices.length, equals(1));
      context.story!.chooseChoiceIndex(0);
      expect(context.story!.continueMaximally(), equals('more stuff\n1 = 1\n'));
    });

    // TestTurnsSinceWithVariableTarget
    test('tests turns since with variable target', () {
      compileStory(
        name: 'turns_since_with_variable_target',
        countAllVisits: true,
      );

      expect(context.story!.continueMaximally(), equals('0\n0\n'));

      expect(context.story!.currentChoices.length, equals(1));
      context.story!.chooseChoiceIndex(0);
      expect(context.story!.continueMaximally(), equals('1\n'));
    });

    // TestTurnsSince
    test('tests turns since', () {
      compileStory(name: 'turns_since');

      expect(context.story!.continueMaximally(), equals('-1\n0\n'));

      context.story!.chooseChoiceIndex(0);
      expect(context.story!.continueMaximally(), equals('1\n'));

      context.story!.chooseChoiceIndex(0);
      expect(context.story!.continueMaximally(), equals('2\n'));
    });

    // TestTurns
    test('tests turns', () {
      compileStory(name: 'turns');

      for (int i = 0; i < 10; i++) {
        expect(context.story!.continue_(), equals('$i\n'));
        context.story!.chooseChoiceIndex(0);
      }
    });

    // TestVisitCountsWhenChoosing
    test('tests visit counts when choosing', () {
      compileStory(name: 'visit_counts_when_choosing', countAllVisits: true);

      expect(
        context.story!.state.visitCountAtPathString('TestKnot'),
        equals(0),
      );
      expect(
        context.story!.state.visitCountAtPathString('TestKnot2'),
        equals(0),
      );

      context.story!.choosePathString('TestKnot');

      expect(
        context.story!.state.visitCountAtPathString('TestKnot'),
        equals(1),
      );
      expect(
        context.story!.state.visitCountAtPathString('TestKnot2'),
        equals(0),
      );

      context.story!.continue_();

      expect(
        context.story!.state.visitCountAtPathString('TestKnot'),
        equals(1),
      );
      expect(
        context.story!.state.visitCountAtPathString('TestKnot2'),
        equals(0),
      );

      context.story!.chooseChoiceIndex(0);

      expect(
        context.story!.state.visitCountAtPathString('TestKnot'),
        equals(1),
      );
      expect(
        context.story!.state.visitCountAtPathString('TestKnot2'),
        equals(0),
      );

      context.story!.continue_();

      expect(
        context.story!.state.visitCountAtPathString('TestKnot'),
        equals(1),
      );
      expect(
        context.story!.state.visitCountAtPathString('TestKnot2'),
        equals(1),
      );
    });

    // TestVisitCountBugDueToNestedContainers
    test('tests visit count bug due to nested containers', () {
      compileStory(name: 'visit_count_bug_due_to_nested_containers');

      expect(context.story!.continue_(), equals('1\n'));

      context.story!.chooseChoiceIndex(0);
      expect(context.story!.continueMaximally(), equals('choice\n1\n'));
    });
  });
}
