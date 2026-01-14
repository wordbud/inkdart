import 'package:test/test.dart';
import '../common/test_utils.dart';

void main() {
  group('Threads', () {
    late TestContext context;

    void compileStory({
      required String name,
      bool countAllVisits = false,
      bool testingErrors = false,
    }) {
      context = makeDefaultTestContext(
        name,
        'threads',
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
        'misc/compiler',
        countAllVisits: countAllVisits,
        testingErrors: true,
      );
    }

    tearDown(() {
      context = TestContext();
    });

    // TestMultiThread
    test('tests multi threads', () {
      compileStory(name: 'multi_thread');

      expect(
        context.story!.continueMaximally(),
        equals('This is place 1.\nThis is place 2.\n'),
      );

      context.story!.chooseChoiceIndex(0);
      expect(
        context.story!.continueMaximally(),
        equals('choice in place 1\nThe end\n'),
      );
    });

    // TestThreadDone
    test('tests thread done', () {
      compileStory(name: 'thread_done');

      expect(
        context.story!.continueMaximally(),
        equals(
          'This is a thread example\nHello.\nThe example is now complete.\n',
        ),
      );
    });

    // TestThreadInLogic
    test('tests thread in logic', () {
      compileStory(name: 'thread_in_logic');

      expect(context.story!.continue_(), equals('Content\n'));
    });

    // TestTopFlowTerminatorShouldntKillThreadChoices
    test('tests top flow terminator should not kill thread choices', () {
      compileStory(name: 'top_flow_terminator_should_not_kill_thread_choices');

      expect(context.story!.continue_(), equals('Limes\n'));
      expect(context.story!.currentChoices.length, equals(1));
    });

    // TestEmptyThreadError
    test('tests empty thread error', () {
      compileStoryWithoutRuntime(name: 'empty_thread_error');

      expect(
        context.errorMessages.any(
          (msg) => msg.contains('Expected target for new thread'),
        ),
        isTrue,
      );
    });
  });
}
