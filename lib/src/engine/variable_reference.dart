import 'package:inkdart/src/engine/object.dart';

class VariableReference extends Object {
  final String? name;
  String? pathStringForCount;

  VariableReference([this.name]);

  @override
  String toString() => name ?? pathStringForCount ?? '';
}
