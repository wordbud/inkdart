import 'package:test/test.dart';
import '../common/test_utils.dart';

void main() {
  group('Lists', () {
    late TestContext context;

    void compileStory({
      required String name,
      bool countAllVisits = false,
      bool testingErrors = false,
    }) {
      context = makeDefaultTestContext(
        name,
        'lists',
        countAllVisits: countAllVisits,
        testingErrors: testingErrors,
      );
    }

    tearDown(() {
      context = TestContext();
    });

    // TestEmptyListOrigin
    test('tests empty list origin', () {
      compileStory(name: 'empty_list_origin');

      expect(context.story!.continue_(), equals('a, b\n'));
    });

    // TestEmptyListOriginAfterAssignment
    test('tests empty list origin', () {
      compileStory(name: 'empty_list_origin_after_assignment');

      expect(context.story!.continueMaximally(), equals('a, b, c\n'));
    });

    // TestListBasicOperations
    test('tests list basic operations', () {
      compileStory(name: 'list_basic_operations');

      expect(
        context.story!.continueMaximally(),
        equals('b, d\na, b, c, e\nb, c\nfalse\ntrue\ntrue\n'),
      );
    });

    // TestListMixedItems
    test('tests list mixed items', () {
      compileStory(name: 'list_mixed_items');

      expect(context.story!.continueMaximally(), equals('a, y, c\n'));
    });

    // TestListRandom
    test('tests list random', () {
      compileStory(name: 'list_random');

      while (context.story!.canContinue) {
        final result = context.story!.continue_();
        expect(result == 'B\n' || result == 'C\n' || result == 'D\n', isTrue);
      }
    });

    // TestListRange
    test('tests list range', () {
      compileStory(name: 'list_range');

      expect(
        context.story!.continueMaximally(),
        equals('''Pound, Pizza, Euro, Pasta, Dollar, Curry, Paella
Euro, Pasta, Dollar, Curry
Two, Three, Four, Five, Six
One, Two, Three
Two, Three, Four
Two, Three, Four, Five
Pizza, Pasta
'''),
      );
    });

    // TestListSaveLoad
    test('tests list save load', () {
      compileStory(name: 'list_save_load');

      expect(context.story!.continueMaximally(), equals('a, x, c\n'));

      final savedState = context.story!.state.toJson();

      compileStory(name: 'list_save_load');
      context.story!.state.loadJson(savedState);

      context.story!.choosePathString('elsewhere');
      expect(context.story!.continueMaximally(), equals('a, x, c, z\n'));
    });

    // TestMoreListOperations
    test('tests more list operations', () {
      compileStory(name: 'more_list_operations');

      expect(context.story!.continueMaximally(), equals('1\nl\nn\nl, m\nn\n'));
    });

    // TestContainsEmptyListAlwaysFalse
    test('tests list doest not contain empty list', () {
      compileStory(name: 'contains_empty_list_always_false');

      expect(
        context.story!.continueMaximally(),
        equals('false\nfalse\nfalse\n'),
      );
    });
  });
}
