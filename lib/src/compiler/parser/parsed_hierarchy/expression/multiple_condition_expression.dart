import '../../../../runtime_engine/container.dart';
import '../../../../runtime_engine/native_function_call.dart';
import 'expression.dart';

class ParsedMultipleConditionExpression extends ParsedExpression {
  List<ParsedExpression> get subExpressions => content.cast<ParsedExpression>();

  ParsedMultipleConditionExpression(List<ParsedExpression> conditionExpressions)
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
        container.addContentObj(RuntimeNativeFunctionCall.callWithName('&&'));
      }

      isFirst = false;
    }
  }
}
