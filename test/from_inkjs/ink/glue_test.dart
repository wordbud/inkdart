import 'package:test/test.dart';
import '../common/test_utils.dart';

void main() {
  group('Glue', () {
    late TestContext context;

    void compileStory({
      required String name,
      bool countAllVisits = false,
      bool testingErrors = false,
    }) {
      context = makeDefaultTestContext(
        name,
        'glue',
        countAllVisits: countAllVisits,
        testingErrors: testingErrors,
      );
    }

    tearDown(() {
      context = TestContext();
    });

    // TestImplicitInlineGlue
    test('tests implicit inline glue', () {
      compileStory(name: 'implicit_inline_glue');

      expect(context.story!.continue_(), equals('I have five eggs.\n'));
    });

    // TestImplicitInlineGlueB
    test('tests implicit inline glue b', () {
      compileStory(name: 'implicit_inline_glue_b');

      expect(context.story!.continueMaximally(), equals('A\nX\n'));
    });

    // TestImplicitInlineGlueC
    test('tests implicit inline glue c', () {
      compileStory(name: 'implicit_inline_glue_c');

      expect(context.story!.continueMaximally(), equals('A\nC\n'));
    });

    // TestLeftRightGlueMatching
    test('tests left right glue matching', () {
      compileStory(name: 'left_right_glue_matching');

      expect(
        context.story!.continueMaximally(),
        equals('A line.\nAnother line.\n'),
      );
    });

    // TestSimpleGlue
    test('tests simple glue', () {
      compileStory(name: 'simple_glue');

      expect(context.story!.continue_(), equals('Some content with glue.\n'));
    });
  });
}
