import 'dart:collection';
import 'package:inkdart/src/runtime_engine/call_stack.dart';
import 'package:inkdart/src/runtime_engine/list_definitions_origin.dart';
import 'package:inkdart/src/runtime_engine/object.dart';
import 'package:inkdart/src/runtime_engine/state_patch.dart';
import 'package:inkdart/src/runtime_engine/story_exception.dart';
import 'package:inkdart/src/runtime_engine/value.dart';
import 'package:inkdart/src/runtime_engine/variable_assignment.dart';
import 'package:inkdart/src/runtime_engine/variable_pointer.dart';
import 'package:inkdart/src/runtime_engine/list_value.dart';
import 'package:inkdart/src/runtime_engine/simple_json.dart';

/// Encompasses all the global variables in an ink Story, and
/// allows binding of a VariableChanged event so that that game
/// code can be notified whenever the global variables change.
class VariablesState {
  /// Callback for when a variable changes
  void Function(String variableName, RuntimeObject newValue)? onVariableChanged;

  /// Current state patch
  StatePatch? patch;

  /// Start observing variable changes in batch
  void startVariableObservation() {
    _batchObservingVariableChanges = true;
    _changedVariablesForBatchObs = HashSet<String>();
  }

  /// Complete variable observation and return changed variables
  Map<String, RuntimeObject> completeVariableObservation() {
    _batchObservingVariableChanges = false;

    final changedVars = <String, RuntimeObject>{};
    if (_changedVariablesForBatchObs != null) {
      for (final variableName in _changedVariablesForBatchObs!) {
        final currentValue = _globalVariables[variableName];
        if (currentValue != null) {
          changedVars[variableName] = currentValue;
        }
      }
    }

    // Patch may still be active - e.g. if we were in the middle of a background save
    if (patch != null) {
      for (final variableName in patch!.changedVariables) {
        final patchedVal = patch!.tryGetGlobal(variableName) as RuntimeObject?;
        if (patchedVal != null) {
          changedVars[variableName] = patchedVal;
        }
      }
    }

    _changedVariablesForBatchObs = null;
    return changedVars;
  }

  /// Notify observers of variable changes
  void notifyObservers(Map<String, RuntimeObject> changedVars) {
    for (final varToVal in changedVars.entries) {
      onVariableChanged?.call(varToVal.key, varToVal.value);
    }
  }

  /// Get or set the current callstack
  CallStack? _callStack;
  CallStack? get callStack => _callStack;
  set callStack(CallStack? value) => _callStack = value;

  /// Get or set the value of a named global ink variable.
  /// The types available are the standard ink types. Certain
  /// types will be implicitly casted when setting.
  /// For example, doubles to floats, longs to ints, and bools
  /// to ints.
  dynamic operator [](String variableName) {
    RuntimeObject? varContents;

    if (patch != null) {
      varContents = patch!.tryGetGlobal(variableName) as RuntimeObject?;
      if (varContents != null) {
        return (varContents as Value).valueObject;
      }
    }

    // Search main dictionary first.
    // If it's not found, it might be because the story content has changed,
    // and the original default value hasn't be instantiated.
    if (_globalVariables.containsKey(variableName) ||
        _defaultGlobalVariables?.containsKey(variableName) == true) {
      varContents =
          _globalVariables[variableName] ??
          _defaultGlobalVariables![variableName];
      return (varContents as Value).valueObject;
    }

    return null;
  }

  void operator []=(String variableName, dynamic value) {
    if (_defaultGlobalVariables == null ||
        !_defaultGlobalVariables!.containsKey(variableName)) {
      throw StoryException(
        "Cannot assign to a variable ($variableName) that hasn't been declared in the story",
      );
    }

    final val = Value.create(value);
    if (val == null) {
      if (value == null) {
        throw Exception("Cannot pass null to VariableState");
      } else {
        throw Exception("Invalid value passed to VariableState: $value");
      }
    }

    setGlobal(variableName, val);
  }

  /// Constructor
  VariablesState(this._callStack, this._listDefsOrigin) {
    _globalVariables = <String, RuntimeObject>{};
  }

  /// Apply the current patch
  void applyPatch() {
    if (patch == null) return;

    for (final namedVar in patch!.globals.entries) {
      _globalVariables[namedVar.key] = namedVar.value as RuntimeObject;
    }

    if (_changedVariablesForBatchObs != null) {
      for (final name in patch!.changedVariables) {
        _changedVariablesForBatchObs!.add(name);
      }
    }

    patch = null;
  }

