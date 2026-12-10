import 'package:inkdart_runtime/src/debug_metadata.dart';

class ParsedIdentifier {
  //----------------------------
  // INSTANCE VARIABLES

  String name;
  RuntimeDebugMetadata? debugMetadata;

  //----------------------------
  // CONSTRUCTORS

  ParsedIdentifier(this.name) : debugMetadata = null;

  //----------------------------
  // GETTERS & SETTERS

  String get typeName => 'Identifier';

  //----------------------------
  // STATIC METHODS

  static ParsedIdentifier done() {
    return ParsedIdentifier('DONE');
  }

  //----------------------------
  // PUBLIC METHODS

  @override
  String toString() => name.isNotEmpty ? name : 'undefined identifer';
}
