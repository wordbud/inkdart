import 'package:test/test.dart';
import 'package:inkdart_runtime/inkdart_runtime.dart';
import 'common/test_convenience_methods.dart';

void main() {
  group('Stitch Tests', () {
    test('auto_stitch_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/stitch/auto-stitch.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('I settled my master.'));
    });

    test('auto_stitch2_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/stitch/auto-stitch.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      story.chooseChoiceIndex(1);
      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('I settled my master.'));
    });

    test('manual_stitch_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/stitch/manual-stitch.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('How shall we travel?'));

      story.chooseChoiceIndex(1);
      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('I put myself in third.'));
    });

    test('manual_stitch2_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/stitch/manual-stitch.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('How shall we travel?'));

      story.chooseChoiceIndex(0);
      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('I settled my master.'));
    });
  });
}
