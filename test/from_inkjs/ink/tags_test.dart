import 'package:test/test.dart';
import '../common/test_utils.dart';

void main() {
  group('Tags', () {
    late TestContext context;

    void compileStory({
      required String name,
      bool countAllVisits = false,
      bool testingErrors = false,
    }) {
      context = makeDefaultTestContext(
        name,
        'tags',
        countAllVisits: countAllVisits,
        testingErrors: testingErrors,
      );
    }

    tearDown(() {
      context = TestContext();
    });

    // TestTags
    test('tests string constants', () {
      compileStory(name: 'tags');

      final globalTags = ['author: Joe', 'title: My Great Story'];
      final knotTags = ['knot tag'];
      final knotTagsWhenContinuedTwiceTags = ['end of knot tag'];
      final stitchTags = ['stitch tag'];

      expect(context.story!.globalTags, equals(globalTags));
      expect(context.story!.continue_(), equals('This is the content\n'));
      expect(context.story!.currentTags, equals(globalTags));

      expect(context.story!.tagsForContentAtPath('knot'), equals(knotTags));
      expect(
        context.story!.tagsForContentAtPath('knot.stitch'),
        equals(stitchTags),
      );

      context.story!.choosePathString('knot');
      expect(context.story!.continue_(), equals('Knot content\n'));
      expect(context.story!.currentTags, equals(knotTags));
      expect(context.story!.continue_(), equals(''));
      expect(
        context.story!.currentTags,
        equals(knotTagsWhenContinuedTwiceTags),
      );
    });

    //TestTagsInSeq
    test('tests tags in a sequence', () {
      compileStory(name: 'tags_in_seq');

      expect(context.story!.continue_(), equals('A red sequence.\n'));
      expect(context.story!.currentTags, equals(['red']));

      expect(context.story!.continue_(), equals('A white sequence.\n'));
      expect(context.story!.currentTags, equals(['white']));
    });

    //TestTagsDynamicContent
    test('tests dynamic content in tags', () {
      compileStory(name: 'tags_dynamic_content');

      expect(context.story!.continue_(), equals('tag\n'));
      expect(context.story!.currentTags, equals(['pic8red.jpg']));
    });
  });
}
