import '../../../../runtime_engine/container.dart';
import '../../../../runtime_engine/native_function_call.dart';
import '../../../../misc_helpers.dart';
import 'expression.dart';
import 'number_expression.dart';

class UnaryExpression extends Expression {
  String get nativeNameForOp {
    // Replace "-" with "_" to make it unique (compared to subtraction)
    if (op == '-') {
      return '_';
    } else if (op == 'not') {
      return '!';
    }

    return op;
  }

  late final Expression innerExpression;
  final String op;

  // Attempt to flatten inner expression immediately
  // e.g. convert (-(5)) into (-5)
  static Expression withInner(Expression inner, String op) {
    final innerNumber = castOrNull<NumberExpression>(inner);

    if (innerNumber != null) {
      if (op == '-') {
        if (innerNumber.isInt()) {
          return NumberExpression(-(innerNumber.value as int), 'int');
        } else if (innerNumber.isFloat()) {
          return NumberExpression(-(innerNumber.value as double), 'float');
        }
      } else if (op == '!' || op == 'not') {
        if (innerNumber.isInt()) {
          return NumberExpression((innerNumber.value as int) == 0, 'bool');
        } else if (innerNumber.isFloat()) {
          return NumberExpression((innerNumber.value as double) == 0.0, 'bool');
        } else if (innerNumber.isBool()) {
          return NumberExpression(!(innerNumber.value as bool), 'bool');
        }
      }

      throw Exception('Unexpected operation or number type');
    }

    // Normal fallback
    final unary = UnaryExpression(inner, op);

    return unary;
  }

  UnaryExpression(Expression inner, this.op) : super() {
    innerExpression = addContent<Expression>(inner) as Expression;
  }

  @override
  String get typeName => 'UnaryExpression';

  @override
  void generateIntoContainer(RuntimeContainer container) {
    innerExpression.generateIntoContainer(container);
    container.addContentObj(
      RuntimeNativeFunctionCall.callWithName(nativeNameForOp),
    );
  }

  @override
  String toString() => '$nativeNameForOp$innerExpression';
}
