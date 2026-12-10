import 'package:test/test.dart';
import 'package:inkdart_runtime/inkdart_runtime.dart';
import 'common/test_convenience_methods.dart';

void main() {
  group('Tag Tests', () {
    test('tags_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/tags/tags.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      final globalTags = story.globalTags;
      expect(globalTags.length, equals(2));
      expect(globalTags[0], equals('author: Joe'));
      expect(globalTags[1], equals('title: My Great Story'));

      expect(story.continue_(), equals('This is the content\n'));

      final currentTags = story.currentTags;
      expect(currentTags.length, equals(2));
      expect(currentTags[0], equals('author: Joe'));
      expect(currentTags[1], equals('title: My Great Story'));

      final knotTags = story.tagsForContentAtPath('knot');
      expect(knotTags.length, equals(1));
      expect(knotTags[0], equals('knot tag'));

      final stitchTags = story.tagsForContentAtPath('knot.stitch');
      expect(stitchTags.length, equals(1));
      expect(stitchTags[0], equals('stitch tag'));

      story.choosePathString('knot');
      expect(story.continue_(), equals('Knot content\n'));
      final currentTags2 = story.currentTags;
      expect(currentTags2.length, equals(1));
      expect(currentTags2[0], equals('knot tag'));

      expect(story.continue_(), equals(''));
      final currentTags3 = story.currentTags;
      expect(currentTags3[0], equals('end of knot tag'));
    });

    test('tags_in_seq_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/tags/tagsInSeq.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      expect(story.continue_(), equals('A red sequence.\n'));
      final currentTags = story.currentTags;
      expect(currentTags.length, equals(1));
      expect(currentTags[0], equals('red'));

      expect(story.continue_(), equals('A white sequence.\n'));
      final currentTags2 = story.currentTags;
      expect(currentTags2.length, equals(1));
      expect(currentTags2[0], equals('white'));
    });

    test('tags_in_choice_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/tags/tagsInChoice.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      story.continue_();
      final currentTags = story.currentTags;
      expect(currentTags.length, equals(0));
      expect(story.currentChoices.length, equals(1));
      expect(story.currentChoices[0].tags?.length, equals(2));
      expect(story.currentChoices[0].tags?[0], equals('one'));
      expect(story.currentChoices[0].tags?[1], equals('two'));

      story.chooseChoiceIndex(0);

      expect(story.continue_(), equals('one three'));
      final currentTags2 = story.currentTags;
      expect(currentTags2.length, equals(2));
      expect(currentTags2[0], equals('one'));
      expect(currentTags2[1], equals('three'));
    });

    test('tags_in_choice_dynamic_content_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/tags/tagsInChoiceDynamic.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      story.continue_(); // Advance once
      final currentTags = story.currentTags;
      expect(currentTags.length, equals(0));

      final choices = story.currentChoices;
      expect(choices.length, equals(3));

      expect(choices[0].tags?.length, equals(1));
      expect(choices[0].tags?[0], equals('tag Name'));

      expect(choices[1].tags?.length, equals(1));
      expect(choices[1].tags?[0], equals('tag 1 Name 2 3 4'));

      expect(choices[2].tags?.length, equals(1));
      expect(choices[2].tags?[0], equals('Name tag 1 2 3 4'));
    });

    test('tags_dynamic_content_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/tags/tagsDynamicContent.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      expect(story.continue_(), equals('tag\n'));
      final currentTags = story.currentTags;
      expect(currentTags.length, equals(1));
      expect(currentTags[0], equals('pic8red.jpg'));
    });
  });
}
