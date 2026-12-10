import 'package:test/test.dart';
import '../common/test_utils.dart';

void main() {
  group('Callstack', () {
    late TestContext context;

    void compileStory({
      required String name,
      bool countAllVisits = false,
      bool testingErrors = false,
    }) {
      context = makeDefaultTestContext(
        name,
        'callstack',
        countAllVisits: countAllVisits,
        testingErrors: testingErrors,
      );
    }

    tearDown(() {
      context = TestContext();
    });

    // TestCallStackEvaluation
    test('tests call stack evaluation', () {
      compileStory(name: 'callstack_evaluation');
      expect(context.story!.continue_(), equals('8\n'));
    });

    // TestCleanCallstackResetOnPathChoice
    test('tests clean callstack reset on path choice', () {
      compileStory(name: 'clean_callstack_reset_on_path_choice');

      expect(context.story!.continue_(), equals('The first line.\n'));

      context.story!.choosePathString('SomewhereElse');

      expect(context.story!.continueMaximally(), equals('somewhere else\n'));
    });
  });
}
