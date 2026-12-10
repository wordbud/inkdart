import 'package:inkdart_runtime/src/container.dart';
import 'package:inkdart_runtime/src/value.dart';
import 'package:inkdart_runtime/src/misc_helpers.dart';
import '../object.dart';
import 'expression.dart';

// This class is named Number in the C# codebase but this conflict with
// the built-in Number class
class ParsedNumberExpression extends ParsedExpression {
  //----------------------------
  // INSTANCE VARIABLES

  final Object value; // number | boolean
  final String _subtype; // "int" | "float" | "bool"

  //----------------------------
  // CONSTRUCTORS

  ParsedNumberExpression(this.value, this._subtype) : super() {
    if ((value is num && !(value as num).isNaN) || value is bool) {
      // Valid
    } else {
      throw Exception('Unexpected object type in NumberExpression.');
    }
  }

  //----------------------------
  // GETTERS & SETTERS

  @override
  String get typeName => 'Number';

  //----------------------------
  // PUBLIC METHODS

  bool isInt() => _subtype == 'int';
  bool isFloat() => _subtype == 'float';
  bool isBool() => _subtype == 'bool';

  @override
  void generateIntoContainer(RuntimeContainer container) {
    if (isInt()) {
      container.addContentObj(RuntimeIntValue(value as int));
    } else if (isFloat()) {
      container.addContentObj(RuntimeFloatValue(value as double));
    } else if (isBool()) {
      container.addContentObj(RunimteBoolValue(value as bool));
    }
  }

  @override
  String toString() => value.toString();

  @override
  bool equals(ParsedObject obj) {
    final numberExpression = castOrNull<ParsedNumberExpression>(obj);
    if (numberExpression == null) return false;

    return numberExpression._subtype == _subtype &&
        numberExpression.value == value;
  }
}
