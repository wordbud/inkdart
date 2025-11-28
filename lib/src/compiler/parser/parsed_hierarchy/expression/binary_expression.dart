import '../../../../runtime_engine/container.dart';
import '../../../../runtime_engine/native_function_call.dart';
import '../../../../misc_helpers.dart';
import '../story.dart';
import 'expression.dart';
import 'unary_expression.dart';

class BinaryExpression extends Expression {
  late final Expression leftExpression;
  late final Expression rightExpression;
  String opName;

  BinaryExpression(Expression left, Expression right, this.opName) : super() {
    leftExpression = addContent<Expression>(left) as Expression;
    rightExpression = addContent<Expression>(right) as Expression;
  }

  @override
  String get typeName => 'BinaryExpression';

  @override
  void generateIntoContainer(RuntimeContainer container) {
    leftExpression.generateIntoContainer(container);
    rightExpression.generateIntoContainer(container);
    opName = nativeNameForOp(opName);
    container.addContentObj(RuntimeNativeFunctionCall.callWithName(opName));
  }

  @override
  void resolveReferences(Story context) {
    super.resolveReferences(context);

    // Check for the following case:
    //
    //    (not A) ? B
    //
    // Since this easy to accidentally do:
    //
    //    not A ? B
    //
    // when you intend:
    //
    //    not (A ? B)
    if (nativeNameForOp(opName) == '?') {
      final leftUnary = castOrNull<UnaryExpression>(leftExpression);
      if (leftUnary != null && (leftUnary.op == 'not' || leftUnary.op == '!')) {
        error(
          'Using \'not\' or \'!\' here negates \'${leftUnary.innerExpression}\' rather than the result of the \'?\' or \'has\' operator. You need to add parentheses around the (A ? B) expression.',
        );
      }
    }
  }

  String nativeNameForOp(String opName) {
    if (opName == 'and') {
      return '&&';
    } else if (opName == 'or') {
      return '||';
    } else if (opName == 'mod') {
      return '%';
    } else if (opName == 'has') {
      return '?';
    } else if (opName == 'hasnt') {
      return '!?';
    }

    return opName;
  }

  @override
  String toString() => '($leftExpression $opName $rightExpression)';
}
