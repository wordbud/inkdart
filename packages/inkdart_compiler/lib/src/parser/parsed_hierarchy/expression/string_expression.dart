import 'package:inkdart_runtime/src/container.dart';
import 'package:inkdart_runtime/src/control_command.dart';
import 'package:inkdart_runtime/src/misc_helpers.dart';
import '../object.dart';
import '../text.dart';
import 'expression.dart';

class ParsedStringExpression extends ParsedExpression {
  //----------------------------
  // CONSTRUCTORS

  ParsedStringExpression(List<ParsedObject> content) : super() {
    addContent(content);
  }

  //----------------------------
  // GETTERS & SETTERS

  bool get isSingleString {
    if (content.length != 1) {
      return false;
    }

    final c = content[0];
    if (c is! ParsedText) {
      return false;
    }

    return true;
  }

  @override
  String get typeName => 'String';

  //----------------------------
  // PUBLIC METHODS

  @override
  void generateIntoContainer(RuntimeContainer container) {
    container.addContentObj(RuntimeControlCommand.beginString());

    for (final c in content) {
      container.addContentObj(c.runtimeObject);
    }

    container.addContentObj(RuntimeControlCommand.endString());
  }

  @override
  String toString() {
    var sb = '';
    for (final c in content) {
      sb += c.toString();
    }

    return sb;
  }

  // Equals override necessary in order to check for CONST multiple
  // definition equality
  @override
  bool equals(ParsedObject obj) {
    final otherStr = castOrNull<ParsedStringExpression>(obj);
    if (otherStr == null) {
      return false;
    }

    // Can only compare direct equality on single strings rather than
    // complex string expressions that contain dynamic logic
    if (!isSingleString || !otherStr.isSingleString) {
      return false;
    }

    final thisTxt = toString();
    final otherTxt = otherStr.toString();
    return thisTxt == otherTxt;
  }
}
