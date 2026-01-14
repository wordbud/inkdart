import 'package:test/test.dart';
import '../../common/test_utils.dart';

void main() {
  group('Tags', () {
    late TestContext context;

    setUp(() {
      // context = fromJsonTestContext('tests', 'inkjs');
      context = makeDefaultTestContext('tests', 'inkjs', countAllVisits: true);
      context.story!.allowExternalFunctionFallbacks = true;
    });

    test('should find global tags', () {
      final tags = context.story!.globalTags;

      expect(tags.length, equals(1));
      expect(tags[0], equals('global tag'));
    });

    test('should find knot level tags', () {
      final tags = context.story!.tagsForContentAtPath('tags');

      expect(tags.length, equals(1));
      expect(tags[0], equals('knot tag'));
    });

    test('should find line by line tags', () {
      context.story!.choosePathString('tags.line_by_Line');
      context.story!.continue_();

      var tags = context.story!.currentTags;

      expect(tags.length, equals(1));
      expect(tags[0], equals('a tag'));

      context.story!.continue_();
      tags = context.story!.currentTags;

      expect(tags.length, equals(2));
      expect(tags[0], equals('tag1'));
      expect(tags[1], equals('tag2'));

      context.story!.continue_();
      tags = context.story!.currentTags;

      expect(tags.length, equals(2));
      expect(tags[0], equals('tag above'));
      expect(tags[1], equals('tag after'));
    });

    test('should find tags on choice points', () {
      context.story!.choosePathString('tags.choice');
      context.story!.continue_();

      expect(context.story!.currentChoices.length, equals(1));
      expect(context.story!.currentChoices[0].text, equals('a choice'));
      expect(context.story!.currentTags.length, equals(0));

      context.story!.chooseChoiceIndex(0);

      expect(context.story!.continue_(), equals('a choice\n'));
      expect(context.story!.currentTags.length, equals(1));
      expect(context.story!.currentTags[0], equals('a tag'));
    });

    test('should handle tag edge cases', () {
      context.story!.choosePathString('tags.weird');
      context.story!.continue_();

      final tags = context.story!.currentTags;

      expect(tags.length, equals(2));
      expect(tags[0], equals('space around'));
      expect(tags[1], equals('0'));
    });
  });
}
