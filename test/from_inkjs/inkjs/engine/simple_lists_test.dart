import 'package:test/test.dart';
import '../../common/test_utils.dart';

void main() {
  group('Simple lists', () {
    late TestContext context;

    setUp(() {
      context = makeDefaultTestContext('tests', 'inkjs', countAllVisits: true);
      context.story!.allowExternalFunctionFallbacks = true;
    });

    test('should go through a sequence', () {
      context.story!.choosePathString('simple_lists.sequence');
      expect(context.story!.continue_(), equals('one\n'));

      context.story!.choosePathString('simple_lists.sequence');
      expect(context.story!.continue_(), equals('two\n'));

      context.story!.choosePathString('simple_lists.sequence');
      expect(context.story!.continue_(), equals('three\n'));

      context.story!.choosePathString('simple_lists.sequence');
      expect(context.story!.continue_(), equals('final\n'));

      context.story!.choosePathString('simple_lists.sequence');
      expect(context.story!.continue_(), equals('final\n'));
    });

    test('should go through a cycle', () {
      final results = ['one\n', 'two\n', 'three\n'];

      for (int i = 0; i < 10; ++i) {
        context.story!.choosePathString('simple_lists.cycle');
        expect(context.story!.continue_(), equals(results[i % 3]));
      }
    });

    test('should go through a list once', () {
      context.story!.choosePathString('simple_lists.once');
      expect(context.story!.continue_(), equals('one\n'));

      context.story!.choosePathString('simple_lists.once');
      expect(context.story!.continue_(), equals('two\n'));

      context.story!.choosePathString('simple_lists.once');
      expect(context.story!.continue_(), equals('three\n'));

      context.story!.choosePathString('simple_lists.once');
      expect(context.story!.continue_(), equals(''));
    });

    test('should go through a shuffle', () {
      final results = ['heads\n', 'tails\n'];

      for (int i = 0; i < 40; ++i) {
        context.story!.choosePathString('simple_lists.shuffle');
        expect(results, contains(context.story!.continue_()));
      }
    });

    test('should handle blank elements', () {
      for (int i = 0; i < 3; ++i) {
        context.story!.choosePathString('simple_lists.blanks');
        expect(context.story!.continue_(), equals(''));
      }

      context.story!.choosePathString('simple_lists.blanks');
      expect(context.story!.continue_(), equals('end\n'));
    });
  });
}
