import '../../../runtime_engine/object.dart';
import '../../../runtime_engine/value.dart';
import 'object.dart';

class ParsedText extends ParsedObject {
  //----------------------------
  // INSTANCE VARIABLES

  String text;

  //----------------------------
  // CONSTRUCTORS

  ParsedText(this.text) : super();

  //----------------------------
  // GETTERS & SETTERS

  @override
  String get typeName => 'Text';

  //----------------------------
  // PUBLIC METHODS

  @override
  RuntimeObject? generateRuntimeObject() => RuntimeStringValue(text);

  @override
  String toString() => text;
}
