import 'identifier.dart';

class Argument {
  Identifier? identifier;
  bool? isByReference;
  bool? isDivertTarget;

  Argument([
    this.identifier,
    this.isByReference,
    this.isDivertTarget,
  ]);

  String get typeName => 'Argument';
}

