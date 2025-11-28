import '../../../../runtime_engine/object.dart' as runtime;
import '../../../../runtime_engine/value.dart';
import 'object.dart';

class Text extends ParsedObject {
  String text;

  Text(this.text) : super();

  @override
  String get typeName => 'Text';

  @override
  RuntimeObject? generateRuntimeObject() => RuntimeStringValue(text);

  @override
  String toString() => text;
}

