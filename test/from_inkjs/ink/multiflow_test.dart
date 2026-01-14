import 'package:test/test.dart';
import '../common/test_utils.dart';

void main() {
  group('Multiflow', () {
    late TestContext context;

    void compileStory({
      required String name,
      bool countAllVisits = false,
      bool testingErrors = false,
    }) {
      context = makeDefaultTestContext(
        name,
        'multiflow',
        countAllVisits: countAllVisits,
        testingErrors: testingErrors,
      );
    }

    tearDown(() {
      context = TestContext();
    });

    // TestMultiFlowBasics
    test('tests multi flow basics', () {
      compileStory(name: 'multi_flow_basics');

      context.story!.switchFlow('First');
      context.story!.choosePathString('knot1');
      expect(context.story!.continue_(), equals('knot 1 line 1\n'));

      context.story!.switchFlow('Second');
      context.story!.choosePathString('knot2');
      expect(context.story!.continue_(), equals('knot 2 line 1\n'));

      context.story!.switchFlow('First');
      expect(context.story!.continue_(), equals('knot 1 line 2\n'));

      context.story!.switchFlow('Second');
      expect(context.story!.continue_(), equals('knot 2 line 2\n'));
    });

    // TestMultiFlowSaveLoadThreads
    test('tests multi flow save load threads', () {
      compileStory(name: 'multi_flow_save_load_threads');

      expect(context.story!.continue_(), equals('Default line 1\n'));

      context.story!.switchFlow('Blue Flow');
      context.story!.choosePathString('blue');
      expect(context.story!.continue_(), equals('Hello I\'m blue\n'));

      context.story!.switchFlow('Red Flow');
      context.story!.choosePathString('red');
      expect(context.story!.continue_(), equals('Hello I\'m red\n'));

      context.story!.switchFlow('Blue Flow');
      expect(context.story!.currentText, equals('Hello I\'m blue\n'));
      expect(
        context.story!.currentChoices[0].text,
        equals('Thread 1 blue choice'),
      );

      context.story!.switchFlow('Red Flow');
      expect(context.story!.currentText, equals('Hello I\'m red\n'));
      expect(
        context.story!.currentChoices[0].text,
        equals('Thread 1 red choice'),
      );

      final saved = context.story!.state.toJson();

      context.story!.chooseChoiceIndex(0);
      expect(
        context.story!.continueMaximally(),
        equals('Thread 1 red choice\nAfter thread 1 choice (red)\n'),
      );
      context.story!.resetState();

      context.story!.state.loadJson(saved);

      context.story!.chooseChoiceIndex(1);
      expect(
        context.story!.continueMaximally(),
        equals('Thread 2 red choice\nAfter thread 2 choice (red)\n'),
      );

      context.story!.state.loadJson(saved);
      context.story!.switchFlow('Blue Flow');
      context.story!.chooseChoiceIndex(0);
      expect(
        context.story!.continueMaximally(),
        equals('Thread 1 blue choice\nAfter thread 1 choice (blue)\n'),
      );

      context.story!.state.loadJson(saved);
      context.story!.switchFlow('Blue Flow');
      context.story!.chooseChoiceIndex(1);
      expect(
        context.story!.continueMaximally(),
        equals('Thread 2 blue choice\nAfter thread 2 choice (blue)\n'),
      );

      context.story!.removeFlow('Blue Flow');
      expect(context.story!.continue_(), equals('Default line 2\n'));
    });
  });
}
