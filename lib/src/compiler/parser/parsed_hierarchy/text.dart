import '../../../runtime_engine/object.dart';
import '../../../runtime_engine/value.dart';
import 'object.dart';

class ParsedText extends ParsedObject {
  String text;

  ParsedText(this.text) : super();

  @override
  String get typeName => 'Text';

  @override
  RuntimeObject? generateRuntimeObject() => RuntimeStringValue(text);

  @override
  String toString() => text;
}
