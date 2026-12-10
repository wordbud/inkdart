import 'package:test/test.dart';
import '../common/test_utils.dart';

void main() {
  group('Booleans', () {
    late TestContext context;

    void compileStory({
      required String name,
      bool countAllVisits = false,
      bool testingErrors = false,
    }) {
      context = makeDefaultTestContext(
        name,
        'booleans',
        countAllVisits: countAllVisits,
        testingErrors: testingErrors,
      );
    }

    tearDown(() {
      context = TestContext();
    });

    // TestBools
    test('tests bools', () {
      compileStory(name: 'true');
      expect(context.story!.continue_(), equals('true\n'));

      compileStory(name: 'true_plus_one');
      expect(context.story!.continue_(), equals('2\n'));

      compileStory(name: 'two_plus_true');
      expect(context.story!.continue_(), equals('3\n'));

      compileStory(name: 'false_plus_false');
      expect(context.story!.continue_(), equals('0\n'));

      compileStory(name: 'true_plus_true');
      expect(context.story!.continue_(), equals('2\n'));

      compileStory(name: 'true_equals_one');
      expect(context.story!.continue_(), equals('true\n'));

      compileStory(name: 'not_one');
      expect(context.story!.continue_(), equals('false\n'));

      compileStory(name: 'not_true');
      expect(context.story!.continue_(), equals('false\n'));

      compileStory(name: 'three_greater_than_one');
      expect(context.story!.continue_(), equals('true\n'));

      compileStory(name: 'list_hasnt');
      expect(context.story!.continue_(), equals('true\n'));
    });
  });
}
