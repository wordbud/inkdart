import 'package:test/test.dart';
import 'package:inkdart_runtime/inkdart_runtime.dart';
import 'common/test_convenience_methods.dart';

void main() {
  group('Basic Text Tests', () {
    test('oneline test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/basictext/oneline.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      expect(story.canContinue, isTrue);
      final line = story.continue_();
      expect(line.trim(), equals('Line.'));
      expect(story.canContinue, isFalse);
    });

    test('twolines test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/basictext/twolines.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      final text = <String>[];

      nextAll(story, text);

      expect(text.length, equals(2));
      expect(text[0], equals('Line.'));
      expect(text[1], equals('Other line.'));
    });
  });
}
