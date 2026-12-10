import 'package:inkdart_runtime/src/container.dart';
import 'package:inkdart_runtime/src/native_function_call.dart';
import 'expression.dart';

class ParsedMultipleConditionExpression extends ParsedExpression {
  //----------------------------
  // CONSTRUCTORS

  ParsedMultipleConditionExpression(List<ParsedExpression> conditionExpressions)
    : super() {
    addContent(conditionExpressions);
  }

  //----------------------------
  // GETTERS & SETTERS

  List<ParsedExpression> get subExpressions => content.cast<ParsedExpression>();

  @override
  String get typeName => 'MultipleConditionExpression';

  //----------------------------
  // PUBLIC METHODS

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
