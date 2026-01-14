import 'package:test/test.dart';
import '../common/test_utils.dart';

void main() {
  group('Strings', () {
    late TestContext context;

    void compileStory({
      required String name,
      bool countAllVisits = false,
      bool testingErrors = false,
    }) {
      context = makeDefaultTestContext(
        name,
        'strings',
        countAllVisits: countAllVisits,
        testingErrors: testingErrors,
      );
    }

    tearDown(() {
      context = TestContext();
    });

    // TestStringConstants
    test('tests string constants', () {
      compileStory(name: 'string_constants');

      expect(context.story!.continue_(), equals('hi\n'));
    });

    // TestStringContains
    test('tests string contains', () {
      compileStory(name: 'string_contains');

      expect(
        context.story!.continueMaximally(),
        equals('true\nfalse\ntrue\ntrue\n'),
      );
    });

    // TestStringTypeCoersion (sic – don't fix the typo)
    test('tests string type coercion', () {
      compileStory(name: 'string_type_coercion');

      expect(context.story!.continueMaximally(), equals('same\ndifferent\n'));
    });

    // TestStringsInChoices
    test('tests string in choices', () {
      compileStory(name: 'strings_in_choices');

      context.story!.continueMaximally();

      expect(context.story!.currentChoices.length, equals(1));
      expect(
        context.story!.currentChoices[0].text,
        equals('test1 "test2 test3"'),
      );

      context.story!.chooseChoiceIndex(0);
      expect(context.story!.continue_(), equals('test1 test4\n'));
    });
  });
}
