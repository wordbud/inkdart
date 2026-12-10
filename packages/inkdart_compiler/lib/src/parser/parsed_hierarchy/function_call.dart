import 'package:inkdart_runtime/src/container.dart';
import 'package:inkdart_runtime/src/control_command.dart';
import 'package:inkdart_runtime/src/divert.dart';
import 'package:inkdart_runtime/src/ink_list.dart';
import 'package:inkdart_runtime/src/native_function_call.dart';
import 'package:inkdart_runtime/src/value.dart';
import 'package:inkdart_runtime/src/misc_helpers.dart';
import 'divert/divert.dart';
import 'divert/divert_target.dart';
import 'expression/expression.dart';
import 'expression/number_expression.dart';
import 'identifier.dart';
import 'path.dart';
import 'story.dart';
import 'variable/variable_reference.dart';

class ParsedFunctionCall extends ParsedExpression {
  //----------------------------
  // INSTANCE VARIABLES

  late final ParsedDivert _proxyDivert;
  ParsedDivertTarget? _divertTargetToCount;
  ParsedVariableReference? _variableReferenceToCount;
  bool shouldPopReturnedValue = false;

  //----------------------------
  // CONSTRUCTORS

  ParsedFunctionCall(ParsedIdentifier functionName, List<ParsedExpression> args)
    : super() {
    final proxyDivert = ParsedDivert(ParsedPath([functionName]), args);
    proxyDivert.isFunctionCall = true;
    _proxyDivert = addContent<ParsedDivert>(proxyDivert) as ParsedDivert;
  }

  //----------------------------
  // GETTERS & SETTERS

  ParsedDivert get proxyDivert => _proxyDivert;
  String get name => (_proxyDivert.target as ParsedPath).firstComponent ?? '';
  List<ParsedExpression> get args => _proxyDivert.args;
  RuntimeDivert get runtimeDivert => _proxyDivert.runtimeDivert;
  bool get isChoiceCount => name == 'CHOICE_COUNT';
  bool get isTurns => name == 'TURNS';
  bool get isTurnsSince => name == 'TURNS_SINCE';
  bool get isRandom => name == 'RANDOM';
  bool get isSeedRandom => name == 'SEED_RANDOM';
  bool get isListRange => name == 'LIST_RANGE';
  bool get isListRandom => name == 'LIST_RANDOM';
  bool get isReadCount => name == 'READ_COUNT';

  @override
  String get typeName => 'FunctionCall';

  //----------------------------
  // STATIC METHODS

  static bool isBuiltIn(String name) {
    if (RuntimeNativeFunctionCall.callExistsWithName(name)) {
      return true;
    }

    return name == 'CHOICE_COUNT' ||
        name == 'TURNS_SINCE' ||
        name == 'TURNS' ||
        name == 'RANDOM' ||
        name == 'SEED_RANDOM' ||
        name == 'LIST_VALUE' ||
        name == 'LIST_RANDOM' ||
        name == 'READ_COUNT';
  }

  //----------------------------
  // PUBLIC METHODS

