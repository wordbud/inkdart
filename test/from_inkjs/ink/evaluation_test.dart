import 'package:test/test.dart';
import '../common/test_utils.dart';

void main() {
  group('Evaluation', () {
    late TestContext context;

    void compileStory({
      required String name,
      bool countAllVisits = false,
      bool testingErrors = false,
    }) {
      context = makeDefaultTestContext(
        name,
        'evaluation',
        countAllVisits: countAllVisits,
        testingErrors: testingErrors,
      );
    }

    tearDown(() {
      context = TestContext();
    });

    // TestArithmetic
    test('tests arithmetic with compilation', () {
      compileStory(name: 'arithmetic');
      expect(
        context.story!.continueMaximally(),
        equals('36\n2\n3\n2\n2.3333333\n8\n8\n'),
      );
    });

    test('tests arithmetic with story loaded from JSON', () {
      context = fromJsonTestContext(
        'arithmetic',
        'evaluation',
        testingErrors: false,
      );
      expect(
        context.story!.continueMaximally(),
        equals('36\n2\n3\n2\n2.3333333\n8\n8\n'),
      );
    });

    // TestBasicStringLiterals
    test('tests basic string literal', () {
      compileStory(name: 'basic_string_literals');

      expect(
        context.story!.continueMaximally(),
        equals('Hello world 1\nHello world 2.\n'),
      );
    });

    // TestEvaluatingFunctionVariableStateBug
    test('tests evaluating function variable state bug', () {
      compileStory(name: 'evaluating_function_variable_state_bug');

      expect(context.story!.continue_(), equals('Start\n'));
      expect(context.story!.continue_(), equals('In tunnel.\n'));

      final funcResult = context.story!.evaluateFunction(
        'function_to_evaluate',
      );
      expect(funcResult, equals('RIGHT'));
      expect(context.story!.continue_(), equals('End\n'));
    });

    // TestEvaluatingInkFunctionsFromGame
    test('tests evaluating ink functions from game', () {
      compileStory(name: 'evaluating_ink_functions_from_game');

      context.story!.continue_();

      final returnedDivertTarget = context.story!.evaluateFunction('test');

      // Note: inkjs returns '-> somewhere.here' but the original C# returns
      // just 'somewhere.here'. We follow the C# behavior as canonical.
      expect(returnedDivertTarget, equals('somewhere.here'));
    });

    // TestEvaluatingInkFunctionsFromGame2
    test('tests evaluating ink functions from game 2', () {
      compileStory(name: 'evaluating_ink_functions_from_game_2');

      var funcResult =
          context.story!.evaluateFunction(
                'func1',
                arguments: [],
                returnTextOutput: true,
              )
              as (dynamic, String);

      expect(funcResult.$2, equals('This is a function\n'));
      expect(funcResult.$1, equals(5));

      expect(context.story!.continue_(), equals('One\n'));

      funcResult =
          context.story!.evaluateFunction(
                'func2',
                arguments: [],
                returnTextOutput: true,
              )
              as (dynamic, String);

      expect(
        funcResult.$2,
        equals('This is a function without a return value\n'),
      );
      expect(funcResult.$1, isNull);

      expect(context.story!.continue_(), equals('Two\n'));

      funcResult =
          context.story!.evaluateFunction(
                'add',
                arguments: [1, 2],
                returnTextOutput: true,
              )
              as (dynamic, String);

      expect(funcResult.$2, equals('x = 1, y = 2\n'));
      expect(funcResult.$1, equals(3));

      expect(context.story!.continue_(), equals('Three\n'));
    });

    // TestEvaluationStackLeaks
    test('tests evaluating stack leaks', () {
      compileStory(name: 'evaluation_stack_leaks');

      expect(context.story!.continueMaximally(), equals('else\nelse\nhi\n'));
      expect(context.story!.state.evaluationStack.length, equals(0));
    });

    // TestFactorialByReference
    test('tests factorial by reference', () {
      compileStory(name: 'factorial_by_reference');

      expect(context.story!.continueMaximally(), equals('120\n'));
    });

    // TestFactorialRecursive
    test('tests factorial recursive', () {
      compileStory(name: 'factorial_recursive');

      expect(context.story!.continueMaximally(), equals('120\n'));
    });

    // TestIncrement
    test('tests increment', () {
      compileStory(name: 'increment');

      expect(context.story!.continueMaximally(), equals('6\n5\n'));
    });

    // TestLiteralUnary
    test('tests literal unary', () {
      compileStory(name: 'literal_unary');

      expect(context.story!.continueMaximally(), equals('-1\nfalse\ntrue\n'));
    });
  });
}
