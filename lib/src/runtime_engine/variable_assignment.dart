import 'package:inkdart/src/runtime_engine/object.dart';

class VariableAssignment extends Object {
  final String variableName;
  final bool isNewDeclaration;
  bool isGlobal = false;

  VariableAssignment(this.variableName, this.isNewDeclaration);
}
