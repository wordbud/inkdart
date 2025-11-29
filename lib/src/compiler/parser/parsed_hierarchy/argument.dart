import 'identifier.dart';

class ParsedArgument {
  //----------------------------
  // INSTANCE VARIABLES

  ParsedIdentifier? identifier;
  bool? isByReference;
  bool? isDivertTarget;

  //----------------------------
  // CONSTRUCTORS

  ParsedArgument([this.identifier, this.isByReference, this.isDivertTarget]);

  //----------------------------
  // GETTERS & SETTERS

  String get typeName => 'Argument';
}