  /// Set state from JSON token
  void setJsonToken(Map<String, dynamic> jToken) {
    _globalVariables.clear();

    for (final varVal in _defaultGlobalVariables!.entries) {
      final loadedToken = jToken[varVal.key];
      if (loadedToken != null) {
        final val = Value.create(loadedToken);
        if (val != null) {
          _globalVariables[varVal.key] = val;
        }
      } else {
        _globalVariables[varVal.key] = varVal.value;
      }
    }
  }

  /// When saving out JSON state, we can skip saving global values that
  /// remain equal to the initial values that were declared in ink.
  /// This makes the save file (potentially) much smaller assuming that
  /// at least a portion of the globals haven't changed. However, it
  /// can also take marginally longer to save in the case that the
  /// majority HAVE changed, since it has to compare all globals.
  /// It may also be useful to turn this off for testing worst case
  /// save timing.
  static bool dontSaveDefaultValues = true;

  /// Write state to JSON
  void writeJson(Writer writer) {
    writer.writeObjectStart();
    for (final keyVal in _globalVariables.entries) {
      final name = keyVal.key;
      final val = keyVal.value;

      if (dontSaveDefaultValues) {
        // Don't write out values that are the same as the default global values
        final defaultVal = _defaultGlobalVariables?[name];
        if (defaultVal != null && runtimeObjectsEqual(val, defaultVal)) {
          continue;
        }
      }

      writer.writeProperty(name, (w) {
        if (val is Value) {
          final value = val.valueObject;
          if (value is String) {
            w.writeString(value);
          } else if (value is int) {
            w.writeInt(value);
          } else if (value is double) {
            w.writeDouble(value);
          } else if (value is bool) {
            w.writeBool(value);
          } else if (value == null) {
            w.writeNull();
          } else {
            throw Exception("Unsupported value type: ${value.runtimeType}");
          }
        } else {
          throw Exception(
            "Unsupported runtime object type: ${val.runtimeType}",
          );
        }
      });
    }
    writer.writeObjectEnd();
  }

  /// Compare two runtime objects for equality
  bool runtimeObjectsEqual(RuntimeObject obj1, RuntimeObject obj2) {
    if (obj1.runtimeType != obj2.runtimeType) return false;

    // Perform equality on int/float/bool manually to avoid boxing
    if (obj1 is BoolValue) {
      return obj1.value == (obj2 as BoolValue).value;
    }

    if (obj1 is IntValue) {
      return obj1.value == (obj2 as IntValue).value;
    }

    if (obj1 is FloatValue) {
      return obj1.value == (obj2 as FloatValue).value;
    }

    // Other Value type (using proper Equals: list, string, divert path)
    if (obj1 is Value) {
      return obj1.valueObject == (obj2 as Value).valueObject;
    }

    throw Exception(
      "FastRoughDefinitelyEquals: Unsupported runtime object type: ${obj1.runtimeType}",
    );
  }

  /// Get variable with name
  RuntimeObject? getVariableWithName(String name) {
    return getVariableWithName(name, -1);
  }

  /// Try to get default variable value
  RuntimeObject? tryGetDefaultVariableValue(String name) {
    return _defaultGlobalVariables?[name];
  }

  /// Check if global variable exists with name
  bool globalVariableExistsWithName(String name) {
    return _globalVariables.containsKey(name) ||
        (_defaultGlobalVariables != null &&
            _defaultGlobalVariables!.containsKey(name));
  }

  /// Get variable with name and context index
  RuntimeObject? getVariableWithName(String name, int contextIndex) {
    final varValue = getRawVariableWithName(name, contextIndex);
    if (varValue == null) return null;

    // Get value from pointer?
    if (varValue is VariablePointerValue) {
      return valueAtVariablePointer(varValue);
    }

    return varValue;
  }

  /// Get raw variable with name and context index
  RuntimeObject? getRawVariableWithName(String name, int contextIndex) {
    RuntimeObject? varValue;

    // 0 context = global
    if (contextIndex == 0 || contextIndex == -1) {
      if (patch != null) {
        varValue = patch!.tryGetGlobal(name) as RuntimeObject?;
        if (varValue != null) return varValue;
      }

      if (_globalVariables.containsKey(name)) {
        return _globalVariables[name];
      }

      // Getting variables can actually happen during globals set up since you can do
      //  VAR x = A_LIST_ITEM
      // So _defaultGlobalVariables may be null.
      // We need to do this check though in case a new global is added, so we need to
      // revert to the default globals dictionary since an initial value hasn't yet been set.
      if (_defaultGlobalVariables != null &&
          _defaultGlobalVariables!.containsKey(name)) {
        return _defaultGlobalVariables![name];
      }

      final listItemValue = _listDefsOrigin.findSingleItemListWithName(name);
      if (listItemValue != null) return listItemValue;
    }

    // Temporary
    return _callStack?.getTemporaryVariableWithName(name, contextIndex);
  }

