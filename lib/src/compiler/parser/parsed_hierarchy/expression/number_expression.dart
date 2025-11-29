import '../../../../runtime_engine/container.dart';
import '../../../../runtime_engine/value.dart';
import '../../../../misc_helpers.dart';
import '../object.dart';
import 'expression.dart';

// This class is named Number in the C# codebase
// but this conflict with the built-in Number class
class ParsedNumberExpression extends ParsedExpression {
  final Object value; // number | boolean
  final String subtype; // "int" | "float" | "bool"

  ParsedNumberExpression(this.value, this.subtype) : super() {
    if ((value is num && !(value as num).isNaN) || value is bool) {
      // Valid
    } else {
      throw Exception('Unexpected object type in NumberExpression.');
    }
  }

  @override
  String get typeName => 'Number';

  bool isInt() => subtype == 'int';

  bool isFloat() => subtype == 'float';

  bool isBool() => subtype == 'bool';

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

    return numberExpression.subtype == subtype &&
        numberExpression.value == value;
  }
}
