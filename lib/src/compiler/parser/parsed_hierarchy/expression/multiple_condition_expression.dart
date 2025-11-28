import '../../../../runtime_engine/container.dart';
import '../../../../runtime_engine/native_function_call.dart';
import 'expression.dart';

class MultipleConditionExpression extends Expression {
  List<Expression> get subExpressions => content.cast<Expression>();

  MultipleConditionExpression(List<Expression> conditionExpressions)
      : super() {
    addContent(conditionExpressions);
  }

  @override
  String get typeName => 'MultipleConditionExpression';

  @override
  void generateIntoContainer(RuntimeContainer container) {
    //    A && B && C && D
    // => (((A B &&) C &&) D &&) etc
    var isFirst = true;
    for (final conditionExpr in subExpressions) {
      conditionExpr.generateIntoContainer(container);

      if (!isFirst) {
        container.addContent(RuntimeNativeFunctionCall.callWithName('&&'));
      }

      isFirst = false;
    }
  }
}

