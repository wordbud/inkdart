import 'package:inkdart_runtime/src/container.dart';
import 'package:inkdart_runtime/src/control_command.dart';
import 'package:inkdart_runtime/src/divert.dart';
import 'package:inkdart_runtime/src/object.dart';
import 'package:inkdart_runtime/src/path.dart';
import 'package:inkdart_runtime/src/push_pop.dart';
import 'package:inkdart_runtime/src/value.dart';
import 'package:inkdart_runtime/src/misc_helpers.dart';
import '../argument.dart';
import '../expression/expression.dart';
import '../flow/closest_flow_base.dart';
import '../flow/flow_base.dart';
import '../function_call.dart';
import '../object.dart';
import '../path.dart';
import '../story.dart';
import '../variable/variable_reference.dart';
import 'divert_target.dart';

class ParsedDivert extends ParsedObject {
  //----------------------------
  // INSTANCE VARIABLES

  final List<ParsedExpression> args = [];
  final ParsedPath? target;
  ParsedObject? targetContent;
  RuntimeDivert? _runtimeDivert;
  bool isFunctionCall = false;
  bool isEmpty = false;
  bool isTunnel = false;
  bool isThread = false;

  //----------------------------
  // GETTERS & SETTERS

  RuntimeDivert get runtimeDivert {
    if (_runtimeDivert == null) {
      throw Exception();
    }

    return _runtimeDivert!;
  }

  set runtimeDivert(RuntimeDivert value) {
    _runtimeDivert = value;
  }

  bool get isEnd => target != null && target!.dotSeparatedComponents == 'END';
  bool get isDone => target != null && target!.dotSeparatedComponents == 'DONE';

  @override
  String get typeName => 'Divert';

  //----------------------------
  // CONSTRUCTORS

  ParsedDivert([this.target, List<ParsedExpression>? args]) : super() {
    if (args != null) {
      this.args.addAll(args);
      addContent(args);
    }
  }

  //----------------------------
  // PUBLIC METHODS

  @override
  RuntimeObject? generateRuntimeObject() {
    // End = end flow immediately. Done = return from thread or instruct
    // the flow that it's safe to exit
    if (isEnd) {
      return RuntimeControlCommand.end();
    } else if (isDone) {
      return RuntimeControlCommand.done();
    }

    runtimeDivert = RuntimeDivert();

    // Normally we resolve the target content during the Resolve phase,
    // since we expect all runtime objects to be available in order to
    // find the final runtime path for the destination. However, we need
    // to resolve the target (albeit without the runtime target) early so
    // that we can get information about the arguments - whether they're
    // by reference - since it affects the code we generate here.
    resolveTargetContent();

    checkArgumentValidity();

    // Passing arguments to the knot
    final requiresArgCodeGen = args.isNotEmpty;
    if (requiresArgCodeGen || isFunctionCall || isTunnel || isThread) {
      final container = RuntimeContainer();

      // Generate code for argument evaluation. This argument generation
      // is coded defensively - it should attempt to generate the code
      // for all the parameters, even if they don't match the expected
      // arguments. This is so that the parameter objects themselves are
      // generated correctly and don't get into a state of attempting to
      // resolve references etc without being generated.
      if (requiresArgCodeGen) {
        // Function calls already in an evaluation context
        if (!isFunctionCall) {
          container.addContentObj(RuntimeControlCommand.evalStart());
        }

        List<ParsedArgument>? targetArguments;
        if (targetContent != null) {
          targetArguments = (targetContent as ParsedFlowBase).args;
        }

        for (var ii = 0; ii < args.length; ++ii) {
          final argToPass = args[ii];
          ParsedArgument? argExpected;
          if (targetArguments != null && ii < targetArguments.length) {
            argExpected = targetArguments[ii];
          }

          // Pass by reference: argument needs to be a variable reference
          if (argExpected != null && argExpected.isByReference == true) {
            final varRef = castOrNull<ParsedVariableReference>(argToPass);
            if (varRef == null) {
              error(
                'Expected variable name to pass by reference to \'ref ${argExpected.identifier}\' but saw $argToPass',
              );

              break;
            }

            // Check that we're not attempting to pass a read count by
            // reference
            final targetPath = ParsedPath(varRef.pathIdentifiers);
            final targetForCount = targetPath.resolveFromContext(this);
            if (targetForCount != null) {
              error(
                'can\'t pass a read count by reference. '
                '\'${targetPath.dotSeparatedComponents}\' is a '
                'knot/stitch/label, but '
                '\'${target!.dotSeparatedComponents}\' requires the name '
                'of a VAR to be passed.',
              );

              break;
            }

            final varPointer = RuntimeVariablePointerValue(varRef.name);
            container.addContentObj(varPointer);
          } else {
            // Normal value being passed: evaluate it as normal
            argToPass.generateIntoContainer(container);
          }
        }

        // Function calls were already in an evaluation context
        if (!isFunctionCall) {
          container.addContentObj(RuntimeControlCommand.evalEnd());
        }
      }

      // Starting a thread? A bit like a push to the call stack below... but
      // not.
      // It sort of puts the call stack on a thread stack (argh!) - forks the
      // full flow.
      if (isThread) {
        container.addContentObj(RuntimeControlCommand.startThread());
      } else if (isFunctionCall || isTunnel) {
        // If this divert is a function call, tunnel, we push to the call stack
        // so we can return again
        runtimeDivert.pushesToStack = true;
        runtimeDivert.stackPushType = isFunctionCall
            ? RuntimePushPopType.function
            : RuntimePushPopType.tunnel;
      }

      // Jump into the "function" (knot/stitch)
      container.addContentObj(runtimeDivert);

      return container;
    }

    // Simple divert
    return runtimeDivert;
  }

