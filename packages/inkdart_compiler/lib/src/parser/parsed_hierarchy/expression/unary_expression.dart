import 'package:inkdart_runtime/src/container.dart';
import 'package:inkdart_runtime/src/native_function_call.dart';
import 'package:inkdart_runtime/src/misc_helpers.dart';
import 'expression.dart';
import 'number_expression.dart';

class ParsedUnaryExpression extends ParsedExpression {
  //----------------------------
  // INSTANCE VARIABLES

  late final ParsedExpression innerExpression;
  final String op;

  //----------------------------
  // CONSTRUCTORS

  ParsedUnaryExpression(ParsedExpression inner, this.op) : super() {
    innerExpression = addContent<ParsedExpression>(inner) as ParsedExpression;
  }

  //----------------------------
  // GETTERS & SETTERS

  String get nativeNameForOp {
    // Replace "-" with "_" to make it unique (compared to subtraction)
    if (op == '-') {
      return '_';
    } else if (op == 'not') {
      return '!';
    }

    return op;
  }

  @override
  String get typeName => 'UnaryExpression';

  //----------------------------
  // STATIC METHODS

  // Attempt to flatten inner expression immediately
  // e.g. convert (-(5)) into (-5)
  static ParsedExpression withInner(ParsedExpression inner, String op) {
    final innerNumber = castOrNull<ParsedNumberExpression>(inner);

    if (innerNumber != null) {
      if (op == '-') {
        if (innerNumber.isInt()) {
          return ParsedNumberExpression(-(innerNumber.value as int), 'int');
        } else if (innerNumber.isFloat()) {
          return ParsedNumberExpression(
            -(innerNumber.value as double),
            'float',
          );
        }
      } else if (op == '!' || op == 'not') {
        if (innerNumber.isInt()) {
          return ParsedNumberExpression(
            (innerNumber.value as int) == 0,
            'bool',
          );
        } else if (innerNumber.isFloat()) {
          return ParsedNumberExpression(
            (innerNumber.value as double) == 0.0,
            'bool',
          );
        } else if (innerNumber.isBool()) {
          return ParsedNumberExpression(!(innerNumber.value as bool), 'bool');
        }
      }

      throw Exception('Unexpected operation or number type');
    }

    // Normal fallback
    final unary = ParsedUnaryExpression(inner, op);

    return unary;
  }

  //----------------------------
  // PUBLIC METHODS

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
