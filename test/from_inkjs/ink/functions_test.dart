import 'package:test/test.dart';
import '../common/test_utils.dart';

void main() {
  group('Functions', () {
    late TestContext context;

    void compileStoryWithoutRuntime({
      required String name,
      bool countAllVisits = false,
    }) {
      context = makeDefaultTestContext(
        name,
        'functions/compiler',
        countAllVisits: countAllVisits,
        testingErrors: true,
      );
    }

    tearDown(() {
      context = TestContext();
    });

    // TestArgumentNameCollisions
    test('tests argument name collision', () {
      compileStoryWithoutRuntime(name: 'argument_name_collisions');

      expect(context.errorMessages.length, equals(2));
      expect(
        context.errorMessages.any(
          (msg) => msg.contains('name has already been used for a function'),
        ),
        isTrue,
      );
      expect(
        context.errorMessages.any(
          (msg) => msg.contains('name has already been used for a var'),
        ),
        isTrue,
      );
    });

    // TestArgumentShouldntConflictWithGatherElsewhere
    test('tests argument shouldn\'t conflict with gather elsewhere', () {
      compileStoryWithoutRuntime(
        name: 'argument_shouldnt_conflict_with_gather_elsewhere',
      );

      expect(context.errorMessages.length, equals(0));
    });

    // TestFunctionCallRestrictions
    test('tests function call restrictions', () {
      compileStoryWithoutRuntime(name: 'function_call_restrictions');

      expect(context.errorMessages.length, equals(2));
      expect(
        context.errorMessages[0].contains('hasn\'t been marked as a function'),
        isTrue,
      );
      expect(
        context.errorMessages[1].contains('can only be called as a function'),
        isTrue,
      );
    });

    // TestFunctionPurityChecks
    test('tests function purity checks', () {
      compileStoryWithoutRuntime(name: 'function_purity_checks');

      expect(context.errorMessages.length, equals(7));
      expect(
        context.errorMessages[0].contains(
          'Return statements can only be used in knots that',
        ),
        isTrue,
      );
      expect(
        context.errorMessages[1].contains('Functions cannot be stitches'),
        isTrue,
      );
      expect(
        context.errorMessages[2].contains('Functions may not contain stitches'),
        isTrue,
      );
      expect(
        context.errorMessages[3].contains('Functions may not contain diverts'),
        isTrue,
      );
      expect(
        context.errorMessages[4].contains('Functions may not contain choices'),
        isTrue,
      );
      expect(
        context.errorMessages[5].contains('Functions may not contain choices'),
        isTrue,
      );
      expect(
        context.errorMessages[6].contains(
          'Return statements can only be used in knots that',
        ),
        isTrue,
      );
    });

    // TestWrongVariableDivertTargetReference
    test('tests wrong variable divert target reference', () {
      compileStoryWithoutRuntime(
        name: 'wrong_variable_divert_target_reference',
      );

      expect(
        context.errorMessages.any(
          (msg) => msg.contains('it shouldn\'t be preceded by \'->\''),
        ),
        isTrue,
      );
    });

    // TestUsingFunctionAndIncrementTogether
    test('tests using function and increment together', () {
      compileStoryWithoutRuntime(name: 'using_function_and_increment_together');

      expect(context.errorMessages.length, equals(0));
      expect(context.warningMessages.length, equals(0));
    });
  });
}
