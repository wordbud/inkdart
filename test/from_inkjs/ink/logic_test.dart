import 'package:test/test.dart';
import '../common/test_utils.dart';

void main() {
  group('Logic', () {
    late TestContext context;

    void compileStory({
      required String name,
      bool countAllVisits = false,
      bool testingErrors = false,
    }) {
      context = makeDefaultTestContext(
        name,
        'logic',
        countAllVisits: countAllVisits,
        testingErrors: testingErrors,
      );
    }

    tearDown(() {
      context = TestContext();
    });

    // TestLogicLinesWithNewlines
    test('tests logic lines with newlines', () {
      compileStory(name: 'logic_lines_with_newlines');

      expect(
        context.story!.continueMaximally(),
        equals('text1\ntext 2\ntext1\ntext 2\n'),
      );
    });

    // TestMultilineLogicWithGlue
    test('tests multiline logic with glue', () {
      compileStory(name: 'multiline_logic_with_glue');

      expect(context.story!.continueMaximally(), equals('a b\na b\n'));
    });

    // TestNestedPassByReference
    test('tests nested pass by reference', () {
      compileStory(name: 'nested_pass_by_reference');

      expect(context.story!.continueMaximally(), equals('5\n625\n'));
    });

    // TestPrintNum
    test('tests print num', () {
      compileStory(name: 'print_num');

      expect(
        context.story!.continueMaximally(),
        equals(
          '. four .\n. fifteen .\n. thirty-seven .\n. one hundred and one .\n. two hundred and twenty-two .\n. one thousand two hundred and thirty-four .\n',
        ),
      );
    });
  });
}
