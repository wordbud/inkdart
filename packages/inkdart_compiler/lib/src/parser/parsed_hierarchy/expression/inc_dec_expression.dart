import 'package:inkdart_runtime/src/container.dart';
import 'package:inkdart_runtime/src/native_function_call.dart';
import 'package:inkdart_runtime/src/value.dart';
import 'package:inkdart_runtime/src/variable_assignment.dart';
import 'package:inkdart_runtime/src/variable_reference.dart';
import '../content_list.dart';
import '../flow/flow_base.dart';
import '../identifier.dart';
import '../story.dart';
import '../weave.dart';
import 'expression.dart';

class ParsedIncDecExpression extends ParsedExpression {
  //----------------------------
  // INSTANCE VARIABLES

  RuntimeVariableAssignment? _runtimeAssignment;
  final ParsedIdentifier? _varIdentifier;
  late final bool _isInc;
  ParsedExpression? _expression;

  //----------------------------
  // CONSTRUCTORS

  ParsedIncDecExpression(
    this._varIdentifier,
    Object isIncOrExpression, [
    bool? isInc,
  ]) : super() {
    if (isIncOrExpression is ParsedExpression) {
      _expression = isIncOrExpression;
      addContent(_expression!);
      _isInc = isInc ?? false;
    } else {
      _isInc = isIncOrExpression as bool;
    }
  }

  //----------------------------
  // GETTERS & SETTERS

  @override
  String get typeName => 'IncDecExpression';

  String get incrementDecrementWord => _isInc ? 'increment' : 'decrement';

  //----------------------------
  // PUBLIC METHODS

  @override
  void generateIntoContainer(RuntimeContainer container) {
    // x = x + y
    // ^^^ ^ ^ ^
    //  4  1 3 2
    // Reverse polish notation: (x 1 +) (assign to x)

    // 1.
    container.addContentObj(RuntimeVariableReference(_varIdentifier?.name));

    // 2.
    // - Expression used in the form ~ x += y
    // - Simple version: ~ x++
    if (_expression != null) {
      _expression!.generateIntoContainer(container);
    } else {
      container.addContentObj(RuntimeIntValue(1));
    }

    // 3.
    container.addContentObj(
      RuntimeNativeFunctionCall.callWithName(_isInc ? '+' : '-'),
    );

    // 4.
    _runtimeAssignment = RuntimeVariableAssignment(_varIdentifier?.name, false);
    container.addContentObj(_runtimeAssignment!);
  }

  @override
  void resolveReferences(ParsedStory context) {
    super.resolveReferences(context);

    final varResolveResult = context.resolveVariableWithName(
      _varIdentifier?.name ?? '',
      this,
    );

    if (!varResolveResult.found) {
      error(
        'variable for $incrementDecrementWord could not be found: '
        '\'$_varIdentifier\' after searching: {this.descriptionOfScope}',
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

  @override
  String toString() {
    if (_expression != null) {
      return '${_varIdentifier?.name}${_isInc ? ' += ' : ' -= '}$_expression';
    }

    return '${_varIdentifier?.name}${_isInc ? '++' : '--'}';
  }
}
