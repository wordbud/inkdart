import 'package:inkdart/src/engine/object.dart';

class NativeFunctionCall extends Object {
  final String name;

  NativeFunctionCall(this.name);

  static bool callExistsWithName(String name) {
    // TODO: Implement actual function name checking
    return true;
  }

  static NativeFunctionCall callWithName(String name) {
    return NativeFunctionCall(name);
  }
}
