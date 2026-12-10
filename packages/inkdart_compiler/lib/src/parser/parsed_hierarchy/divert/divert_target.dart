import 'package:inkdart_runtime/src/container.dart';
import 'package:inkdart_runtime/src/divert.dart';
import 'package:inkdart_runtime/src/path.dart';
import 'package:inkdart_runtime/src/value.dart';
import 'package:inkdart_runtime/src/misc_helpers.dart';
import '../choice.dart';
import '../conditional/conditional.dart';
import '../conditional/conditional_single_branch.dart';
import '../expression/binary_expression.dart';
import '../expression/expression.dart';
import '../expression/multiple_condition_expression.dart';
import '../flow/flow_base.dart';
import '../function_call.dart';
import '../object.dart';
import '../story.dart';
import '../variable/variable_reference.dart';
import 'divert.dart';

class ParsedDivertTarget extends ParsedExpression {
  //----------------------------
  // INSTANCE VARIABLES

  RuntimeDivert? _runtimeDivert;
  RuntimeDivertTargetValue? _runtimeDivertTargetValue;
  late final ParsedDivert divert;

  //----------------------------
  // CONSTRUCTORS

  ParsedDivertTarget(ParsedDivert divertParam) : super() {
    divert = addContent<ParsedDivert>(divertParam) as ParsedDivert;
  }

  //----------------------------
  // GETTERS & SETTERS

  RuntimeDivert get runtimeDivert {
    if (_runtimeDivert == null) {
      throw Exception();
    }

    return _runtimeDivert!;
  }

  RuntimeDivertTargetValue get runtimeDivertTargetValue {
    if (_runtimeDivertTargetValue == null) {
      throw Exception();
    }

    return _runtimeDivertTargetValue!;
  }

  @override
  String get typeName => 'DivertTarget';

  //----------------------------
  // PUBLIC METHODS

  @override
  void generateIntoContainer(RuntimeContainer container) {
    divert.generateRuntimeObject();

    _runtimeDivert = divert.runtimeDivert;
    // RuntimeDivertTargetValue requires a RuntimePath parameter
    // We'll set it later in resolveReferences
    _runtimeDivertTargetValue = RuntimeDivertTargetValue(RuntimePath());

    container.addContentObj(runtimeDivertTargetValue);
  }

  @override
  void resolveReferences(ParsedStory context) {
    super.resolveReferences(context);

    if (divert.isDone || divert.isEnd) {
      error('Can\'t use -> DONE or -> END as variable divert targets', this);

      return;
    }

    ParsedObject? usageContext = this;
    while (usageContext != null && usageContext is ParsedExpression) {
      var badUsage = false;
      var foundUsage = false;

      final usageParent = (usageContext).parent;
      if (usageParent is ParsedBinaryExpression) {
        // Only allowed to compare for equality

        final binaryExprParent = usageParent;
        if (binaryExprParent.opName != '==' &&
            binaryExprParent.opName != '!=') {
          badUsage = true;
        } else {
          if (!(binaryExprParent.leftExpression is ParsedDivertTarget ||
              binaryExprParent.leftExpression is ParsedVariableReference)) {
            badUsage = true;
          } else if (!(binaryExprParent.rightExpression is ParsedDivertTarget ||
              binaryExprParent.rightExpression is ParsedVariableReference)) {
            badUsage = true;
          }
        }

        foundUsage = true;
      } else if (usageParent is ParsedFunctionCall) {
        final funcCall = usageParent;
        if (!funcCall.isTurnsSince && !funcCall.isReadCount) {
          badUsage = true;
        }

        foundUsage = true;
      } else if (usageParent is ParsedExpression) {
        badUsage = true;
        foundUsage = true;
      } else if (usageParent is ParsedMultipleConditionExpression) {
        badUsage = true;
        foundUsage = true;
      } else if (usageParent is ParsedChoice &&
          (usageParent).condition == usageContext) {
        badUsage = true;
        foundUsage = true;
      } else if (usageParent is ParsedConditional ||
          usageParent is ParsedConditionalSingleBranch) {
        badUsage = true;
        foundUsage = true;
      }

      if (badUsage) {
        error(
          'Can\'t use a divert target like that. Did you intend to call '
          '\'${divert.target}\' as a function: likeThis(), or check the '
          'read count: likeThis, with no arrows?',
          this,
        );
      }

      if (foundUsage) {
        break;
      }

      usageContext = usageParent;
    }

    // Example ink for this case:
    //
    //     VAR x = -> blah
    //
    // ...which means that "blah" is expected to be a literal stitch target
    // rather than a variable name. We can't really intelligently recover
    // from this (e.g. if blah happens to contain a divert target itself)
    // since really we should be generating a variable reference rather
    // than a concrete DivertTarget, so we list it as an error.
    if (runtimeDivert.hasVariableTarget) {
      if (divert.target == null) {
        throw Exception();
      }

      error(
        'Since \'${divert.target!.dotSeparatedComponents}\' is a variable, '
        'it shouldn\'t be preceded by \'->\' here.',
      );
    }

    // Main resolve
    if (runtimeDivert.targetPath != null) {
      _runtimeDivertTargetValue!.targetPath = runtimeDivert.targetPath!;
    }

    // Tell hard coded (yet variable) divert targets that they also need
    // to be counted. INK-TODO: Only detect DivertTargets that are values
    // rather than being used directly for read or turn counts. Should be
    // able to detect this by looking for other uses of
    // containerForCounting
    final targetContent = divert.targetContent;
    if (targetContent != null) {
      final target = targetContent.containerForCounting;
      if (target != null) {
        // Purpose is known: used directly in TURNS_SINCE(-> divTarg)
        final parentFunc = castOrNull<ParsedFunctionCall>(parent);
        if (parentFunc != null && parentFunc.isTurnsSince) {
          target.turnIndexShouldBeCounted = true;
        } else {
          // Unknown purpose, count everything
          target.visitsShouldBeCounted = true;
          target.turnIndexShouldBeCounted = true;
        }
      }

      // Unfortunately not possible:
      // https://github.com/inkle/ink/issues/538
      //
      // VAR func = -> double
      //
      // === function double(ref x)
      //    ~ x = x * 2
      //
      // Because when generating the parameters for a function to be called,
      // it needs to know ahead of time when compiling whether to pass a
      // variable reference or value.
      //
      final targetFlow = castOrNull<ParsedFlowBase>(targetContent);
      if (targetFlow != null && targetFlow.args != null) {
        for (final arg in targetFlow.args!) {
          if (arg.isByReference == true) {
            error(
              'Can\'t store a divert target to a knot or function that has '
              'by-reference arguments (\'${targetFlow.identifier}\' has '
              '\'ref ${arg.identifier}\').',
            );
          }
        }
      }
    }
  }

  // Equals override necessary in order to check for CONST multiple definition
  // equality
  @override
  bool equals(ParsedObject obj) {
    final otherDivTarget = castOrNull<ParsedDivertTarget>(obj);
    if (otherDivTarget == null ||
        divert.target == null ||
        otherDivTarget.divert.target == null) {
      return false;
    }

    final targetStr = divert.target!.dotSeparatedComponents;
    final otherTargetStr = otherDivTarget.divert.target!.dotSeparatedComponents;

    return targetStr == otherTargetStr;
  }
}
