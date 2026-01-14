import 'package:test/test.dart';
import 'package:inkdart/src/runtime_engine/path.dart';
import 'package:inkdart/src/runtime_engine/object.dart';
import '../../common/test_utils.dart';

class BadParameter extends RuntimeObject {}

void main() {
  group('Integration', () {
    late TestContext context;

    setUp(() {
      context = makeDefaultTestContext('tests', 'inkjs', countAllVisits: true);
      context.story!.allowExternalFunctionFallbacks = true;
    });

    test('should load a file', () {
      expect(context.story!.canContinue, isTrue);
    });

    test('should jump to a knot', () {
      context.story!.choosePathString('knot');
      expect(context.story!.canContinue, isTrue);

      expect(context.story!.continue_(), equals('Knot content\n'));
    });

    test('should get where the context.story currently is', () {
      context.story!.choosePathString('knot');
      expect(context.story!.state.currentPathString, equals('knot.0'));
      expect(context.story!.canContinue, isTrue);
      context.story!.continue_();
      expect(context.story!.state.currentPathString, isNull);
      expect(context.story!.canContinue, isFalse);
    });

    test('should jump to a stitch', () {
      context.story!.choosePathString('knot.stitch');
      expect(context.story!.canContinue, isTrue);

      expect(context.story!.continue_(), equals('Stitch content\n'));
    });

    test('should read variables from ink', () {
      expect(context.story!.variablesState['stringvar'], equals('Emilia'));
      expect(context.story!.variablesState['intvar'], equals(521));
      expect(context.story!.variablesState['floatvar'], equals(52.1));
      expect(
        context.story!.variablesState['divertvar'].toString(),
        equals('logic.logic_divert_dest'),
      );
    });

    test('should write variables to ink', () {
      expect(context.story!.variablesState['stringvar'], equals('Emilia'));
      context.story!.variablesState['stringvar'] = 'Jonas';
      expect(context.story!.variablesState['stringvar'], equals('Jonas'));
    });

    test('should correctly print variables passed to ink, part 1', () {
      context.story!.variablesState['stringvar'] = '\n\nDear Emilia';
      context.story!.choosePathString('integration.variable_print');
      expect(context.story!.continue_(), equals('Dear Emilia\n'));
    });

    test('should correctly print variables passed to ink, part 2', () {
      context.story!.variablesState['stringvar'] =
          '\n\nDear Emilia, \nHope you are well\n\n      ';
      context.story!.choosePathString('integration.variable_print');
      expect(
        context.story!.continue_(),
        equals('Dear Emilia,\nHope you are well\n'),
      );
    });

    test('should observe variables', () {
      context.story!.choosePathString('integration.variable_observer');
      expect(context.story!.variablesState['observedVar1'], equals(1));
      expect(context.story!.variablesState['observedVar2'], equals(2));

      final spy1Calls = <List<dynamic>>[];
      final spy2Calls = <List<dynamic>>[];
      final commonSpyCalls = <List<dynamic>>[];

      void spy1(String varName, dynamic newValue) {
        spy1Calls.add([varName, newValue]);
      }

      void spy2(String varName, dynamic newValue) {
        spy2Calls.add([varName, newValue]);
      }

      void commonSpy(String varName, dynamic newValue) {
        commonSpyCalls.add([varName, newValue]);
      }

      context.story!.observeVariable('observedVar1', spy1);
      context.story!.observeVariable('observedVar2', spy2);
      context.story!.observeVariable('observedVar1', commonSpy);
      context.story!.observeVariable('observedVar2', commonSpy);

      expect(context.story!.continue_(), equals('declared\n'));

      expect(context.story!.variablesState['observedVar1'], equals(1));
      expect(context.story!.variablesState['observedVar2'], equals(2));
      expect(spy1Calls.length, equals(0));
      expect(spy2Calls.length, equals(0));
      expect(commonSpyCalls.length, equals(0));

      expect(context.story!.continue_(), equals('mutated 1\n'));

      expect(context.story!.variablesState['observedVar1'], equals(3));
      expect(context.story!.variablesState['observedVar2'], equals(2));
      expect(spy1Calls.length, equals(1));
      expect(spy1Calls[0], equals(['observedVar1', 3]));
      expect(spy2Calls.length, equals(0));
      expect(commonSpyCalls.length, equals(1));
      expect(commonSpyCalls[0], equals(['observedVar1', 3]));

      expect(context.story!.continue_(), equals('mutated 2\n'));

      expect(context.story!.variablesState['observedVar1'], equals(4));
      expect(context.story!.variablesState['observedVar2'], equals(5));

      expect(spy1Calls.length, equals(2));
      expect(spy1Calls[1], equals(['observedVar1', 4]));
      expect(spy2Calls.length, equals(1));
      expect(spy2Calls[0], equals(['observedVar2', 5]));
    });

    test('should increment the read count on each visit', () {
      expect(
        context.story!.state.visitCountAtPathString('integration.visit_count'),
        equals(0),
      );

      for (int i = 0; i < 10; ++i) {
        context.story!.choosePathString('integration.visit_count');
        expect(context.story!.continue_(), equals('visited\n'));
        expect(context.story!.canContinue, equals(false));
        expect(
          context.story!.state.visitCountAtPathString(
            'integration.visit_count',
          ),
          equals(i + 1),
        );
        context.story!.choosePathString('integration.variable_observer');
        context.story!.continue_();
      }
    });

    test('should increment the read count when the callstack is reset', () {
      expect(
        context.story!.state.visitCountAtPathString('integration.visit_count'),
        equals(0),
      );

      for (int i = 0; i < 10; ++i) {
        context.story!.choosePathString('integration.visit_count');
        expect(context.story!.continue_(), equals('visited\n'));
        expect(
          context.story!.state.visitCountAtPathString(
            'integration.visit_count',
          ),
          equals(i + 1),
        );
      }
    });

    test(
      'should not increment the read count when the callstack is not reset',
      () {
        expect(
          context.story!.state.visitCountAtPathString(
            'integration.visit_count',
          ),
          equals(0),
        );

        for (int i = 0; i < 10; ++i) {
          final pointer = context.story!.pointerAtPath(
            RuntimePath.fromComponentsString('integration.visit_count'),
          );
          final path = pointer.path;
          expect(path, isNotNull);
          context.story!.choosePath(path!, incrementingTurnIndex: false);
          expect(context.story!.continue_(), equals('visited\n'));
          expect(
            context.story!.state.visitCountAtPathString(
              'integration.visit_count',
            ),
            equals(1),
          );
        }
      },
    );

    test('should call ink functions', () {
      expect(
        context.story!.evaluateFunction('fn_with_return'),
        equals('returned'),
      );
      expect(context.story!.evaluateFunction('fn_without_return'), isNull);
      expect(context.story!.evaluateFunction('fn_print'), isNull);
      expect(
        context.story!.evaluateFunction('fn_calls_other'),
        equals('nested function called'),
      );
    });

    test('should call ink functions with params', () {
      expect(
        context.story!.evaluateFunction('fn_params', arguments: ['a', 'b']),
        equals('was a'),
      );
      expect(
        context.story!.evaluateFunction('fn_echo', arguments: ['string']),
        equals('string'),
      );
      expect(
        context.story!.evaluateFunction('fn_echo', arguments: [5]),
        equals(5),
      );
      expect(
        context.story!.evaluateFunction('fn_echo', arguments: [5.3]),
        equals(5.3),
      );
    });

    test('should report invalid params passed to ink functions', () {
      expect(
        () => context.story!.evaluateFunction(
          'fn_params',
          arguments: [BadParameter()],
        ),
        throwsA(predicate((e) => e.toString().contains('Argument was'))),
      );
    });

    test('should report invalid params passed to knots/stitches', () {
      expect(
        () => context.story!.choosePathString(
          'stitch_with_param',
          arguments: [BadParameter()],
        ),
        throwsA(predicate((e) => e.toString().contains('Argument was'))),
      );
    });

    test('should return output and return value from ink function calls', () {
      final result1 =
          context.story!.evaluateFunction(
                'fn_print',
                arguments: [],
                returnTextOutput: true,
              )
              as (dynamic, String);
      expect(result1.$2, equals('function called\n'));
      expect(result1.$1, isNull);

      final result2 =
          context.story!.evaluateFunction(
                'fn_echo',
                arguments: ['string'],
                returnTextOutput: true,
              )
              as (dynamic, String);
      expect(result2.$2, equals('string\n'));
      expect(result2.$1, equals('string'));

      final result3 =
          context.story!.evaluateFunction(
                'fn_echo',
                arguments: [5],
                returnTextOutput: true,
              )
              as (dynamic, String);
      expect(result3.$2, equals('5\n'));
      expect(result3.$1, equals(5));

      final result4 =
          context.story!.evaluateFunction(
                'fn_echo',
                arguments: [5.3],
                returnTextOutput: true,
              )
              as (dynamic, String);
      expect(result4.$2, equals('5.3\n'));
      expect(result4.$1, equals(5.3));
    });

    test('should call external functions', () {
      context.story!.allowExternalFunctionFallbacks = false;
      context.story!.choosePathString('integration.external');

      final externalSpyCalls = <List<dynamic>>[];

      dynamic externalSpy(List<dynamic> args) {
        externalSpyCalls.add(args);
        return args[0];
      }

      context.story!.bindExternalFunction('fn_ext', externalSpy);
      context.story!.bindExternalFunction(
        'gameInc',
        (List<dynamic> args) => null,
      );

      expect(context.story!.continueMaximally(), equals('1\n1.1\na\na\n'));
      expect(externalSpyCalls.length, equals(4));
      expect(externalSpyCalls[0], equals([1, 2, 3]));
      expect(externalSpyCalls[1], equals([1.1, 2.2, 3.3]));
      expect(externalSpyCalls[2], equals(['a', 'b', 'c']));
      expect(externalSpyCalls[3], equals(['a', 1, 2.2]));
    });

    test('should handle callstack changes', () {
      context.story!.allowExternalFunctionFallbacks = false;

      dynamic externalSpy(List<dynamic> args) {
        int x = args[0] as int;
        x++;
        x = context.story!.evaluateFunction('inkInc', arguments: [x]) as int;
        return x;
      }

      context.story!.bindExternalFunction(
        'fn_ext',
        (List<dynamic> args) => null,
      );
      context.story!.bindExternalFunction('gameInc', externalSpy);

      final result =
          context.story!.evaluateFunction(
                'topExternal',
                arguments: [5],
                returnTextOutput: true,
              )
              as (dynamic, String);

      expect(int.parse(result.$1.toString()), equals(7));
      expect(result.$2, equals('In top external\n'));
    });

    test('should return a visit count', () {
      expect(
        context.story!.state.visitCountAtPathString('game_queries.turnssince'),
        equals(0),
      );

      context.story!.choosePathString('game_queries.turnssince');
      context.story!.continue_();
      expect(
        context.story!.state.visitCountAtPathString('game_queries.turnssince'),
        equals(1),
      );

      context.story!.choosePathString('game_queries.turnssince_1');
      context.story!.continue_();
      context.story!.choosePathString('game_queries.turnssince');
      context.story!.continue_();
      expect(
        context.story!.state.visitCountAtPathString('game_queries.turnssince'),
        equals(2),
      );
    });

    group('Saving and Loading', () {
      test('should continue the context.story', () {
        context.story!.choosePathString('saveload');
        expect(context.story!.continue_(), equals('a bit of content\n'));
        final save = context.story!.state.toJson();
        context.story!.state.loadJson(save);
        expect(context.story!.continue_(), equals('the next bit\n'));
      });

      test('should restore a choice point', () {
        context.story!.choosePathString('saveload.choicepoint');
        context.story!.continue_();
        expect(context.story!.currentChoices.length, equals(2));
        expect(context.story!.currentChoices[0].text, equals('choice 1'));
        expect(context.story!.currentChoices[1].text, equals('choice 2'));

        final save = context.story!.state.toJson();
        context.story!.state.loadJson(save);

        expect(context.story!.currentChoices.length, equals(2));
        expect(context.story!.currentChoices[0].text, equals('choice 1'));
        expect(context.story!.currentChoices[1].text, equals('choice 2'));
      });

      test('should restore choice tags', () {
        context.story!.choosePathString('saveload.choicepoint');
        context.story!.continue_();
        expect(context.story!.currentChoices.length, equals(2));
        expect(context.story!.currentChoices[0].tags!.length, equals(1));
        expect(context.story!.currentChoices[0].tags![0], equals('a tag'));

        final save = context.story!.state.toJson();
        context.story!.state.loadJson(save);

        expect(context.story!.currentChoices.length, equals(2));
        expect(context.story!.currentChoices[0].tags!.length, equals(1));
        expect(context.story!.currentChoices[0].tags![0], equals('a tag'));
      });
    });

    group('debug tools', () {
      test('should return a string of hierarchy', () {
        expect(context.story!.buildStringOfHierarchy(), isNotNull);
      });
    });
  });
}
