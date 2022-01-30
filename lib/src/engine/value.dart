import 'package:characters/characters.dart';

import 'ink_list.dart';
import 'object.dart';
import 'path.dart';
import 'story_exception.dart';

abstract class AbstractValue extends InkObject {
  ValueType get valueType;
  bool get isTruthy;

  AbstractValue cast(ValueType newType);

  Object get valueObject;

  static Value? create(Object val) {
    if (val is bool) {
      return BoolValue(val);
    } else if (val is int) {
      return IntValue(val);
    } else if (val is double) {
      return FloatValue(val);
    } else if (val is String) {
      return StringValue(val);
    } else if (val is Path) {
      return DivertTargetValue(val);
    } else if (val is InkList) {
      return ListValue(val);
    }

    return null;
  }

  StoryException _badCastException(ValueType targetType) {
    return StoryException(
        "Can't cast $valueObject from $valueType to $targetType");
  }
}

abstract class Value<T extends Object> extends AbstractValue {
  T value;

  @override
  Object get valueObject => value;

  Value(T val) : value = val;

  @override
  String toString() {
    return value.toString();
  }
}

class BoolValue extends Value<bool> {
  @override
  ValueType get valueType => ValueType.boolType;
  @override
  bool get isTruthy => value;

  BoolValue([bool boolVal = false]) : super(boolVal);

  @override
  Value cast(ValueType newType) {
    if (newType == valueType) {
      return this;
    }

    if (newType == ValueType.intType) {
      return IntValue(value ? 1 : 0);
    }

    if (newType == ValueType.floatType) {
      return FloatValue(value ? 1.0 : 0.0);
    }

    if (newType == ValueType.stringType) {
      return StringValue(value ? "true" : "false");
    }

    throw _badCastException(newType);
  }

  @override
  String toString() {
    // Instead of C# "True" / "False"
    return value ? "true" : "false";
  }
}

class IntValue extends Value<int> {
  @override
  ValueType get valueType => ValueType.intType;
  @override
  bool get isTruthy => value != 0;

  IntValue([int intVal = 0]) : super(intVal);

  @override
  Value cast(ValueType newType) {
    if (newType == valueType) {
      return this;
    }

    if (newType == ValueType.boolType) {
      return BoolValue(value == 0 ? false : true);
    }

    if (newType == ValueType.floatType) {
      return FloatValue(value as double);
    }

    if (newType == ValueType.stringType) {
      return StringValue(value as String);
    }

    throw _badCastException(newType);
  }
}

class FloatValue extends Value<double> {
  @override
  ValueType get valueType => ValueType.floatType;
  @override
  bool get isTruthy => value != 0.0;

  FloatValue([double val = 0.0]) : super(val);

  @override
  Value cast(ValueType newType) {
    if (newType == valueType) {
      return this;
    }

    if (newType == ValueType.boolType) {
      return BoolValue(value == 0.0 ? false : true);
    }

    if (newType == ValueType.intType) {
      return IntValue(value as int);
    }

    if (newType == ValueType.stringType) {
      return StringValue(value.toString());
    }

    throw _badCastException(newType);
  }
}

class StringValue extends Value<String> {
  final bool _isNewline;
  final bool _isInlineWhitespace;

  @override
  ValueType get valueType => ValueType.stringType;
  @override
  bool get isTruthy => value.isNotEmpty;

  bool get isNewline => _isNewline;
  bool get isInlineWhitespace => _isInlineWhitespace;
  bool get isNonWhitespace => !isNewline && !isInlineWhitespace;

  StringValue([String str = ""])
      : _isNewline = str == "\n",
        _isInlineWhitespace = (() {
          // Classify whitespace status
          var boolValue = true;
          for (final c in str.characters) {
            if (c != ' ' && c != '\t') {
              boolValue = false;
              break;
            }
          }
          return boolValue;
        }()),
        super(str);

