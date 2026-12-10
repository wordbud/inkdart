import 'package:inkdart_runtime/src/container.dart';
import 'identifier.dart';
import 'object.dart';

abstract class ParsedIWeavePoint extends ParsedObject {
  //----------------------------
  // GETTERS & SETTERS

  @override
  List<ParsedObject> get content;

  int get indentationDepth;
  String get name;
  ParsedIdentifier? get identifier;
  RuntimeContainer? get runtimeContainer;
}
