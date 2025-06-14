import 'object.dart';

/// The value to be assigned is popped off the evaluation stack, so no need to keep it here
class VariableAssignment extends RuntimeObject {
  String? variableName;
  bool isNewDeclaration;
  bool isGlobal = false;

  VariableAssignment(this.variableName, this.isNewDeclaration);

  /// Default constructor for serialization
  VariableAssignment.empty() : isNewDeclaration = false;

  @override
  String toString() {
    return "VarAssign to $variableName";
  }
}
