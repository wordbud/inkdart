import 'package:test/test.dart';
import 'package:inkdart/src/compiler/parser/comment_eliminator.dart';
import 'package:inkdart/src/runtime_engine/path.dart';
import '../common/test_utils.dart';

void main() {
  group('Misc', () {
    late TestContext context;

    void compileStory({
      required String name,
      bool countAllVisits = false,
      bool testingErrors = false,
    }) {
      context = makeDefaultTestContext(
        name,
        'misc',
        countAllVisits: countAllVisits,
        testingErrors: testingErrors,
      );
    }

    void compileStoryWithoutRuntime({
      required String name,
      bool countAllVisits = false,
    }) {
      context = makeDefaultTestContext(
        name,
        'misc/compiler',
        countAllVisits: countAllVisits,
        testingErrors: true,
      );
    }

    tearDown(() {
      context = TestContext();
    });

    // TestEmpty
    test('tests empty', () {
      compileStory(name: 'empty');

      expect(context.story!.continueMaximally(), equals(''));
    });

    // TestEndOfContent
    test('tests end of content', () {
      compileStory(name: 'end_of_content_hello_world', testingErrors: true);
      context.story!.continueMaximally();
      expect(context.errorMessages.length, equals(0));

      compileStory(name: 'end_of_content_with_end');
      context.story!.continueMaximally();

      compileStory(name: 'end_of_content_without_end', testingErrors: true);
      context.story!.continueMaximally();
      expect(context.warningMessages.length, greaterThan(0));

      compileStoryWithoutRuntime(name: 'end_of_content_without_end');
      expect(context.errorMessages.length, equals(0));
      expect(context.warningMessages.length, greaterThan(0));

      compileStoryWithoutRuntime(name: 'end_of_content_return_statement');
      expect(
        context.errorMessages.any(
          (msg) => msg.contains(
            'Return statements can only be used in knots that are declared as functions',
          ),
        ),
        isTrue,
      );

      compileStoryWithoutRuntime(name: 'end_of_content_function');
      expect(
        context.errorMessages.any(
          (msg) => msg.contains('Functions may not contain diverts'),
        ),
        isTrue,
      );
    });

    // TestEnd
    test('tests end', () {
      compileStory(name: 'end');

      expect(context.story!.continueMaximally(), equals('hello\n'));
    });

    // TestEnd2
    test('tests end 2', () {
      compileStory(name: 'end2');

      expect(context.story!.continueMaximally(), equals('hello\n'));
    });

    // TestEscapeCharacter
    test('tests escape characters', () {
      compileStory(name: 'escape_character');

      expect(
        context.story!.continueMaximally(),
        equals("this is a '|' character\n"),
      );
    });

    // TestHelloWorld
    test('tests hello world', () {
      compileStory(name: 'hello_world');

      expect(context.story!.continue_(), equals('Hello world\n'));
    });

    // TestIdentifersCanStartWithNumbers
    test('tests identifiers can start with numbers', () {
      compileStory(name: 'identifiers_can_start_with_number');

      expect(
        context.story!.continueMaximally(),
        equals('512x2 = 1024\n512x2p2 = 1026\n'),
      );
    });

    // TestInclude
    test('tests include', () {
      compileStory(name: 'include');

      expect(
        context.story!.continueMaximally(),
        equals(
          'This is include 1.\nThis is include 2.\nThis is the main file.\n',
        ),
      );
    });

    // TestNestedInclude
    test('tests nested include', () {
      compileStory(name: 'nested_include');

      expect(
        context.story!.continueMaximally(),
        equals(
          'The value of a variable in test file 2 is 5.\nThis is the main file\nThe value when accessed from knot_in_2 is 5.\n',
        ),
      );
    });

    // TestQuoteCharacterSignificance
    test('tests quote character significance', () {
      compileStory(name: 'quote_character_significance');

      expect(context.story!.continueMaximally(), equals('My name is "Joe"\n'));
    });

    // TestWhitespace
    test('tests whitespace', () {
      compileStory(name: 'whitespace');

      expect(context.story!.continueMaximally(), equals('Hello!\nWorld.\n'));
    });

    // TestPaths
    test('tests paths', () {
      final path1 = RuntimePath.fromComponentsString('hello.1.world');
      final path2 = RuntimePath.fromComponentsString('hello.1.world');

      final path3 = RuntimePath.fromComponentsString('.hello.1.world');
      final path4 = RuntimePath.fromComponentsString('.hello.1.world');

      expect(path1 == path2, isTrue);
      expect(path3 == path4, isTrue);
      expect(path1 == path3, isFalse);
    });

    // TestCommentEliminator
    test('tests comment eliminator', () {
      final testContent = '''A// C
A /* C */ A

A * A * /* * C *// A/*
C C C

*/''';

      final eliminator = CompilerCommentEliminator(testContent);

      expect(eliminator.process(), equals('A\nA  A\n\nA * A * / A\n\n\n'));
    });

    // TestCommentEliminatorMixedNewlines
    test('tests comment eliminator mixed newlines', () {
      final testContent =
          'A B\nC D // comment\nA B\r\nC D // comment\r\n/* block comment\r\nsecond line\r\n */ ';

      final eliminator = CompilerCommentEliminator(testContent);

      expect(eliminator.process(), equals('A B\nC D \nA B\nC D \n\n\n '));
    });

    // TestLooseEnds
    test('tests loose ends', () {
      compileStoryWithoutRuntime(name: 'loose_ends');

      expect(context.warningMessages.length, equals(3));
      expect(
        context.warningMessages.any(
          (msg) => msg.contains('line 4: Apparent loose end'),
        ),
        isTrue,
      );
      expect(
        context.warningMessages.any(
          (msg) => msg.contains('line 6: Apparent loose end'),
        ),
        isTrue,
      );
      expect(
        context.warningMessages.any(
          (msg) => msg.contains('line 14: Apparent loose end'),
        ),
        isTrue,
      );
      expect(context.authorMessages.length, equals(1));
    });

    // TestReturnTextWarning
    test('tests return text warning', () {
      compileStoryWithoutRuntime(name: 'return_text_warning');
      expect(context.warningMessages.length, greaterThanOrEqualTo(1));
    });

    // TestAuthorWarningsInsideContentListBug
    test('tests author warnings inside content list bug', () {
      compileStory(
        name: 'author_warnings_inside_content_list_bug',
        testingErrors: true,
      );

      expect(context.errorMessages.length, equals(0));
    });
  });
}