  @override
  Value cast(ValueType newType) {
    if (newType == valueType) {
      return this;
    }

    if (newType == ValueType.intType) {
      final parsedInt = int.tryParse(value);
      if (parsedInt != null) {
        return IntValue(parsedInt);
      } else {
        throw _badCastException(newType);
      }
    }

    if (newType == ValueType.floatType) {
      final parsedFloat = double.tryParse(value);
      if (parsedFloat != null) {
        return FloatValue(parsedFloat);
      } else {
        throw _badCastException(newType);
      }
    }

    throw _badCastException(newType);
  }
}

class DivertTargetValue extends Value<Path> {
  Path get targetPath => value;
  set targetPath(Path val) => value = val;

  @override
  ValueType get valueType => ValueType.divertTarget;
  @override
  bool get isTruthy => throw Exception(
      "Shouldn't be checking the truthiness of a divert target");

  DivertTargetValue(Path targetPath) : super(targetPath);

  @override
  Value cast(ValueType newType) {
    if (newType == valueType) {
      return this;
    }

    throw _badCastException(newType);
  }

  @override
  String toString() {
    return "DivertTargetValue($targetPath)";
  }
}

class VariablePointerValue extends Value<String> {
  String get variableName => value;
  set variableName(String val) => value = val;

  @override
  ValueType get valueType => ValueType.variablePointer;
  @override
  bool get isTruthy => throw Exception(
      "Shouldn't be checking the truthiness of a variable pointer");

  // Where the variable is located
  // -1 = default, unknown, yet to be determined
  // 0  = in global scope
  // 1+ = callstack element index + 1 (so that the first doesn't conflict with special global scope)
  int contextIndex;

  VariablePointerValue(
    String variableName, [
    this.contextIndex = -1,
  ]) : super(variableName);

  @override
  Value cast(ValueType newType) {
    if (newType == valueType) {
      return this;
    }

    throw _badCastException(newType);
  }

  @override
  String toString() {
    return "VariablePointerValue(" + variableName + ")";
  }
}

class ListValue extends Value<InkList> {
  @override
  ValueType get valueType => ValueType.listType;

  // Truthy if it is non-empty
  @override
  bool get isTruthy => value.isNotEmpty;

  @override
  Value cast(ValueType newType) {
    if (newType == ValueType.intType) {
      final max = value.maxItem;
      if (max.key.isNull) {
        return IntValue(0);
      } else {
        return IntValue(max.Value);
      }
    } else if (newType == ValueType.floatType) {
      final max = value.maxItem;
      if (max.key.isNull) {
        return FloatValue(0.0);
      } else {
        return FloatValue(max.value);
      }
    } else if (newType == ValueType.stringType) {
      final max = value.maxItem;
      if (max.key.isNull) {
        return StringValue("");
      } else {
        {
          return StringValue(max.key.toString());
        }
      }
    }

    if (newType == valueType) {
      return this;
    }

    throw _badCastException(newType);
  }

//     ListValue () :
//         value = InkList(),
// super(null);

//     ListValue.fromInkList(InkList list) :
//         value = InkList (list),
// super (null);

//     ListValue.fromInkListItem (InkListItem singleItem, int singleValue) :
//         value = InkList {
//             {singleItem, singleValue}},
//     super(null);

//     static void retainListOriginsForAssignment (InkObject oldValue, InkObject newValue)
//     {
//         final oldList = oldValue as ListValue;
//         final newList = newValue as ListValue;

//         // When assigning the emtpy list, try to retain any initial origin names
//         if (oldList && newList && newList.value.count == 0)
//             {newList.value.SetInitialOriginNames (oldList.value.originNames);}
//     }
}

// Order is significant for type coersion.
// If types aren't directly compatible for an operation,
// they're coerced to the same type, downward.
// Higher value types "infect" an operation.
// (This may not be the most sensible thing to do, but it's worked so far!)
enum ValueType {
  // Bool is new addition, keep enum values the same, with Int==0, Float==1 etc,
  // but for coersion rules, we want to keep bool with a lower value than Int
  // so that it converts in the right direction
  boolType, // = -1,
  // Used in coersion
  intType,
  floatType, // always double in Dart
  listType,
  stringType,

  // Not used for coersion described above
  divertTarget,
  variablePointer,
}
