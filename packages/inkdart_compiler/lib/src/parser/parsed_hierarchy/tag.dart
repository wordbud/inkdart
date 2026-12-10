import 'package:inkdart_runtime/src/control_command.dart';
import 'package:inkdart_runtime/src/object.dart';
import 'package:inkdart_runtime/src/tag.dart';
import 'object.dart';
import 'wrap.dart';

class ParsedTag extends ParsedObject {
  //----------------------------
  // INSTANCE VARIABLES

  bool isStart;

  //----------------------------
  // CONSTRUCTORS

  ParsedTag(this.isStart) : super();

  //----------------------------
  // GETTERS & SETTERS

  @override
  String get typeName => 'Tag';

  //----------------------------
  // PUBLIC METHODS

  @override
  RuntimeObject? generateRuntimeObject() {
    if (isStart) {
      return RuntimeControlCommand.beginTag();
    } else {
      return RuntimeControlCommand.endTag();
    }
  }

  @override
  String toString() {
    if (isStart) {
      return '#StartTag';
    } else {
      return '#EndTag';
    }
  }
}

class ParsedLegacyTag extends ParsedWrap<RuntimeTag> {
  //----------------------------
  // CONSTRUCTORS

  ParsedLegacyTag(super.tag);

  //----------------------------
  // GETTERS & SETTERS

  @override
  String get typeName => 'Tag';
}