  @override
  void generateIntoContainer(RuntimeContainer container) {
    final foundList = story.resolveList(name);

    var usingProxyDivert = false;

    if (isChoiceCount) {
      if (args.isNotEmpty) {
        error("The CHOICE_COUNT() function shouldn't take any arguments");
      }

      container.addContentObj(RuntimeControlCommand.choiceCount());
    } else if (isTurns) {
      if (args.isNotEmpty) {
        error("The TURNS() function shouldn't take any arguments");
      }

      container.addContentObj(RuntimeControlCommand.turns());
    } else if (isTurnsSince || isReadCount) {
      final divertTarget = castOrNull<ParsedDivertTarget>(args[0]);
      final variableDivertTarget = castOrNull<ParsedVariableReference>(args[0]);

      if (args.length != 1 ||
          (divertTarget == null && variableDivertTarget == null)) {
        error(
          'The $name() function should take one argument: a divert target '
          'to the target knot, stitch, gather or choice you want to check. '
          'e.g. TURNS_SINCE(-> myKnot)',
        );
        return;
      }

      if (divertTarget != null) {
        _divertTargetToCount = divertTarget;
        addContent(_divertTargetToCount!);

        _divertTargetToCount!.generateIntoContainer(container);
      } else if (variableDivertTarget != null) {
        _variableReferenceToCount = variableDivertTarget;
        addContent(_variableReferenceToCount!);

        _variableReferenceToCount!.generateIntoContainer(container);
      }

      if (isTurnsSince) {
        container.addContentObj(RuntimeControlCommand.turnsSince());
      } else {
        container.addContentObj(RuntimeControlCommand.readCount());
      }
    } else if (isRandom) {
      if (args.length != 2) {
        error(
          'RANDOM should take 2 parameters: a minimum and a maximum '
          'integer',
        );
      }

      // We can type check single values, but not complex expressions
      for (var ii = 0; ii < args.length; ii += 1) {
        final num = castOrNull<ParsedNumberExpression>(args[ii]);
        if (num != null && !num.isInt()) {
          final paramName = ii == 0 ? 'minimum' : 'maximum';
          error('RANDOM\'s $paramName parameter should be an integer');
        }

        args[ii].generateIntoContainer(container);
      }

      container.addContentObj(RuntimeControlCommand.random());
    } else if (isSeedRandom) {
      if (args.length != 1) {
        error('SEED_RANDOM should take 1 parameter - an integer seed');
      }

      final num = castOrNull<ParsedNumberExpression>(args[0]);
      if (num != null && !num.isInt()) {
        error('SEED_RANDOM\'s parameter should be an integer seed');
      }

      args[0].generateIntoContainer(container);

      container.addContentObj(RuntimeControlCommand.seedRandom());
    } else if (isListRange) {
      if (args.length != 3) {
        error('LIST_RANGE should take 3 parameters - a list, a min and a max');
      }

      for (var ii = 0; ii < args.length; ii += 1) {
        args[ii].generateIntoContainer(container);
      }

      container.addContentObj(RuntimeControlCommand.listRange());
    } else if (isListRandom) {
      if (args.length != 1) {
        error('LIST_RANDOM should take 1 parameter - a list');
      }

      args[0].generateIntoContainer(container);

      container.addContentObj(RuntimeControlCommand.listRandom());
    } else if (RuntimeNativeFunctionCall.callExistsWithName(name)) {
      final nativeCall = RuntimeNativeFunctionCall.callWithName(name);
      if (nativeCall.numberOfParameters != args.length) {
        var msg =
            '$name should take ${nativeCall.numberOfParameters} parameter';
        if (nativeCall.numberOfParameters > 1) {
          msg += 's';
        }

        error(msg);
      }

      for (var ii = 0; ii < args.length; ii += 1) {
        args[ii].generateIntoContainer(container);
      }

      container.addContentObj(RuntimeNativeFunctionCall.callWithName(name));
    } else if (foundList != null) {
      if (args.length > 1) {
        error(
          'Can currently only construct a list from one integer (or an '
          'empty list from a given list definition)',
        );
      }

      // List item from given int
      if (args.length == 1) {
        container.addContentObj(RuntimeStringValue(name));
        args[0].generateIntoContainer(container);
        container.addContentObj(RuntimeControlCommand.listFromInt());
      } else {
        // Empty list with given origin.
        final list = RuntimeInkList();
        list.setInitialOriginName(name);
        container.addContentObj(RuntimeListValue.fromInkList(list));
      }
    } else {
      // Normal function call
      container.addContentObj(_proxyDivert.runtimeObject);
      usingProxyDivert = true;
    }

    // Don't attempt to resolve as a divert if we're not doing a normal
    // function call
    if (!usingProxyDivert) {
      content.remove(_proxyDivert);
    }

    // Function calls that are used alone on a tilda-based line:
    //  ~ func()
    // Should tidy up any returned value from the evaluation stack, since
    // it's unused.
    if (shouldPopReturnedValue) {
      container.addContentObj(RuntimeControlCommand.popEvaluatedValue());
    }
  }

  @override
  void resolveReferences(ParsedStory context) {
    super.resolveReferences(context);

    // If we aren't using the proxy divert after all (e.g. if it's a native
    // function call), but we still have arguments, we need to make sure
    // they get resolved since the proxy divert is no longer in the content
    // array.
    if (!content.contains(_proxyDivert) && args.isNotEmpty) {
      for (final arg in args) {
        arg.resolveReferences(context);
      }
    }

    if (_divertTargetToCount != null) {
      final divert = _divertTargetToCount!.divert;
      final attemptingTurnCountOfVariableTarget =
          divert.runtimeDivert.variableDivertName != null;

      if (attemptingTurnCountOfVariableTarget) {
        error(
          'When getting the TURNS_SINCE() of a variable target, remove the '
          '\'->\' - i.e. it should just be '
          'TURNS_SINCE(${divert.runtimeDivert.variableDivertName})',
        );

        return;
      }

      final targetObject = divert.targetContent;
      if (targetObject == null) {
        if (!attemptingTurnCountOfVariableTarget) {
          error('Failed to find target for TURNS_SINCE: \'${divert.target}\'');
        }
      } else {
        if (targetObject.containerForCounting == null) {
          throw Exception();
        }

        targetObject.containerForCounting!.turnIndexShouldBeCounted = true;
      }
    } else if (_variableReferenceToCount != null) {
      final runtimeVarRef = _variableReferenceToCount!.runtimeVarRef;
      if (runtimeVarRef == null) {
        throw Exception();
      }

      if (runtimeVarRef.pathForCount != null) {
        error(
          'Should be \'$name\'(-> \'${_variableReferenceToCount!.name}). '
          'Usage without the \'->\' only makes sense for variable targets.',
        );
      }
    }
  }

  @override
  String toString() {
    final strArgs = args.map((a) => a.toString()).join(', ');
    return '$name($strArgs)';
  }
}
