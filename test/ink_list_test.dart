import 'package:test/test.dart';
import 'package:inkdart/src/runtime_engine/ink_list.dart';

void main() {
  group('RuntimeInkList', () {
    // Ports upstream ink commit 593292a (TR-49: "No need to sort list items
    // in ListWithSubRange"). The change made ListWithSubRange iterate the
    // backing map directly instead of taking a sorted snapshot first. These
    // tests guard the functional behaviour of the method so the perf
    // optimisation cannot silently regress correctness.
    group('listWithSubRange', () {
      test('returns empty list when called on empty list', () {
        final list = RuntimeInkList();
        final result = list.listWithSubRange(0, 100);
        expect(result.isEmpty, isTrue);
      });

      test('returns items whose values fall within int bounds (inclusive)', () {
        final list = RuntimeInkList();
        list[RuntimeInkListItem('Numbers', 'one')] = 1;
        list[RuntimeInkListItem('Numbers', 'two')] = 2;
        list[RuntimeInkListItem('Numbers', 'three')] = 3;
        list[RuntimeInkListItem('Numbers', 'four')] = 4;
        list[RuntimeInkListItem('Numbers', 'five')] = 5;

        final result = list.listWithSubRange(2, 4);

        expect(result.length, equals(3));
        expect(
          result.containsKey(RuntimeInkListItem('Numbers', 'two')),
          isTrue,
        );
        expect(
          result.containsKey(RuntimeInkListItem('Numbers', 'three')),
          isTrue,
        );
        expect(
          result.containsKey(RuntimeInkListItem('Numbers', 'four')),
          isTrue,
        );
        expect(
          result.containsKey(RuntimeInkListItem('Numbers', 'one')),
          isFalse,
        );
        expect(
          result.containsKey(RuntimeInkListItem('Numbers', 'five')),
          isFalse,
        );
      });

      test('uses min/max item values when bounds are themselves InkLists', () {
        final list = RuntimeInkList();
        list[RuntimeInkListItem('Numbers', 'one')] = 1;
        list[RuntimeInkListItem('Numbers', 'two')] = 2;
        list[RuntimeInkListItem('Numbers', 'three')] = 3;
        list[RuntimeInkListItem('Numbers', 'four')] = 4;

        final minBound = RuntimeInkList();
        minBound[RuntimeInkListItem('Numbers', 'two')] = 2;
        final maxBound = RuntimeInkList();
        maxBound[RuntimeInkListItem('Numbers', 'three')] = 3;

        final result = list.listWithSubRange(minBound, maxBound);

        expect(result.length, equals(2));
        expect(
          result.containsKey(RuntimeInkListItem('Numbers', 'two')),
          isTrue,
        );
        expect(
          result.containsKey(RuntimeInkListItem('Numbers', 'three')),
          isTrue,
        );
      });

      test('uses extremes of multi-item InkList bounds', () {
        final list = RuntimeInkList();
        list[RuntimeInkListItem('Numbers', 'one')] = 1;
        list[RuntimeInkListItem('Numbers', 'two')] = 2;
        list[RuntimeInkListItem('Numbers', 'three')] = 3;
        list[RuntimeInkListItem('Numbers', 'four')] = 4;
        list[RuntimeInkListItem('Numbers', 'five')] = 5;

        final minBound = RuntimeInkList();
        minBound[RuntimeInkListItem('Numbers', 'four')] = 4;
        minBound[RuntimeInkListItem('Numbers', 'two')] = 2;
        final maxBound = RuntimeInkList();
        maxBound[RuntimeInkListItem('Numbers', 'three')] = 3;
        maxBound[RuntimeInkListItem('Numbers', 'five')] = 5;

        final result = list.listWithSubRange(minBound, maxBound);

        expect(result.length, equals(4));
        for (final name in ['two', 'three', 'four', 'five']) {
          expect(
            result.containsKey(RuntimeInkListItem('Numbers', name)),
            isTrue,
            reason: '$name should be in the sub-range',
          );
        }
      });

      test('tolerates out-of-range bounds without truncating valid items', () {
        final list = RuntimeInkList();
        list[RuntimeInkListItem('Numbers', 'one')] = 1;
        list[RuntimeInkListItem('Numbers', 'two')] = 2;

        final result = list.listWithSubRange(-100, 100);

        expect(result.length, equals(2));
      });

      test('result preserves originNames from the source list', () {
        final list = RuntimeInkList();
        list.setInitialOriginNames(['Numbers']);
        list[RuntimeInkListItem('Numbers', 'one')] = 1;
        list[RuntimeInkListItem('Numbers', 'two')] = 2;

        final result = list.listWithSubRange(1, 1);

        expect(result.originNames, contains('Numbers'));
      });
    });
  });
}
