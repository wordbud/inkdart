import 'package:inkdart/src/runtime_engine/object.dart';
import 'package:inkdart/src/runtime_engine/value_type.dart';

abstract class Value<T> {
  final T value;
  final ValueType valueType;
  final Object valueObject;

  Value(this.value, this.valueType, this.valueObject);

  bool get isTruthy {
    if (valueType == ValueType.int_) {
      return (value as int) != 0;
    } else if (valueType == ValueType.float) {
      return (value as double) != 0.0;
    } else if (valueType == ValueType.string) {
      return (value as String).isNotEmpty;
    } else if (valueType == ValueType.list) {
      return (value as dynamic).length > 0;
    }
    return false;
  }

  Value cast(ValueType targetType) {
    if (valueType == targetType) return this;

    switch (targetType) {
      case ValueType.int_:
        if (valueType == ValueType.float) {
          return Value.create((value as double).toInt());
        }
        break;
      case ValueType.float:
        if (valueType == ValueType.int_) {
          return Value.create((value as int).toDouble());
        }
        break;
      case ValueType.string:
        return Value.create(value.toString());
      default:
        throw Exception('Cannot cast from $valueType to $targetType');
    }

    throw Exception('Cannot cast from $valueType to $targetType');
  }

  static Value create<T>(T value) {
    if (value is int) {
      return IntValue(value);
    } else if (value is double) {
      return FloatValue(value);
    } else if (value is String) {
      return StringValue(value);
    } else if (value is Path) {
      return DivertTargetValue(value);
    } else if (value is InkList) {
      return ListValue(value);
    } else if (value is bool) {
      return BoolValue(value);
    }
    throw Exception('Cannot create Value from ${value.runtimeType}');
  }
}

class IntValue extends Value<int> {
  IntValue(int value) : super(value, ValueType.int_, value);
}

class FloatValue extends Value<double> {
  FloatValue(double value) : super(value, ValueType.float, value);
}

class StringValue extends Value<String> {
  StringValue(String value) : super(value, ValueType.string, value);
}

class DivertTargetValue extends Value<Path> {
  DivertTargetValue(Path value) : super(value, ValueType.divertTarget, value);
}

class ListValue extends Value<InkList> {
  ListValue(InkList value) : super(value, ValueType.list, value);
}

class BoolValue extends Value<bool> {
  BoolValue(bool value) : super(value, ValueType.int_, value ? 1 : 0);
}

class Void extends Value<Null> {
  Void() : super(null, ValueType.int_, 0);
}

class VariablePointerValue extends Value<String> {
  int contextIndex = 0;

  VariablePointerValue(String value) : super(value, ValueType.string, value);
}
