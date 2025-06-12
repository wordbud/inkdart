import 'package:inkdart/src/runtime_engine/path.dart';
import 'package:inkdart/src/runtime_engine/ink_list.dart';
import 'package:inkdart/src/runtime_engine/story_exception.dart';

// Order is significant for type coercion.
// If types aren't directly compatible for an operation,
// they're coerced to the same type, downward.
// Higher value types "infect" an operation.
enum ValueType {
  // Bool is new addition, keep enum values the same, with Int==0, Float==1 etc,
  // but for coercion rules, we want to keep bool with a lower value than Int
  // so that it converts in the right direction
  bool(-1),
  // Used in coercion
  int_(0),
  float(1),
  list(2),
  string(3),

  // Not used for coercion described above
  divertTarget(4),
  variablePointer(5);

  final int value;
  const ValueType(this.value);
}

abstract class Value {
  ValueType get valueType;
  bool get isTruthy;
  dynamic get valueObject;

  Value cast(ValueType newType);

  static Value? create(dynamic val) {
    if (val is double) {
      val = val.toDouble();
    }

    if (val is bool) {
      return BoolValue(val);
    } else if (val is int) {
      return IntValue(val);
    } else if (val is double) {
      return FloatValue(val.toDouble());
    } else if (val is String) {
      return StringValue(val);
    } else if (val is Path) {
      return DivertTargetValue(val);
    } else if (val is InkList) {
      return ListValue.fromList(val);
    }

    return null;
  }

  Object copy() {
    return create(valueObject)!;
  }

  StoryException badCastException(ValueType targetType) {
    return StoryException.withMessage(
      "Can't cast $valueObject from $valueType to $targetType",
    );
  }
}

abstract class ValueGeneric<T> extends Value {
  T value;

  ValueGeneric(this.value);

  @override
  dynamic get valueObject => value;

  @override
  String toString() => value.toString();
}

class BoolValue extends ValueGeneric<bool> {
  BoolValue(bool boolVal) : super(boolVal);
  BoolValue.empty() : this(false);

  @override
  ValueType get valueType => ValueType.bool;

  @override
  bool get isTruthy => value;

  @override
  Value cast(ValueType newType) {
    if (newType == valueType) {
      return this;
    }

    if (newType == ValueType.int_) {
      return IntValue(value ? 1 : 0);
    }

    if (newType == ValueType.float) {
      return FloatValue(value ? 1.0 : 0.0);
    }

    if (newType == ValueType.string) {
      return StringValue(value ? "true" : "false");
    }

    throw badCastException(newType);
  }

  @override
  String toString() => value ? "true" : "false";
}

class IntValue extends ValueGeneric<int> {
  IntValue(int intVal) : super(intVal);
  IntValue.empty() : this(0);

  @override
  ValueType get valueType => ValueType.int_;

  @override
  bool get isTruthy => value != 0;

  @override
  Value cast(ValueType newType) {
    if (newType == valueType) {
      return this;
    }

    if (newType == ValueType.bool) {
      return BoolValue(value == 0 ? false : true);
    }

    if (newType == ValueType.float) {
      return FloatValue(value.toDouble());
    }

    if (newType == ValueType.string) {
      return StringValue(value.toString());
    }

    throw badCastException(newType);
  }
}

class FloatValue extends ValueGeneric<double> {
  FloatValue(double val) : super(val);
  FloatValue.empty() : this(0.0);

  @override
  ValueType get valueType => ValueType.float;

  @override
  bool get isTruthy => value != 0.0;

  @override
  Value cast(ValueType newType) {
    if (newType == valueType) {
      return this;
    }

    if (newType == ValueType.bool) {
      return BoolValue(value == 0.0 ? false : true);
    }

    if (newType == ValueType.int_) {
      return IntValue(value.toInt());
    }

    if (newType == ValueType.string) {
      return StringValue(value.toString());
    }

    throw badCastException(newType);
  }
}

class StringValue extends ValueGeneric<String> {
  late bool isNewline;
  late bool isInlineWhitespace;
  bool get isNonWhitespace => !isNewline && !isInlineWhitespace;

