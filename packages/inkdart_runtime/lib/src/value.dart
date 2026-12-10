import 'package:characters/characters.dart';

import 'ink_list.dart';
import 'object.dart';
import 'path.dart';
import 'story_exception.dart';

abstract class RuntimeAbstractValue extends RuntimeObject {
  RuntimeValueType get valueType;
  bool get isTruthy;

  RuntimeAbstractValue cast(RuntimeValueType newType);

  dynamic get valueObject;

  @override
  RuntimeObject copy() {
    return RuntimeAbstractValue.create(valueObject)!;
  }

  static RuntimeValue? create(Object val) {
    if (val is bool) {
      return RuntimeBoolValue(val);
    } else if (val is int) {
      return RuntimeIntValue(val);
    } else if (val is double) {
      return RuntimeFloatValue(val);
    } else if (val is String) {
      return RuntimeStringValue(val);
    } else if (val is RuntimePath) {
      return RuntimeDivertTargetValue(val);
    } else if (val is RuntimeInkList) {
      return RuntimeListValue.fromInkList(val);
    }

    return null;
  }

  RuntimeStoryException _badCastException(RuntimeValueType targetType) {
    return RuntimeStoryException(
      "Can't cast $valueObject from $valueType to $targetType",
    );
  }
}

abstract class RuntimeValue<T extends Object> extends RuntimeAbstractValue {
  T value;

  @override
  Object get valueObject => value;

  RuntimeValue(T val) : value = val;

  @override
  String toString() {
    return value.toString();
  }
}

class RuntimeBoolValue extends RuntimeValue<bool> {
  @override
  RuntimeValueType get valueType => RuntimeValueType.boolType;
  @override
  bool get isTruthy => value;

  RuntimeBoolValue([super.boolVal = false]);

  @override
  RuntimeValue cast(RuntimeValueType newType) {
    if (newType == valueType) {
      return this;
    }

    if (newType == RuntimeValueType.intType) {
      return RuntimeIntValue(value ? 1 : 0);
    }

    if (newType == RuntimeValueType.floatType) {
      return RuntimeFloatValue(value ? 1.0 : 0.0);
    }

    if (newType == RuntimeValueType.stringType) {
      return RuntimeStringValue(value ? "true" : "false");
    }

    throw _badCastException(newType);
  }

  @override
  String toString() {
    // Instead of C# "True" / "False"
    return value ? "true" : "false";
  }
}

class RuntimeIntValue extends RuntimeValue<int> {
  @override
  RuntimeValueType get valueType => RuntimeValueType.intType;
  @override
  bool get isTruthy => value != 0;

  RuntimeIntValue([super.intVal = 0]);

  @override
  RuntimeValue cast(RuntimeValueType newType) {
    if (newType == valueType) {
      return this;
    }

    if (newType == RuntimeValueType.boolType) {
      return RuntimeBoolValue(value == 0 ? false : true);
    }

    if (newType == RuntimeValueType.floatType) {
      return RuntimeFloatValue(value.toDouble());
    }

    if (newType == RuntimeValueType.stringType) {
      return RuntimeStringValue(value.toString());
    }

    throw _badCastException(newType);
  }
}

class RuntimeFloatValue extends RuntimeValue<double> {
  @override
  RuntimeValueType get valueType => RuntimeValueType.floatType;
  @override
  bool get isTruthy => value != 0.0;

  RuntimeFloatValue([super.val = 0.0]);

  @override
  RuntimeValue cast(RuntimeValueType newType) {
    if (newType == valueType) {
      return this;
    }

    if (newType == RuntimeValueType.boolType) {
      return RuntimeBoolValue(value == 0.0 ? false : true);
    }

    if (newType == RuntimeValueType.intType) {
      return RuntimeIntValue(value.toInt());
    }

    if (newType == RuntimeValueType.stringType) {
      return RuntimeStringValue(toString());
    }

    throw _badCastException(newType);
  }

  @override
  String toString() {
    // Don't show decimal places for whole numbers
    //TODO: format according to locale? (commas vs periods etc)
    if (value == value.toInt()) {
      return value.toInt().toString();
    }
    // Match C# single-precision float output (about 7 significant digits)
    // Round to 7 decimal places to match C# float precision
    final rounded = (value * 10000000).round() / 10000000;
    final str = rounded.toString();
    // Remove trailing zeros after decimal point if any
    if (str.contains('.')) {
      var result = str;
      while (result.endsWith('0') && !result.endsWith('.0')) {
        result = result.substring(0, result.length - 1);
      }
      // Remove trailing decimal point if no decimal digits left
      if (result.endsWith('.')) {
        result = result.substring(0, result.length - 1);
      }
      return result;
    }
    return str;
  }
}

class RuntimeStringValue extends RuntimeValue<String> {
  final bool _isNewline;
  final bool _isInlineWhitespace;

  @override
  RuntimeValueType get valueType => RuntimeValueType.stringType;
  @override
  bool get isTruthy => value.isNotEmpty;

