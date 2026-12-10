import 'package:test/test.dart';
import 'package:inkdart_runtime/inkdart_runtime.dart';
import 'common/test_convenience_methods.dart';

void main() {
  group('Multi Flow Tests', () {
    test('basics_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/runtime/multiflow-basics.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      story.switchFlow('First');
      story.choosePathString('knot1');
      expect(story.continue_(), equals('knot 1 line 1\n'));

      story.switchFlow('Second');
      story.choosePathString('knot2');
      expect(story.continue_(), equals('knot 2 line 1\n'));

      story.switchFlow('First');
      expect(story.continue_(), equals('knot 1 line 2\n'));

      story.switchFlow('Second');
      expect(story.continue_(), equals('knot 2 line 2\n'));
    });

    test('multiflow_save_load_threads', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/runtime/multiflow-saveloadthreads.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      // Default flow
      expect(story.continue_(), equals('Default line 1\n'));

      story.switchFlow('Blue Flow');
      story.choosePathString('blue');
      expect(story.continue_(), equals('Hello I\'m blue\n'));

      story.switchFlow('Red Flow');
      story.choosePathString('red');
      expect(story.continue_(), equals('Hello I\'m red\n'));

      // Test existing state remains after switch (blue)
      story.switchFlow('Blue Flow');
      expect(story.currentText, equals('Hello I\'m blue\n'));
      expect(story.currentChoices[0].text, equals('Thread 1 blue choice'));

      // Test existing state remains after switch (red)
      story.switchFlow('Red Flow');
      expect(story.currentText, equals('Hello I\'m red\n'));
      expect(story.currentChoices[0].text, equals('Thread 1 red choice'));

      // Save/load test
      final saved = story.state.toJson();

      // Test choice before reloading state before resetting
      story.chooseChoiceIndex(0);
      expect(
        story.continueMaximally(),
        equals('Thread 1 red choice\nAfter thread 1 choice (red)\n'),
      );
      final story2 = RuntimeStory.fromJson(jsonString);

      // Load to pre-choice: still red, choose second choice
      story2.state.loadJson(saved);

      story2.chooseChoiceIndex(1);
      expect(
        story2.continueMaximally(),
        equals('Thread 2 red choice\nAfter thread 2 choice (red)\n'),
      );

      // Load: switch to blue, choose 1
      final story3 = RuntimeStory.fromJson(jsonString);
      story3.state.loadJson(saved);
      story3.switchFlow('Blue Flow');
      story3.chooseChoiceIndex(0);
      expect(
        story3.continueMaximally(),
        equals('Thread 1 blue choice\nAfter thread 1 choice (blue)\n'),
      );

      // Load: switch to blue, choose 2
      final story4 = RuntimeStory.fromJson(jsonString);
      story4.state.loadJson(saved);
      story4.switchFlow('Blue Flow');
      story4.chooseChoiceIndex(1);
      expect(
        story4.continueMaximally(),
        equals('Thread 2 blue choice\nAfter thread 2 choice (blue)\n'),
      );

      // Remove active blue flow, should revert back to global flow
      story4.removeFlow('Blue Flow');
      expect(story4.continue_(), equals('Default line 2\n'));
    });
  });
}
