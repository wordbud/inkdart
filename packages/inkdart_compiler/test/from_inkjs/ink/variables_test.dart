import 'package:test/test.dart';
import 'dart:collection';
import '../common/test_utils.dart';

void main() {
  group('Variables', () {
    late TestContext context;

    void compileStory({
      required String name,
      bool countAllVisits = false,
      bool testingErrors = false,
    }) {
      context = makeDefaultTestContext(
        name,
        'variables',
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
        'variables/compiler',
        countAllVisits: countAllVisits,
        testingErrors: true,
      );
    }

    tearDown(() {
      context = TestContext();
    });

    // TestConst
    test('tests const', () {
      compileStory(name: 'const');

      expect(context.story!.continue_(), equals('5\n'));
    });

    // TestMultipleConstantReferences
    test('tests multiple constant references', () {
      compileStory(name: 'multiple_constant_references');

      expect(context.story!.continue_(), equals('success\n'));
    });

    // TestSetNonExistantVariable (sic – do not fix the typo)
    test('tests set non existent variable', () {
      compileStory(name: 'set_non_existent_variable');

      expect(context.story!.continue_(), equals('Hello world.\n'));

      expect(() {
        context.story!.variablesState['y'] = 'earth';
      }, throwsA(isA<Exception>()));
    });

    // TestTempGlobalConflict
    test('tests temp global conflict', () {
      compileStory(name: 'temp_global_conflict');

      expect(context.story!.continue_(), equals('0\n'));
    });

    // TestTempNotFound
    test('tests temp not found', () {
      compileStory(name: 'temp_not_found', testingErrors: true);

      // The story should throw an exception when trying to use an undefined
      // temp variable. The output "0\nhello\n" should be generated before
      // the exception is thrown.
      // Note: The original inkjs test uses a nested expect pattern
      // `expect(() => { expect(continueMaximally()).toBe(...) }, toThrow())`
      // which works in Jest but doesn't translate directly to Dart. This
      // refactored version manually accumulates output by calling continue_()
      // and capturing currentText, continuing even after exceptions to
      // capture all output that was generated.
      final outputBuffer = StringBuffer();
      var exceptionThrown = false;
      var maxIterations = 10; // Safety limit
      var iterations = 0;
      while (context.story!.canContinue && iterations < maxIterations) {
        iterations++;
        try {
          context.story!.continue_();
          outputBuffer.write(context.story!.currentText);
        } catch (e) {
          exceptionThrown = true;
          // Output may have been generated before the exception -
          // check currentText
          outputBuffer.write(context.story!.currentText);
          // Don't break - continue to capture remaining output
        }
      }

      expect(
        exceptionThrown,
        isTrue,
        reason: 'Expected an exception to be thrown',
      );
      expect(outputBuffer.toString(), equals('0\nhello\n'));
      expect(context.story!.hasWarning, equals(true));
    });

    // TestTempUsageInOptions
    test('tests temp usage in options', () {
      compileStory(name: 'temp_usage_in_options');

      context.story!.continue_();

      expect(context.story!.currentChoices.length, equals(1));
      expect(context.story!.currentChoices[0].text, equals('1'));

      context.story!.chooseChoiceIndex(0);
      expect(
        context.story!.continueMaximally(),
        equals('1\nEnd of choice\nthis another\n'),
      );
      expect(context.story!.currentChoices.length, equals(0));
    });

    // TestTemporariesAtGlobalScope
    test('tests temporaries at global scope', () {
      compileStory(name: 'temporaries_at_global_scope');

      expect(context.story!.continue_(), equals('54\n'));
    });

    // TestVariableDeclarationInConditional
    test('tests variable declaration in conditional', () {
      compileStory(name: 'variable_declaration_in_conditional');

      expect(context.story!.continue_(), equals('5\n'));
    });

    // TestVariableDivertTarget
    test('tests variable declaration in conditional', () {
      compileStory(name: 'variable_divert_target');

      expect(context.story!.continue_(), equals('Here.\n'));
    });

    // TestVariableGetSetAPI
    test('tests variable get set api', () {
      compileStory(name: 'variable_get_set_api');

      expect(context.story!.continueMaximally(), equals('5\n'));
      expect(context.story!.variablesState['x'], equals(5));

      context.story!.variablesState['x'] = 10;
      context.story!.chooseChoiceIndex(0);
      expect(context.story!.continueMaximally(), equals('10\n'));
      expect(context.story!.variablesState['x'], equals(10));

      context.story!.variablesState['x'] = 8.5;
      context.story!.chooseChoiceIndex(0);
      expect(context.story!.continueMaximally(), equals('8.5\n'));
      expect(context.story!.variablesState['x'], equals(8.5));

      context.story!.variablesState['x'] = 'a string';
      context.story!.chooseChoiceIndex(0);
      expect(context.story!.continueMaximally(), equals('a string\n'));
      expect(context.story!.variablesState['x'], equals('a string'));

      expect(context.story!.variablesState['z'], isNull);

      expect(() {
        // Arbitrary type. Note that [] gets converted to 0, which may not
        // be what we want.
        context.story!.variablesState['x'] = HashMap();
      }, throwsA(isA<Exception>()));
    });

    // TestVariablePointerRefFromKnot
    test('tests variable pointer ref from knot', () {
      compileStory(name: 'variable_pointer_ref_from_knot');

      expect(context.story!.continue_(), equals('6\n'));
    });

    // TestVariableSwapRecurse
    test('tests variable swap recurse', () {
      compileStory(name: 'variable_swap_recurse');

      expect(context.story!.continueMaximally(), equals('1 2\n'));
    });

    // TestVariableTunnel
    test('tests variable pointer ref from knot', () {
      compileStory(name: 'variable_tunnel');

      expect(context.story!.continueMaximally(), equals('STUFF\n'));
    });

    // TestRequireVariableTargetsTyped
    test('tests require variable targets typed', () {
      compileStoryWithoutRuntime(name: 'require_variable_targets_typed');

      expect(
        context.errorMessages.any(
          (msg) => msg.contains('it should be marked as: ->'),
        ),
        isTrue,
      );
    });

    // TestConstRedefinition
    test('tests const redefinition', () {
      compileStoryWithoutRuntime(name: 'const_redefinition');
      expect(
        context.errorMessages.any(
          (msg) => msg.contains('\'pi\' has been redefined'),
        ),
        isFalse,
      );
      expect(
        context.errorMessages.any(
          (msg) => msg.contains('\'x\' has been redefined'),
        ),
        isTrue,
      );
      expect(
        context.errorMessages.any(
          (msg) => msg.contains('\'y\' has been redefined'),
        ),
        isTrue,
      );
      expect(
        context.errorMessages.any(
          (msg) => msg.contains('\'z\' has been redefined'),
        ),
        isTrue,
      );
    });

    // TestVariableNamingCollisionWithFlow
    test('tests variable naming collision with flow', () {
      // The Original code used 'CompileString', but since the compilation
      // fails,
      // 'compile' can be used instead.
      compileStoryWithoutRuntime(name: 'variable_naming_collision_with_flow');

      expect(
        context.errorMessages.any(
          (msg) => msg.contains('name has already been used for a function'),
        ),
        isTrue,
      );
    });

    // TestVariableNamingCollisionWithArg
    test('tests variable naming collision with arg', () {
      // The Original code used 'CompileString', but since the compilation
      // fails,
      // 'compile' can be used instead.
      compileStoryWithoutRuntime(name: 'variable_naming_collision_with_arg');
      expect(
        context.errorMessages.any(
          (msg) =>
              msg.contains('name has already been used for a argument to knot'),
        ),
        isTrue,
      );
    });

    // TestTempNotAllowedCrossStitch
    test('tests temp not allowed cross stitch', () {
      // The Original code used 'CompileString', but since the compilation
      // fails,
      // 'compile' can be used instead.
      compileStoryWithoutRuntime(name: 'temp_not_allowed_cross_stitch');

      expect(
        context.errorMessages.any(
          (msg) => msg.contains('Unresolved variable: x'),
        ),
        isTrue,
      );

      expect(
        context.errorMessages.any(
          (msg) => msg.contains('Unresolved variable: y'),
        ),
        isTrue,
      );
    });
  });
}