  // When the divert is to a target that's actually a variable name
  // rather than an explicit knot/stitch name, try interpretting it
  // as such by getting the variable name.
  String? pathAsVariableName() => target?.firstComponent;

  void resolveTargetContent() {
    if (isEmpty || isEnd) {
      return;
    }

    if (targetContent == null) {
      // Is target of this divert a variable name that will be de-referenced
      // at runtime? If so, there won't be any further reference resolution
      // we can do at this point.
      final variableTargetName = pathAsVariableName();
      if (variableTargetName != null) {
        final flowBaseScope = castOrNull<ParsedFlowBase>(closestFlowBase(this));
        if (flowBaseScope != null) {
          final resolveResult = flowBaseScope.resolveVariableWithName(
            variableTargetName,
            this,
          );

          if (resolveResult.found) {
            // Make sure that the flow was typed correctly, given that we know
            // that this
            // is meant to be a divert target
            if (resolveResult.isArgument &&
                resolveResult.ownerFlow.args != null) {
              final argument = resolveResult.ownerFlow.args!.firstWhere(
                (a) => a.identifier?.name == variableTargetName,
                orElse: () => ParsedArgument(),
              );

              if (argument.identifier != null &&
                  argument.isDivertTarget != true) {
                error(
                  'Since \'${argument.identifier}\' is used as a variable divert target (on $debugMetadata), it should be marked as: -> ${argument.identifier}',
                  resolveResult.ownerFlow,
                );
              }
            }

            runtimeDivert.variableDivertName = variableTargetName;
            return;
          }
        }
      }

      if (target == null) {
        throw Exception();
      }

      targetContent = target!.resolveFromContext(this);
    }
  }

  @override
  void resolveReferences(ParsedStory context) {
    if (isEmpty || isEnd || isDone) {
      return;
    } else if (_runtimeDivert == null) {
      throw Exception();
    }

    if (targetContent != null) {
      runtimeDivert.targetPath = targetContent!.runtimePath;
    }

    // Resolve children (the arguments)
    super.resolveReferences(context);

    // May be null if it's a built in function (e.g. TURNS_SINCE)
    // or if it's a variable target.
    final targetFlow = castOrNull<ParsedFlowBase>(targetContent);
    if (targetFlow != null) {
      if (!targetFlow.isFunction && isFunctionCall) {
        super.error(
          '${targetFlow.identifier} hasn\'t been marked as a function, but it\'s being called as one. Do you need to declare the knot as \'== function ${targetFlow.identifier} ==\'?',
        );
      } else if (targetFlow.isFunction &&
          !isFunctionCall &&
          parent is! ParsedDivertTarget) {
        super.error(
          '${targetFlow.identifier} can\'t be diverted to. It can only be called as a function since it\'s been marked as such: \'${targetFlow.identifier}(...)\'',
        );
      }
    }

    // Check validity of target content
    final targetWasFound = targetContent != null;
    var isBuiltIn = false;
    var isExternal = false;

    if (target == null) {
      throw Exception();
    } else if (target!.numberOfComponents == 1) {
      if (target!.firstComponent == null) {
        throw Exception();
      }

      // BuiltIn means TURNS_SINCE, CHOICE_COUNT, RANDOM or SEED_RANDOM
      isBuiltIn = ParsedFunctionCall.isBuiltIn(target!.firstComponent!);

      // Client-bound function?
      isExternal = context.isExternal(target!.firstComponent!);

      if (isBuiltIn || isExternal) {
        if (!isFunctionCall) {
          super.error(
            '${target!.firstComponent} must be called as a function: ~ ${target!.firstComponent}()',
          );
        }

        if (isExternal) {
          runtimeDivert.isExternal = true;
          if (args.isNotEmpty) {
            runtimeDivert.externalArgs = args.length;
          }

          runtimeDivert.pushesToStack = false;
          runtimeDivert.targetPath = RuntimePath.fromComponents([
            RuntimePathComponent.fromName(target!.firstComponent!),
          ]);

          checkExternalArgumentValidity(context);
        }

        return;
      }
    }

    // Variable target?
    if (runtimeDivert.variableDivertName != null) {
      return;
    }

    if (!targetWasFound && !isBuiltIn && !isExternal) {
      error('target not found: \'$target\'');
    }
  }

