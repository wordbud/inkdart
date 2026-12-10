import 'package:test/test.dart';
import '../common/test_utils.dart';

void main() {
  group('Knots', () {
    late TestContext context;

    void compileStory({
      required String name,
      bool countAllVisits = false,
      bool testingErrors = false,
    }) {
      context = makeDefaultTestContext(
        name,
        'knots',
        countAllVisits: countAllVisits,
        testingErrors: testingErrors,
      );
    }

    void compileStoryWithoutRuntime({
      required String name,
      bool countAllVisits = false,
    }) {
      context = makeDefaultTestContext(
        name,
        'knots/compiler',
        countAllVisits: countAllVisits,
        testingErrors: true,
      );
    }

    tearDown(() {
      context = TestContext();
    });

    // TestKnotDotGather
    test('tests knot do not gather', () {
      compileStory(name: 'knot_do_not_gather');

      expect(context.story!.continue_(), equals('g\n'));
    });

    // TestKnotStitchGatherCounts
    test('tests knot stitch gather counts', () {
      compileStory(name: 'knot_stitch_gather_counts');

      expect(
        context.story!.continueMaximally(),
        equals(
          '1 1\n2 2\n3 3\n1 1\n2 1\n3 1\n1 2\n2 2\n3 2\n1 1\n2 1\n3 1\n1 2\n2 2\n3 2\n',
        ),
      );
    });

    // TestKnotThreadInteraction
    test('tests knot thread interaction', () {
      compileStory(name: 'knot_thread_interaction');

      expect(context.story!.continueMaximally(), equals('blah blah\n'));

      expect(context.story!.currentChoices.length, equals(2));
      expect(context.story!.currentChoices[0].text!.contains('option'), isTrue);
      expect(context.story!.currentChoices[1].text!.contains('wigwag'), isTrue);

      context.story!.chooseChoiceIndex(1);

      expect(context.story!.continue_(), equals('wigwag\n'));
      expect(context.story!.continue_(), equals('THE END\n'));
    });

    // TestKnotThreadInteraction2
    test('tests knot thread interaction2', () {
      compileStory(name: 'knot_thread_interaction_2');

      expect(
        context.story!.continueMaximally(),
        equals("I\u2019m in a tunnel\nWhen should this get printed?\n"),
      );

      expect(context.story!.currentChoices.length, equals(1));
      expect(
        context.story!.currentChoices[0].text,
        equals("I\u2019m an option"),
      );

      context.story!.chooseChoiceIndex(0);

      expect(
        context.story!.continueMaximally(),
        equals("I\u2019m an option\nFinishing thread.\n"),
      );
    });

    // TestKnotTerminationSkipsGlobalObjects
    test('tests knot termination skips global objects', () {
      compileStoryWithoutRuntime(name: 'knot_termination_skips_global_objects');

      expect(context.warningMessages.length, equals(0));
    });

    // TestStitchNamingCollision
    test('tests stitch naming collision', () {
      compileStory(name: 'stitch_naming_collision', testingErrors: true);

      expect(
        context.errorMessages.any(
          (msg) => msg.contains('already been used for a var'),
        ),
        isTrue,
      );
    });
  });
}