  bool get isNewline => _isNewline;
  bool get isInlineWhitespace => _isInlineWhitespace;
  bool get isNonWhitespace => !isNewline && !isInlineWhitespace;

  RuntimeStringValue([super.str = ""])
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
      }());

  @override
  RuntimeValue cast(RuntimeValueType newType) {
    if (newType == valueType) {
      return this;
    }

    if (newType == RuntimeValueType.intType) {
      final parsedInt = int.tryParse(value);
      if (parsedInt != null) {
        return RuntimeIntValue(parsedInt);
      } else {
        throw _badCastException(newType);
      }
    }

    if (newType == RuntimeValueType.floatType) {
      final parsedFloat = double.tryParse(value);
      if (parsedFloat != null) {
        return RuntimeFloatValue(parsedFloat);
      } else {
        throw _badCastException(newType);
      }
    }

    throw _badCastException(newType);
  }
}

class RuntimeDivertTargetValue extends RuntimeValue<RuntimePath> {
  RuntimePath get targetPath => value;
  set targetPath(RuntimePath val) => value = val;

  @override
  RuntimeValueType get valueType => RuntimeValueType.divertTarget;
  @override
  bool get isTruthy => throw Exception(
    "Shouldn't be checking the truthiness of a divert target",
  );

  RuntimeDivertTargetValue(super.targetPath);

  @override
  RuntimeValue cast(RuntimeValueType newType) {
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

class RuntimeVariablePointerValue extends RuntimeValue<String> {
  String get variableName => value;
  set variableName(String val) => value = val;

  @override
  RuntimeValueType get valueType => RuntimeValueType.variablePointer;
  @override
  bool get isTruthy => throw Exception(
    "Shouldn't be checking the truthiness of a variable pointer",
  );

  // Where the variable is located
  // -1 = default, unknown, yet to be determined
  // 0  = in global scope
  // 1+ = callstack element index + 1 (so that the first doesn't conflict with
  // special global scope)
  int contextIndex;

  RuntimeVariablePointerValue(super.variableName, [this.contextIndex = -1]);

  @override
  RuntimeValue cast(RuntimeValueType newType) {
    if (newType == valueType) {
      return this;
    }

    throw _badCastException(newType);
  }

  @override
  String toString() {
    return "VariablePointerValue($variableName)";
  }
}

class RuntimeListValue extends RuntimeValue<RuntimeInkList> {
  @override
  RuntimeValueType get valueType => RuntimeValueType.listType;

  // Truthy if it is non-empty
  @override
  bool get isTruthy => value.isNotEmpty;

  RuntimeListValue() : super(RuntimeInkList());

  RuntimeListValue.fromInkList(RuntimeInkList list)
    : super(RuntimeInkList.fromOtherList(list));

  RuntimeListValue.fromInkListItem(
    RuntimeInkListItem singleItem,
    int singleValue,
  ) : super(
        RuntimeInkList.fromSingleElement(MapEntry(singleItem, singleValue)),
      );

  /// Returns the value to store when [newValue] is assigned over [oldValue].
  ///
  /// When an empty list is assigned over a list, the stored value is a copy
  /// of the empty list carrying the old list's origins, so that `LIST_ALL`
  /// still knows which LIST(s) the emptied variable refers to. The copy is
  /// needed because a value popped off the evaluation stack can be a list
  /// shared with another variable, whose origins must not change. Copying
  /// here rather than on every read avoids garbage for reads. Any other
  /// [newValue] is returned unchanged.
  static RuntimeObject prepareValueForAssignment(
    RuntimeObject? oldValue,
    RuntimeObject newValue,
  ) {
    final oldList = oldValue is RuntimeListValue ? oldValue : null;
    final newList = newValue is RuntimeListValue ? newValue : null;

    if (oldList != null && newList != null && newList.value.isEmpty) {
      final copy = RuntimeListValue.fromInkList(newList.value);
      copy.value.setInitialOriginNames(oldList.value.originNames);
      return copy;
    }

    return newValue;
  }

  @override
  RuntimeValue cast(RuntimeValueType newType) {
    if (newType == RuntimeValueType.intType) {
      final max = value.maxItem;
      if (max.key.isNull) {
        return RuntimeIntValue(0);
      } else {
        return RuntimeIntValue(max.value);
      }
    } else if (newType == RuntimeValueType.floatType) {
      final max = value.maxItem;
      if (max.key.isNull) {
        return RuntimeFloatValue(0.0);
      } else {
        return RuntimeFloatValue(max.value.toDouble());
      }
    } else if (newType == RuntimeValueType.stringType) {
      final max = value.maxItem;
      if (max.key.isNull) {
        return RuntimeStringValue("");
      } else {
        {
          return RuntimeStringValue(max.key.toString());
        }
      }
    }

    if (newType == valueType) {
      return this;
    }

    throw _badCastException(newType);
  }
}

// Order is significant for type coersion.
// If types aren't directly compatible for an operation,
// they're coerced to the same type, downward.
// Higher value types "infect" an operation.
// (This may not be the most sensible thing to do, but it's worked so far!)
enum RuntimeValueType {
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
