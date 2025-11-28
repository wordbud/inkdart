import '../../../../runtime_engine/container.dart';
import '../../../../runtime_engine/divert.dart' show RuntimeDivert;
import '../../../../runtime_engine/path.dart';
import '../../../../runtime_engine/value.dart';
import '../../../../misc_helpers.dart';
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

class DivertTarget extends Expression {
  RuntimeDivert? _runtimeDivert;
  RuntimeDivert get runtimeDivert {
    if (_runtimeDivert == null) {
      throw Exception();
    }

    return _runtimeDivert!;
  }

  RuntimeDivertTargetValue? _runtimeDivertTargetValue;
  RuntimeDivertTargetValue get runtimeDivertTargetValue {
    if (_runtimeDivertTargetValue == null) {
      throw Exception();
    }

    return _runtimeDivertTargetValue!;
  }

  late final Divert divert;

  DivertTarget(Divert divertParam) : super() {
    divert = addContent<Divert>(divertParam) as Divert;
  }

  @override
  String get typeName => 'DivertTarget';

  @override
  void generateIntoContainer(RuntimeContainer container) {
    divert.generateRuntimeObject();

    _runtimeDivert = divert.runtimeDivert as RuntimeDivert;
    // RuntimeDivertTargetValue requires a RuntimePath parameter
    // We'll set it later in resolveReferences
    _runtimeDivertTargetValue = RuntimeDivertTargetValue(RuntimePath());

    container.addContentObj(runtimeDivertTargetValue);
  }

  @override
  void resolveReferences(Story context) {
    super.resolveReferences(context);

    if (divert.isDone || divert.isEnd) {
      error('Can\'t use -> DONE or -> END as variable divert targets', this);

      return;
    }

    ParsedObject? usageContext = this;
    while (usageContext != null && usageContext is Expression) {
      var badUsage = false;
      var foundUsage = false;

      final usageParent = (usageContext as Expression).parent;
      if (usageParent is BinaryExpression) {
        // Only allowed to compare for equality

        final binaryExprParent = usageParent;
        if (binaryExprParent.opName != '==' &&
            binaryExprParent.opName != '!=') {
          badUsage = true;
        } else {
          if (!(binaryExprParent.leftExpression is DivertTarget ||
              binaryExprParent.leftExpression is VariableReference)) {
            badUsage = true;
          } else if (!(binaryExprParent.rightExpression is DivertTarget ||
              binaryExprParent.rightExpression is VariableReference)) {
            badUsage = true;
          }
        }

        foundUsage = true;
      } else if (usageParent is FunctionCall) {
        final funcCall = usageParent;
        if (!funcCall.isTurnsSince && !funcCall.isReadCount) {
          badUsage = true;
        }

        foundUsage = true;
      } else if (usageParent is Expression) {
        badUsage = true;
        foundUsage = true;
      } else if (usageParent is MultipleConditionExpression) {
        badUsage = true;
        foundUsage = true;
      } else if (usageParent is Choice &&
          (usageParent as Choice).condition == usageContext) {
        badUsage = true;
        foundUsage = true;
      } else if (usageParent is Conditional ||
          usageParent is ConditionalSingleBranch) {
        badUsage = true;
        foundUsage = true;
      }

      if (badUsage) {
        error(
          'Can\'t use a divert target like that. Did you intend to call \'${divert.target}\' as a function: likeThis(), or check the read count: likeThis, with no arrows?',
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
    // ...which means that "blah" is expected to be a literal stitch target rather
    // than a variable name. We can't really intelligently recover from this (e.g. if blah happens to
    // contain a divert target itself) since really we should be generating a variable reference
    // rather than a concrete DivertTarget, so we list it as an error.
    if (runtimeDivert.hasVariableTarget) {
      if (divert.target == null) {
        throw Exception();
      }

      error(
        'Since \'${divert.target!.dotSeparatedComponents}\' is a variable, it shouldn\'t be preceded by \'->\' here.',
      );
    }

    // Main resolve
    if (runtimeDivert.targetPath != null) {
      _runtimeDivertTargetValue!.targetPath = runtimeDivert.targetPath!;
    }

    // Tell hard coded (yet variable) divert targets that they also need to be counted
    // TODO: Only detect DivertTargets that are values rather than being used directly for
    // read or turn counts. Should be able to detect this by looking for other uses of containerForCounting
    final targetContent = divert.targetContent;
    if (targetContent != null) {
      final target = targetContent.containerForCounting;
      if (target != null) {
        // Purpose is known: used directly in TURNS_SINCE(-> divTarg)
        final parentFunc = castOrNull<FunctionCall>(parent);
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
      // Because when generating the parameters for a function
      // to be called, it needs to know ahead of time when
      // compiling whether to pass a variable reference or value.
      //
      final targetFlow = castOrNull<FlowBase>(targetContent);
      if (targetFlow != null && targetFlow.args != null) {
        for (final arg in targetFlow.args!) {
          if (arg.isByReference == true) {
            error(
              'Can\'t store a divert target to a knot or function that has by-reference arguments (\'${targetFlow.identifier}\' has \'ref ${arg.identifier}\').',
            );
          }
        }
      }
    }
  }

  // Equals override necessary in order to check for CONST multiple definition equality
  @override
  bool equals(ParsedObject obj) {
    final otherDivTarget = castOrNull<DivertTarget>(obj);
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
