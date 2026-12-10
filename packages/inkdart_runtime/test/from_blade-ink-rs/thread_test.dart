import 'package:test/test.dart';
import 'package:inkdart_runtime/inkdart_runtime.dart';
import 'common/test_convenience_methods.dart';

void main() {
  group('Thread Tests', () {
    test('thread_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/threads/thread-bug.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      expect(
        story.continueMaximally(),
        equals('Here is some gold. Do you want it?\n'),
      );
      expect(story.currentChoices.length, equals(2));
      expect(story.currentChoices[0].text, equals('No'));
      expect(story.currentChoices[1].text, equals('Yes'));
      story.chooseChoiceIndex(0);

      expect(story.continueMaximally(), equals('No\nTry again!\n'));
      expect(story.currentChoices.length, equals(2));
      expect(story.currentChoices[0].text, equals('No'));
      expect(story.currentChoices[1].text, equals('Yes'));
      story.chooseChoiceIndex(1);

      expect(story.continueMaximally(), equals('Yes\nYou win!\n'));
    });

    test('thread_test_bug', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/threads/thread-bug.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      expect(
        story.continueMaximally(),
        equals('Here is some gold. Do you want it?\n'),
      );
      expect(story.currentChoices.length, equals(2));
      expect(story.currentChoices[0].text, equals('No'));
      expect(story.currentChoices[1].text, equals('Yes'));

      final saveString = story.state.toJson();
      final story2 = RuntimeStory.fromJson(jsonString);
      story2.state.loadJson(saveString);

      story2.chooseChoiceIndex(0);

      expect(story2.continueMaximally(), equals('No\nTry again!\n'));
      expect(story2.currentChoices.length, equals(2));
      expect(story2.currentChoices[0].text, equals('No'));
      expect(story2.currentChoices[1].text, equals('Yes'));
      story2.chooseChoiceIndex(1);

      expect(story2.continueMaximally(), equals('Yes\nYou win!\n'));
    });
  });
}
