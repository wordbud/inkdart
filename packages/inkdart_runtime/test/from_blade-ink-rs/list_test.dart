import 'package:test/test.dart';
import 'package:inkdart_runtime/inkdart_runtime.dart';
import 'common/test_convenience_methods.dart';

void main() {
  group('List Tests', () {
    test('list_basic_operations_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/lists/basic-operations.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      expect(
        story.continueMaximally(),
        equals('b, d\na, b, c, e\nb, c\nfalse\ntrue\ntrue\n'),
      );
    });

    test('list_mixed_items_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/lists/list-mixed-items.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      expect(story.continueMaximally(), equals('a, y, c\n'));
    });

    test('more_list_operations_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/lists/more-list-operations.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      expect(story.continueMaximally(), equals('1\nl\nn\nl, m\nn\n'));
    });

    test('empty_list_origin_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/lists/empty-list-origin.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      expect(story.continueMaximally(), equals('a, b\n'));
    });

    test('list_save_load_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/lists/list-save-load.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      expect(story.continueMaximally(), equals('a, x, c\n'));

      final savedState = story.state.toJson();

      final story2 = RuntimeStory.fromJson(jsonString);

      story2.state.loadJson(savedState);

      story2.choosePathString('elsewhere');

      expect(story2.continueMaximally(), equals('z\n'));
    });

    test('empty_list_origin_after_assinment_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/lists/empty-list-origin-after-assignment.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      expect(story.continueMaximally(), equals('a, b, c\n'));
    });

    test('list_range_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/lists/list-range.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      expect(
        story.continueMaximally(),
        equals(
          'Pound, Pizza, Euro, Pasta, Dollar, Curry, Paella\n'
          'Euro, Pasta, Dollar, Curry\n'
          'Two, Three, Four, Five, Six\n'
          'Pizza, Pasta\n',
        ),
      );
    });

    test('list_bug_adding_element_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/lists/bug-adding-element.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      expect(story.continueMaximally(), equals(''));

      story.chooseChoiceIndex(0);
      expect(story.continueMaximally(), equals('a\n'));

      story.chooseChoiceIndex(1);
      expect(story.continueMaximally(), equals('OK\n'));
    });

    test('more_list_operations2_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/lists/more-list-operations2.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      expect(
        story.continueMaximally(),
        equals(
          'a1, b1, c1\na1\na1, b2\ncount:2\nmax:c2\nmin:a1\ntrue\ntrue\nfalse\n'
          'empty\na2\na2, b2, c2\nrange:a1, b2\na1\nsubtract:a1, c1\n'
          'random:b2\nlistinc:b1\n', // in rust test it was c2
        ),
      );
    });

    test('list_all_bug_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/lists/list-all.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      expect(story.continueMaximally(), equals('A, B\n'));
    });

    test('list_comparison_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/lists/list-comparison.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      expect(
        story.continueMaximally(),
        equals(
          'Hey, my name is Philippe. What about yours?\n'
          'I am Andre and I need my rheumatism pills!\n'
          'Would you like me, Philippe, to get some more for you?\n',
        ),
      );
    });
  });
}
