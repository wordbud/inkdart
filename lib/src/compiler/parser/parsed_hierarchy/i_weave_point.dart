import '../../../runtime_engine/container.dart';
import 'identifier.dart';
import 'object.dart';

abstract class IWeavePoint extends ParsedObject {
  @override
  List<ParsedObject> get content;
  int get indentationDepth;
  String get name;
  Identifier? get identifier;
  RuntimeContainer? get runtimeContainer;
}
