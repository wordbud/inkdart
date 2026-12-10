import 'package:test/test.dart';
import 'package:inkdart_runtime/inkdart_runtime.dart';
import 'common/test_convenience_methods.dart';

void main() {
  group('Misc Tests', () {
    test('operations_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/misc/operations.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      expect(
        story.continueMaximally(),
        equals('neg:-3\nmod:1\npow:27\nfloor:3\nceiling:4\nint:3\nfloat:1\n'),
      );
    });

    test('read_counts_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/misc/read-counts.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      expect(
        story.continueMaximally(),
        equals('Count start: 0 0 0\n1\n2\n3\nCount end: 3 3 3\n'),
      );
    });

    test('turns_since_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/misc/turns-since.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      expect(story.continueMaximally(), equals('0\n0\n'));
      story.chooseChoiceIndex(0);
      expect(story.continueMaximally(), equals('1\n'));
    });

    /**
     * Issue: https://github.com/bladecoder/blade-ink/issues/15
     */
    test('issue15_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/misc/issue15.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      expect(story.continue_(), equals('This is a test\n'));

      while (story.canContinue) {
        final line = story.continue_();

        if (line.startsWith('SET_X:')) {
          story.state.variablesState['x'] = 100;
        } else {
          expect(line, equals('X is set\n'));
        }
      }
    });

    test('newlines_with_string_eval_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/misc/newlines_with_string_eval.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      expect(story.continueMaximally(), equals('A\nB\nA\n3\nB\n'));
    });

    test('i18n', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/misc/i18n.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      expect(story.continue_(), equals('áéíóú ñ\n'));
      expect(story.continue_(), equals('你好\n'));
      final currentTags = story.currentTags;
      expect(currentTags.length, equals(1));
      expect(currentTags[0], equals('áé'));
      expect(story.continue_(), equals('你好世界\n'));
    });
  });
}
