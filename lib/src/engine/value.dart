import 'package:inkdart/src/engine/object.dart';

class Value extends Object {
  final dynamic value;

  Value(this.value);

  static Value create(dynamic val) {
    if (val is bool) return BoolValue(val);
    if (val is int) return IntValue(val);
    if (val is double) return FloatValue(val);
    throw Exception("Invalid value type: ${val.runtimeType}");
  }
}

class BoolValue extends Value {
  BoolValue(bool value) : super(value);
}

class IntValue extends Value {
  IntValue(int value) : super(value);
}

class FloatValue extends Value {
  FloatValue(double value) : super(value);
}

class StringValue extends Value {
  final bool isNewline;

  StringValue(String value, {this.isNewline = false}) : super(value);
}

class DivertTargetValue extends Value {
  DivertTargetValue(Path value) : super(value);
}

class VariablePointerValue extends Value {
  int contextIndex = 0;

  VariablePointerValue(String value) : super(value);
}
