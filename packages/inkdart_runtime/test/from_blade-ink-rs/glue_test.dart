import 'package:test/test.dart';
import 'package:inkdart_runtime/inkdart_runtime.dart';
import 'common/test_convenience_methods.dart';

void main() {
  group('Glue Tests', () {
    test('simple_glue_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/glue/simple-glue.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      final text = <String>[];
      nextAll(story, text);
      expect(text.length, equals(1));
      expect(text[0], equals('Some content with glue.'));
    });

    test('glue_with_divert_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/glue/glue-with-divert.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);

      expect(text.length, equals(1));
      expect(
        text[0],
        equals('We hurried home to Savile Row as fast as we could.'),
      );
    });

    test('has_left_right_glue_matching_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/glue/left-right-glue-matching.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);

      expect(text.length, equals(2));
      expect(text[0], equals('A line.'));
      expect(text[1], equals('Another line.'));
    });

    test('bugfix1_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/glue/testbugfix1.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);

      expect(text.length, equals(2));
      expect(text[0], equals('A'));
      expect(text[1], equals('C'));
    });

    test('bugfix2_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/glue/testbugfix2.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);

      expect(text.length, equals(2));
      expect(text[0], equals('A'));
      expect(text[1], equals('X'));
    });
  });
}
