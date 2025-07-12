import 'object.dart';

/// The value to be assigned is popped off the evaluation stack, so no need
/// to keep it here
class RuntimeVariableAssignment extends RuntimeObject {
  String? variableName;
  bool isNewDeclaration;
  bool isGlobal = false;

  RuntimeVariableAssignment(this.variableName, this.isNewDeclaration);

  /// Default constructor for serialization
  RuntimeVariableAssignment.empty() : isNewDeclaration = false;

  @override
  String toString() {
    return "VarAssign to $variableName";
  }
}