  // Returns false if there's an error
  void checkArgumentValidity() {
    if (isEmpty) {
      return;
    }

    // Argument passing: Check for errors in number of arguments
    var numArgs = 0;
    if (args.isNotEmpty) {
      numArgs = args.length;
    }

    // Missing content?
    // Can't check arguments properly. It'll be due to some
    // other error though, so although there's a problem and
    // we report false, we don't need to report a specific error.
    // It may also be because it's a valid call to an external
    // function, that we check at the resolve stage.
    if (targetContent == null) {
      return;
    }

    final targetFlow = castOrNull<ParsedFlowBase>(targetContent);

    // No error, crikey!
    if (numArgs == 0 && (targetFlow == null || !targetFlow.hasParameters)) {
      return;
    } else if (targetFlow == null && numArgs > 0) {
      error('target needs to be a knot or stitch in order to pass arguments');
      return;
    } else if (targetFlow != null &&
        (targetFlow.args == null ||
            (targetFlow.args!.isEmpty && numArgs > 0))) {
      error('target (${targetFlow.name}) doesn\'t take parameters');
      return;
    } else if (parent is ParsedDivertTarget) {
      if (numArgs > 0) {
        error('can\'t store arguments in a divert target variable');
      }

      return;
    }

    final paramCount = targetFlow!.args!.length;
    if (paramCount != numArgs) {
      String butClause;
      if (numArgs == 0) {
        butClause = "but there weren't any passed to it";
      } else if (numArgs < paramCount) {
        butClause = 'but only got $numArgs';
      } else {
        butClause = 'but got $numArgs';
      }

      error(
        'to \'${targetFlow.identifier}\' requires $paramCount arguments, $butClause',
      );

      return;
    }

    // Light type-checking for divert target arguments
    for (var ii = 0; ii < paramCount; ++ii) {
      final flowArg = targetFlow.args![ii];
      final divArgExpr = args[ii];

      // Expecting a divert target as an argument, let's do some basic type
      // checking
      if (flowArg.isDivertTarget == true) {
        // Not passing a divert target or any kind of variable reference?
        final varRef = castOrNull<ParsedVariableReference>(divArgExpr);
        if (divArgExpr is! ParsedDivertTarget && varRef == null) {
          error(
            'Target \'${targetFlow.identifier}\' expects a divert target for the parameter named -> ${flowArg.identifier} but saw $divArgExpr',
            divArgExpr,
          );
        } else if (varRef != null) {
          // Passing 'a' instead of '-> a'?
          // i.e. read count instead of divert target
          // Unfortunately have to manually resolve here since we're still in
          // code gen
          final knotCountPath = ParsedPath(varRef.pathIdentifiers);
          final targetForCount = knotCountPath.resolveFromContext(varRef);
          if (targetForCount != null) {
            error(
              'Passing read count of \'${knotCountPath.dotSeparatedComponents}\' instead of a divert target. You probably meant \'$knotCountPath\'',
            );
          }
        }
      }
    }

    return;
  }

  void checkExternalArgumentValidity(ParsedStory context) {
    final externalName = target?.firstComponent;
    final external = context.externals[externalName];
    if (external == null) {
      throw Exception('external not found');
    }

    final externalArgCount = external.argumentNames.length;
    var ownArgCount = 0;
    if (args.isNotEmpty) {
      ownArgCount = args.length;
    }

    if (ownArgCount != externalArgCount) {
      error(
        'incorrect number of arguments sent to external function \'$externalName\'. Expected $externalArgCount but got $ownArgCount',
      );
    }
  }

  @override
  void error(String message, [ParsedObject? source, bool isWarning = false]) {
    // Could be getting an error from a nested Divert
    if (source != null && source != this) {
      super.error(message, source);
      return;
    }

    if (isFunctionCall) {
      super.error('Function call $message', source, isWarning);
    } else {
      super.error('Divert $message', source, isWarning);
    }
  }

  @override
  String toString() {
    var returnString = '';
    if (target != null) {
      returnString += target.toString();
    } else {
      return '-> <empty divert>';
    }

    if (isTunnel) {
      returnString += ' ->';
    }
    if (isFunctionCall) {
      returnString += ' ()';
    }

    return returnString;
  }
}
