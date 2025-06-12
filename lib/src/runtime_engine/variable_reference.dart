import 'package:inkdart/src/runtime_engine/object.dart';

class VariableReference extends Object {
  final String? name;
  String? pathStringForCount;

  VariableReference([this.name]);

  @override
  String toString() => name ?? pathStringForCount ?? '';
}
