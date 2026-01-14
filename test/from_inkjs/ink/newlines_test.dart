import 'package:test/test.dart';
import '../common/test_utils.dart';

void main() {
  group('Newlines', () {
    late TestContext context;

    void compileStory({
      required String name,
      bool countAllVisits = false,
      bool testingErrors = false,
    }) {
      context = makeDefaultTestContext(
        name,
        'newlines',
        countAllVisits: countAllVisits,
        testingErrors: testingErrors,
      );
    }

    tearDown(() {
      context = TestContext();
    });

    // TestNewlineAtStartOfMultilineConditional
    test('tests newline at start of multiline conditional', () {
      compileStory(name: 'newline_at_start_of_multiline_conditional');

      expect(context.story!.continueMaximally(), equals('X\nx\n'));
    });

    // TestNewlineConsistency
    test('tests newline consistency', () {
      compileStory(name: 'newline_consistency_1');
      expect(context.story!.continueMaximally(), equals('hello world\n'));

      compileStory(name: 'newline_consistency_2');
      context.story!.continue_();
      context.story!.chooseChoiceIndex(0);
      expect(context.story!.continueMaximally(), equals('hello world\n'));

      compileStory(name: 'newline_consistency_3');
      context.story!.continue_();
      context.story!.chooseChoiceIndex(0);
      expect(context.story!.continueMaximally(), equals('hello\nworld\n'));
    });

    // TestNewlinesTrimmingWithFuncExternalFallback
    test('tests newlines trimming with func external fallback', () {
      compileStory(name: 'newlines_trimming_with_func_external_fallback');
      context.story!.allowExternalFunctionFallbacks = true;

      expect(
        context.story!.continueMaximally(),
        equals('Phrase 1\nPhrase 2\n'),
      );
    });

    // TestNewlinesWithStringEval
    test('tests newlines trimming with string eval', () {
      compileStory(name: 'newlines_with_string_eval');

      expect(context.story!.continueMaximally(), equals('A\nB\nA\n3\nB\n'));
    });
  });
}
