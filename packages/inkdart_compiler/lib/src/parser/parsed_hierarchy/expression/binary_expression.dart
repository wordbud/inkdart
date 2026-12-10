import 'package:inkdart_runtime/src/container.dart';
import 'package:inkdart_runtime/src/native_function_call.dart';
import 'package:inkdart_runtime/src/misc_helpers.dart';
import '../story.dart';
import 'expression.dart';
import 'unary_expression.dart';

class ParsedBinaryExpression extends ParsedExpression {
  //----------------------------
  // INSTANCE VARIABLES

  late final ParsedExpression leftExpression;
  late final ParsedExpression rightExpression;
  String opName;

  //----------------------------
  // CONSTRUCTORS

  ParsedBinaryExpression(
    ParsedExpression left,
    ParsedExpression right,
    this.opName,
  ) : super() {
    leftExpression = addContent<ParsedExpression>(left) as ParsedExpression;
    rightExpression = addContent<ParsedExpression>(right) as ParsedExpression;
  }

  //----------------------------
  // GETTERS & SETTERS

  @override
  String get typeName => 'BinaryExpression';

  //----------------------------
  // PUBLIC METHODS

  @override
  void generateIntoContainer(RuntimeContainer container) {
    leftExpression.generateIntoContainer(container);
    rightExpression.generateIntoContainer(container);
    opName = _nativeNameForOp(opName);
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
    if (_nativeNameForOp(opName) == '?') {
      final leftUnary = castOrNull<ParsedUnaryExpression>(leftExpression);
      if (leftUnary != null && (leftUnary.op == 'not' || leftUnary.op == '!')) {
        error(
          'Using \'not\' or \'!\' here negates \'${leftUnary.innerExpression}\' '
          'rather than the result of the \'?\' or \'has\' operator. You need '
          'to add parentheses around the (A ? B) expression.',
        );
      }
    }
  }

  @override
  String toString() => '($leftExpression $opName $rightExpression)';

  //----------------------------
  // PRIVATE METHODS

  String _nativeNameForOp(String opName) {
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
}
