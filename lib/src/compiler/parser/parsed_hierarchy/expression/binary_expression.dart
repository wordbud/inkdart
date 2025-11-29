import '../../../../runtime_engine/container.dart';
import '../../../../runtime_engine/native_function_call.dart';
import '../../../../misc_helpers.dart';
import '../story.dart';
import 'expression.dart';
import 'unary_expression.dart';

class ParsedBinaryExpression extends ParsedExpression {
  late final ParsedExpression leftExpression;
  late final ParsedExpression rightExpression;
  String opName;

  ParsedBinaryExpression(
    ParsedExpression left,
    ParsedExpression right,
    this.opName,
  ) : super() {
    leftExpression = addContent<ParsedExpression>(left) as ParsedExpression;
    rightExpression = addContent<ParsedExpression>(right) as ParsedExpression;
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
  void resolveReferences(ParsedStory context) {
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
      final leftUnary = castOrNull<ParsedUnaryExpression>(leftExpression);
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