  StringValue(String str) : super(str) {
    isNewline = value == "\n";
    isInlineWhitespace = true;
    for (var c in value.runes) {
      if (c != ' '.codeUnitAt(0) && c != '\t'.codeUnitAt(0)) {
        isInlineWhitespace = false;
        break;
      }
    }
  }

  StringValue.empty() : this("");

  @override
  ValueType get valueType => ValueType.string;

  @override
  bool get isTruthy => value.isNotEmpty;

  @override
  Value cast(ValueType newType) {
    if (newType == valueType) {
      return this;
    }

    if (newType == ValueType.int_) {
      try {
        return IntValue(int.parse(value));
      } catch (e) {
        throw badCastException(newType);
      }
    }

    if (newType == ValueType.float) {
      try {
        return FloatValue(double.parse(value));
      } catch (e) {
        throw badCastException(newType);
      }
    }

    throw badCastException(newType);
  }
}

class DivertTargetValue extends ValueGeneric<Path> {
  Path get targetPath => value;
  set targetPath(Path val) => value = val;

  DivertTargetValue(Path targetPath) : super(targetPath);
  DivertTargetValue.empty() : super(Path());

  @override
  ValueType get valueType => ValueType.divertTarget;

  @override
  bool get isTruthy => throw Exception(
    "Shouldn't be checking the truthiness of a divert target",
  );

  @override
  Value cast(ValueType newType) {
    if (newType == valueType) return this;
    throw badCastException(newType);
  }

  @override
  String toString() => "DivertTargetValue($targetPath)";
}

class VariablePointerValue extends ValueGeneric<String> {
  String get variableName => value;
  set variableName(String val) => value = val;

  // Where the variable is located
  // -1 = default, unknown, yet to be determined
  // 0  = in global scope
  // 1+ = callstack element index + 1 (so that the first doesn't conflict with special global scope)
  int contextIndex;

  VariablePointerValue(String variableName, {this.contextIndex = -1})
    : super(variableName);

  VariablePointerValue.empty() : this("");

  @override
  ValueType get valueType => ValueType.variablePointer;

  @override
  bool get isTruthy => throw Exception(
    "Shouldn't be checking the truthiness of a variable pointer",
  );

  @override
  Value cast(ValueType newType) {
    if (newType == valueType) return this;
    throw badCastException(newType);
  }

  @override
  String toString() => "VariablePointerValue($variableName)";

  @override
  Object copy() =>
      VariablePointerValue(variableName, contextIndex: contextIndex);
}

class ListValue extends ValueGeneric<InkList> {
  ListValue() : super(InkList());
  ListValue.fromList(InkList list) : super(InkList.from(list));
  ListValue.fromItem(InkListItem singleItem, int singleValue)
    : super(_singleItemList(singleItem, singleValue));

  static InkList _singleItemList(InkListItem item, int value) {
    final list = InkList();
    list[item] = value;
    return list;
  }

  @override
  ValueType get valueType => ValueType.list;

  @override
  bool get isTruthy => value.length > 0;

  @override
  Value cast(ValueType newType) {
    if (newType == ValueType.int_) {
      var max = value.maxItem;
      if (max.key.isNull) {
        return IntValue(0);
      } else {
        return IntValue(max.value);
      }
    } else if (newType == ValueType.float) {
      var max = value.maxItem;
      if (max.key.isNull) {
        return FloatValue(0.0);
      } else {
        return FloatValue(max.value.toDouble());
      }
    } else if (newType == ValueType.string) {
      var max = value.maxItem;
      if (max.key.isNull) {
        return StringValue("");
      } else {
        return StringValue(max.key.toString());
      }
    }

    if (newType == valueType) return this;

    throw badCastException(newType);
  }

  static void retainListOriginsForAssignment(Object oldValue, Object newValue) {
    var oldList = oldValue as ListValue;
    var newList = newValue as ListValue;

    // When assigning the empty list, try to retain any initial origin names
    if (oldList != null && newList != null && newList.value.length == 0) {
      newList.value.setInitialOriginNames(oldList.value.originNames);
    }
  }
}
