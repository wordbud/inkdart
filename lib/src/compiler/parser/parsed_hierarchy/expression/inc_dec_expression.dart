import '../../../../runtime_engine/container.dart';
import '../../../../runtime_engine/native_function_call.dart';
import '../../../../runtime_engine/value.dart';
import '../../../../runtime_engine/variable_assignment.dart'
    show RuntimeVariableAssignment;
import '../../../../runtime_engine/variable_reference.dart'
    show RuntimeVariableReference;
import '../content_list.dart';
import '../flow/flow_base.dart';
import '../identifier.dart';
import '../story.dart';
import '../weave.dart';
import 'expression.dart';

class ParsedIncDecExpression extends ParsedExpression {
  RuntimeVariableAssignment? _runtimeAssignment;

  final ParsedIdentifier? varIdentifier;
  late final bool isInc;
  ParsedExpression? expression;

  ParsedIncDecExpression(
    this.varIdentifier,
    Object isIncOrExpression, [
    bool? isInc,
  ]) : super() {
    if (isIncOrExpression is ParsedExpression) {
      expression = isIncOrExpression;
      addContent(expression!);
      this.isInc = isInc ?? false;
    } else {
      this.isInc = isIncOrExpression as bool;
    }
  }

  @override
  String get typeName => 'IncDecExpression';

  @override
  void generateIntoContainer(RuntimeContainer container) {
    // x = x + y
    // ^^^ ^ ^ ^
    //  4  1 3 2
    // Reverse polish notation: (x 1 +) (assign to x)

    // 1.
    container.addContentObj(RuntimeVariableReference(varIdentifier?.name));

    // 2.
    // - Expression used in the form ~ x += y
    // - Simple version: ~ x++
    if (expression != null) {
      expression!.generateIntoContainer(container);
    } else {
      container.addContentObj(RuntimeIntValue(1));
    }

    // 3.
    container.addContentObj(
      RuntimeNativeFunctionCall.callWithName(isInc ? '+' : '-'),
    );

    // 4.
    _runtimeAssignment = RuntimeVariableAssignment(varIdentifier?.name, false);
    container.addContentObj(_runtimeAssignment!);
  }

  @override
  void resolveReferences(ParsedStory context) {
    super.resolveReferences(context);

    final varResolveResult = context.resolveVariableWithName(
      varIdentifier?.name ?? '',
      this,
    );

    if (!varResolveResult.found) {
      error(
        'variable for $incrementDecrementWord could not be found: \'$varIdentifier\' after searching: {this.descriptionOfScope}',
      );
    }

    if (_runtimeAssignment == null) {
      throw Exception();
    }

    _runtimeAssignment!.isGlobal = varResolveResult.isGlobal;

    if (parent is! ParsedWeave &&
        parent is! ParsedFlowBase &&
        parent is! ParsedContentList) {
      error('Can\'t use $incrementDecrementWord as sub-expression');
    }
  }

  String get incrementDecrementWord => isInc ? 'increment' : 'decrement';

  @override
  String toString() {
    if (expression != null) {
      return '${varIdentifier?.name}${isInc ? ' += ' : ' -= '}$expression';
    }

    return '${varIdentifier?.name}${isInc ? '++' : '--'}';
  }
}
