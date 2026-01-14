import 'package:test/test.dart';
import '../common/test_utils.dart';

void main() {
  group('Bindings', () {
    late TestContext context;

    void compileStory({
      required String name,
      bool countAllVisits = false,
      bool testingErrors = false,
    }) {
      context = makeDefaultTestContext(
        name,
        'bindings',
        countAllVisits: countAllVisits,
        testingErrors: testingErrors,
      );
    }

    tearDown(() {
      context = TestContext();
    });

    // TestExternalBinding
    test('tests external bindings', () {
      compileStory(name: 'external_binding');

      String testExternalBindingMessage = '';

      context.story!.bindExternalFunction('message', (List<dynamic> args) {
        testExternalBindingMessage = 'MESSAGE: ${args[0]}';
      });

      context.story!.bindExternalFunction('multiply', (List<dynamic> args) {
        return (args[0] as num) * (args[1] as num);
      });

      context.story!.bindExternalFunction('times', (List<dynamic> args) {
        final numberOfTimes = args[0] as int;
        final stringValue = args[1] as String;
        String result = '';

        for (int i = 0; i < numberOfTimes; i++) {
          result += stringValue;
        }

        return result;
      });

      expect(context.story!.continue_(), equals('15\n'));
      expect(context.story!.continue_(), equals('knock knock knock\n'));
      expect(testExternalBindingMessage, equals('MESSAGE: hello world'));
    });

    // TestGameInkBackAndForth
    test('tests game ink back and forth', () {
      compileStory(name: 'game_ink_back_and_forth');

      context.story!.bindExternalFunction('gameInc', (List<dynamic> args) {
        int x = args[0] as int;
        x += 1;
        x = context.story!.evaluateFunction('inkInc', arguments: [x]) as int;
        return x;
      });

      final finalResult =
          context.story!.evaluateFunction(
                'topExternal',
                arguments: [5],
                returnTextOutput: true,
              )
              as (dynamic, String);

      expect(finalResult.$1, equals(7));
      expect(finalResult.$2, equals('In top external\n'));
    });

    // TestVariableObserver
    test('tests variable observer', () {
      compileStory(name: 'variable_observer');

      int currentVarValue = 0;
      int observerCallCount = 0;

      context.story!.observeVariable('testVar', (
        String varName,
        dynamic newValue,
      ) {
        currentVarValue = newValue as int;
        observerCallCount += 1;
      });

      context.story!.continueMaximally();

      expect(currentVarValue, equals(15));
      expect(observerCallCount, equals(1));

      context.story!.chooseChoiceIndex(0);
      context.story!.continue_();

      expect(currentVarValue, equals(25));
      expect(observerCallCount, equals(2));
    });

    // TestLookupSafeOrNot
    test('tests lookup safe or not', () {
      // SAFE Lookahead
      compileStory(name: 'lookup_safe_or_not');

      // Lookahead SAFE - should get multiple calls to the ext function,
      // one for lookahead on first line, one "for real" on second line.
      int callCount = 0;
      context.story!.bindExternalFunction('myAction', (List<dynamic> args) {
        callCount++;
      }, lookaheadSafe: true);

      context.story!.continueMaximally();
      expect(callCount, equals(2));

      // Lookahead UNSAFE - when it sees the function, it should break out early
      // and stop lookahead, making sure that the action is only called for the
      // second line.
      callCount = 0;
      context.story!.resetState();
      context.story!.unbindExternalFunction('myAction');
      context.story!.bindExternalFunction('myAction', (List<dynamic> args) {
        callCount++;
      }, lookaheadSafe: false);

      context.story!.continueMaximally();
      expect(callCount, equals(1));

      // SAFE Lookahead with glue broken intentionally
      compileStory(name: 'lookup_safe_or_not_with_post_glue');

      // Disabling this rule to match the tests from upstream.
      context.story!.bindExternalFunction('myAction', (List<dynamic> args) {});
      expect(context.story!.continueMaximally(), equals('One\nTwo\n'));
    });

    test('is possible to list all GlobalVariables using Object.keys', () {
      compileStory(name: 'variable_observer');

      final keys = context.story!.variablesState.toList();
      expect(keys, equals(['testVar', 'testVar2']));
    });
  });
}
