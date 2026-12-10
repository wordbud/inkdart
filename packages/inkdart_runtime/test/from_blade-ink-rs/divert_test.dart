import 'package:test/test.dart';
import 'package:inkdart_runtime/inkdart_runtime.dart';
import 'common/test_convenience_methods.dart';

void main() {
  group('Divert Tests', () {
    test('simple divert test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/divert/simple-divert.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      final text = <String>[];
      nextAll(story, text);

      expect(text.length, equals(2));
      expect(text[0], equals('We arrived into London at 9.45pm exactly.'));
      expect(
        text[1],
        equals('We hurried home to Savile Row as fast as we could.'),
      );
    });

    test('invisible divert test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/divert/invisible-divert.ink.json',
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

    test('divert on choice test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/divert/divert-on-choice.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      final text = <String>[];
      nextAll(story, text);
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('You open the gate, and step out onto the path.'));
    });

    test('complex branching1 test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/divert/complex-branching.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);

      expect(text.length, equals(2));
      expect(text[0], equals('"There is not a moment to lose!" I declared.'));
      expect(
        text[1],
        equals('We hurried home to Savile Row as fast as we could.'),
      );
    });

    test('complex branching2 test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/divert/complex-branching.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      story.chooseChoiceIndex(1);

      text.clear();
      nextAll(story, text);

      expect(text.length, equals(3));
      expect(
        text[0],
        equals('"Monsieur, let us savour this moment!" I declared.'),
      );
      expect(
        text[1],
        equals(
          'My master clouted me firmly around the head and dragged me out of the door.',
        ),
      );
      expect(
        text[2],
        equals(
          'He insisted that we hurried home to Savile Row as fast as we could.',
        ),
      );
    });
  });
}
