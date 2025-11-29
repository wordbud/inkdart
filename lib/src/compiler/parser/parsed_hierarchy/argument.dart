import 'identifier.dart';

class ParsedArgument {
  ParsedIdentifier? identifier;
  bool? isByReference;
  bool? isDivertTarget;

  ParsedArgument([this.identifier, this.isByReference, this.isDivertTarget]);

  String get typeName => 'Argument';
}
