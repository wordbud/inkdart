import 'package:inkdart_runtime/src/i_named_content.dart';
import 'package:inkdart_runtime/src/object.dart';
import '../identifier.dart';
import '../object.dart';

class ParsedExternalDeclaration extends ParsedObject
    implements RuntimeINamedContent {
  //----------------------------
  // INSTANCE VARIABLES

  final ParsedIdentifier _identifier;
  final List<String> argumentNames;

  //----------------------------
  // CONSTRUCTORS

  ParsedExternalDeclaration(this._identifier, this.argumentNames) : super();

  //----------------------------
  // GETTERS & SETTERS

  @override
  String get name => _identifier.name;

  @override
  bool get hasValidName => name.isNotEmpty;

  @override
  String get typeName => 'EXTERNAL';

  //----------------------------
  // PUBLIC METHODS

  @override
  RuntimeObject? generateRuntimeObject() {
    story.addExternal(this);

    // No runtime code exists for an external, only metadata
    return null;
  }

  @override
  String toString() => 'EXTERNAL ${_identifier.name}';
}