  /// Get value at variable pointer
  RuntimeObject? valueAtVariablePointer(VariablePointerValue pointer) {
    return getVariableWithName(pointer.variableName, pointer.contextIndex);
  }

  /// Assign value to variable
  void assign(VariableAssignment varAss, RuntimeObject value) {
    var name = varAss.variableName;
    if (name == null) return;

    var contextIndex = -1;

    // Are we assigning to a global variable?
    var setGlobal = false;
    if (varAss.isNewDeclaration) {
      setGlobal = varAss.isGlobal;
    } else {
      setGlobal = globalVariableExistsWithName(name);
    }

    // Constructing new variable pointer reference
    if (varAss.isNewDeclaration) {
      if (value is VariablePointerValue) {
        final fullyResolvedVariablePointer = resolveVariablePointer(value);
        value = fullyResolvedVariablePointer;
      }
    } else {
      // Assign to existing variable pointer?
      // Then assign to the variable that the pointer is pointing to by name.
      VariablePointerValue? existingPointer;
      do {
        existingPointer =
            getRawVariableWithName(name, contextIndex) as VariablePointerValue?;
        if (existingPointer != null) {
          name = existingPointer.variableName;
          contextIndex = existingPointer.contextIndex;
          setGlobal = (contextIndex == 0);
        }
      } while (existingPointer != null);
    }

    if (setGlobal) {
      setGlobal(name, value);
    } else {
      _callStack?.setTemporaryVariable(
        name,
        value,
        varAss.isNewDeclaration,
        contextIndex,
      );
    }
  }

  /// Snapshot default globals
  void snapshotDefaultGlobals() {
    _defaultGlobalVariables = Map<String, RuntimeObject>.from(_globalVariables);
  }

  /// Set global variable
  void setGlobal(String variableName, RuntimeObject value) {
    RuntimeObject? oldValue;
    if (patch == null || !patch!.tryGetGlobal(variableName, out: oldValue)) {
      oldValue = _globalVariables[variableName];
    }

    ListValue.retainListOriginsForAssignment(oldValue, value);

    if (patch != null) {
      patch!.setGlobal(variableName, value);
    } else {
      _globalVariables[variableName] = value;
    }

    if (onVariableChanged != null && !value.equals(oldValue)) {
      if (_batchObservingVariableChanges) {
        if (patch != null) {
          patch!.addChangedVariable(variableName);
        } else if (_changedVariablesForBatchObs != null) {
          _changedVariablesForBatchObs!.add(variableName);
        }
      } else {
        onVariableChanged!(variableName, value);
      }
    }
  }

  /// Resolve variable pointer
  VariablePointerValue resolveVariablePointer(VariablePointerValue varPointer) {
    var contextIndex = varPointer.contextIndex;

    if (contextIndex == -1) {
      contextIndex = getContextIndexOfVariableNamed(varPointer.variableName);
    }

    final valueOfVariablePointedTo = getRawVariableWithName(
      varPointer.variableName,
      contextIndex,
    );

    // Extra layer of indirection:
    // When accessing a pointer to a pointer (e.g. when calling nested or
    // recursive functions that take a variable references, ensure we don't create
    // a chain of indirection by just returning the final target.
    if (valueOfVariablePointedTo is VariablePointerValue) {
      return valueOfVariablePointedTo;
    }

    // Make copy of the variable pointer so we're not using the value direct from
    // the runtime. Temporary must be local to the current scope.
    return VariablePointerValue(varPointer.variableName, contextIndex);
  }

  /// Get context index of variable named
  int getContextIndexOfVariableNamed(String varName) {
    if (globalVariableExistsWithName(varName)) return 0;
    return _callStack?.currentElementIndex ?? 0;
  }

  Map<String, RuntimeObject> _globalVariables = {};
  Map<String, RuntimeObject>? _defaultGlobalVariables;
  final ListDefinitionsOrigin _listDefsOrigin;
  HashSet<String>? _changedVariablesForBatchObs;
  bool _batchObservingVariableChanges = false;
}
