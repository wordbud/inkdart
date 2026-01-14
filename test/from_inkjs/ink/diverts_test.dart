import 'package:test/test.dart';
import '../common/test_utils.dart';

void main() {
  group('Diverts', () {
    late TestContext context;

    void compileStory({
      required String name,
      bool countAllVisits = false,
      bool testingErrors = false,
    }) {
      context = makeDefaultTestContext(
        name,
        'diverts',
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
        'diverts/compiler',
        countAllVisits: countAllVisits,
        testingErrors: true,
      );
    }

    tearDown(() {
      context = TestContext();
    });

    // TestBasicTunnel
    test('tests basic tunnel', () {
      compileStory(name: 'basic_tunnel');

      expect(context.story!.continue_(), equals('Hello world\n'));
    });

    // TestCompareDivertTargets
    test('tests compare divert targets', () {
      compileStory(name: 'compare_divert_targets');

      expect(
        context.story!.continueMaximally(),
        equals(
          'different knot\nsame knot\nsame knot\ndifferent knot\nsame knot\nsame knot\n',
        ),
      );
    });

    // TestComplexTunnels
    test('tests complex tunnels', () {
      compileStory(name: 'complex_tunnels');

      // Note: Dart's double.toString() always uses '.' as the decimal
      // separator (it doesn't respect locale), which matches the Ink language
      // specification and the C# reference implementation. The compiler parser
      // also expects '.' as the decimal separator (see string_parser.dart).
      expect(
        context.story!.continueMaximally(),
        equals('one (1)\none and a half (1.5)\ntwo (2)\nthree (3)\n'),
      );
    });

    // TestDivertInConditional
    test('tests divert in conditional', () {
      compileStory(name: 'divert_in_conditional');

      expect(context.story!.continueMaximally(), equals(''));
    });

    // TestDivertTargetsWithParameters
    test('tests divert targets with parameters', () {
      compileStory(name: 'divert_targets_with_parameters');

      expect(context.story!.continueMaximally(), equals('5\n'));
    });

    test('tests divert to weave points', () {
      compileStory(name: 'divert_to_weave_points');

      expect(
        context.story!.continueMaximally(),
        equals('gather\ntest\nchoice content\ngather\nsecond time round\n'),
      );
    });

    // TestDoneStopsThread
    test('tests done stop thread', () {
      compileStory(name: 'done_stops_thread');

      expect(context.story!.continueMaximally(), equals(''));
    });

    // TestPathToSelf
    test('tests path to self', () {
      compileStory(name: 'path_to_self');

      context.story!.continue_();
      context.story!.chooseChoiceIndex(0);

      context.story!.continue_();
      context.story!.chooseChoiceIndex(0);

      expect(context.story!.canContinue, equals(true));
    });

    // TestSameLineDivertIsInline
    test('tests same line divert is inline', () {
      compileStory(name: 'same_line_divert_is_inline');

      expect(
        context.story!.continue_(),
        equals('We hurried home to Savile Row as fast as we could.\n'),
      );
    });

    // TestTunnelOnwardsAfterTunnel
    test('tests tunnel onwards after tunnel', () {
      compileStory(name: 'tunnel_onwards_after_tunnel');

      expect(
        context.story!.continueMaximally(),
        equals('Hello...\n...world.\nThe End.\n'),
      );
    });

    // TestTunnelOnwardsDivertAfterWithArg
    test('tests tunnel onwards divert after with arg', () {
      compileStory(name: 'tunnel_onwards_divert_after_with_arg');

      expect(context.story!.continueMaximally(), equals('8\n'));
    });

    // TestTunnelOnwardsDivertOverride
    test('tests tunnel onwards divert override', () {
      compileStory(name: 'tunnel_onwards_divert_override');

      expect(
        context.story!.continueMaximally(),
        equals('This is A\nNow in B.\n'),
      );
    });

    // TestTunnelOnwardsWithParamDefaultChoice
    test('tests tunnel onwardswith param default choice', () {
      compileStory(name: 'tunnel_onwards_with_param_default_choice');

      expect(context.story!.continueMaximally(), equals('8\n'));
    });

    // TestTunnelVsThreadBehaviour
    test('tests tunnel vs thread behaviour', () {
      compileStory(name: 'tunnel_vs_thread_behaviour');

      expect(
        context.story!.continueMaximally().contains('Finished tunnel'),
        isFalse,
      );
      expect(context.story!.currentChoices.length, equals(2));

      context.story!.chooseChoiceIndex(0);

      expect(
        context.story!.continueMaximally().contains('Finished tunnel'),
        isTrue,
      );
      expect(context.story!.currentChoices.length, equals(3));

      context.story!.chooseChoiceIndex(2);

      expect(context.story!.continueMaximally().contains('Done.'), isTrue);
    });

    // TestDivertNotFoundError
    test('tests divert not found error', () {
      compileStoryWithoutRuntime(name: 'divert_not_found_error');

      expect(
        context.errorMessages.any((msg) => msg.contains('not found')),
        isTrue,
      );
    });

    // TestDisallowEmptyDiverts
    test('tests disallow empty diverts', () {
      compileStoryWithoutRuntime(name: 'disallow_empty_diverts');

      expect(
        context.errorMessages.any(
          (msg) => msg.contains('Empty diverts (->) are only valid on choices'),
        ),
        isTrue,
      );
    });

    // TestTunnelOnwardsToVariableDivertTarget
    test('tests variable divert target in tunnel onward', () {
      compileStory(name: 'tunnel_onwards_to_variable_divert_target');

      expect(
        context.story!.continueMaximally().contains(
          'This is outer\nThis is the_esc\n',
        ),
        isTrue,
      );
    });
  });
}
