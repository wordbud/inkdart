import 'dart:collection';
import 'call_stack.dart';
import 'list_definitions_origin.dart';
import 'object.dart';
import 'state_patch.dart';
import 'story_exception.dart';
import 'value.dart';
import 'variable_assignment.dart';
import 'simple_json.dart';

typedef RuntimeVariableChanged =
    void Function(String variableName, RuntimeObject newValue);

/// Encompasses all the global variables in an ink Story, and
/// allows binding of a VariableChanged event so that that game
/// code can be notified whenever the global variables change.
class RuntimeVariablesState extends Iterable<String> {
  //----------------------------
  // INSTANCE VARIABLES

  /// Callbacks for when a variable changes
  /// This matches the inkjs implementation which supports multiple callbacks
  final List<RuntimeVariableChanged> _variableChangedEventCallbacks = [];

  /// Current state patch
  RuntimeStatePatch? patch;

  RuntimeCallStack? callStack;

  /// When saving out JSON state, we can skip saving global values that
  /// remain equal to the initial values that were declared in ink.
  /// This makes the save file (potentially) much smaller assuming that
  /// at least a portion of the globals haven't changed. However, it
  /// can also take marginally longer to save in the case that the
  /// majority HAVE changed, since it has to compare all globals.
  /// It may also be useful to turn this off for testing worst case
  /// save timing.
  static bool dontSaveDefaultValues = true;

  Map<String, RuntimeObject> _globalVariables = {};
  Map<String, RuntimeObject>? _defaultGlobalVariables;
  final RuntimeListDefinitionsOrigin? _listDefsOrigin;
  HashSet<String>? _changedVariablesForBatchObs;
  bool _batchObservingVariableChanges = false;

  //----------------------------
  // GETTERS & SETTERS

  @override
  Iterator<String> get iterator => _globalVariables.keys.iterator;

  //----------------------------
  // CONSTRUCTORS

  RuntimeVariablesState(this.callStack, this._listDefsOrigin) {
    _globalVariables = <String, RuntimeObject>{};
  }

  //----------------------------
  // PUBLIC METHODS

  /// This function allows registering a callback that will be called when a
  /// variable changes. This matches the inkjs version which supports multiple
  /// callbacks; the original C# code uses `state.variableChangedEvent +=
  /// callback` instead.
  void observeVariableChange(RuntimeVariableChanged callback) {
    _variableChangedEventCallbacks.add(callback);
  }

  /// Call all registered callbacks when a variable changes
  /// This matches the inkjs variableChangedEvent method
  void variableChangedEvent(String variableName, RuntimeObject newValue) {
    for (final callback in _variableChangedEventCallbacks) {
      callback(variableName, newValue);
    }
  }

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
          // Call variableChangedEvent for each changed variable (matches inkjs)
          variableChangedEvent(variableName, currentValue);
        }
      }
    }

    // Patch may still be active - e.g. if we were in the middle of a
    // background save
    if (patch != null) {
      for (final variableName in patch!.changedVariables) {
        final patchedVal = patch!.tryGetGlobal(variableName);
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
      // Call variableChangedEvent for each changed variable (matches inkjs)
      variableChangedEvent(varToVal.key, varToVal.value);
    }
  }

  /// Apply the current patch
  void applyPatch() {
    if (patch == null) return;

    for (final namedVar in patch!.globals.entries) {
      _globalVariables[namedVar.key] = namedVar.value;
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
        final val = RuntimeAbstractValue.create(loadedToken);
        if (val != null) {
          _globalVariables[varVal.key] = val;
        }
      } else {
        _globalVariables[varVal.key] = varVal.value;
      }
    }
  }

  /// Write state to JSON
  void writeJson(RuntimeSimpleJsonWriter writer) {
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
        if (val is RuntimeValue) {
          final value = val.valueObject;
          if (value is String) {
            w.writeString(value);
          } else if (value is int) {
            w.writeInt(value);
          } else if (value is double) {
            w.writeDouble(value);
          } else if (value is bool) {
            w.writeBool(value);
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
    if (obj1 is RunimteBoolValue) {
      return obj1.value == (obj2 as RunimteBoolValue).value;
    }

    if (obj1 is RuntimeIntValue) {
      return obj1.value == (obj2 as RuntimeIntValue).value;
    }

    if (obj1 is RuntimeFloatValue) {
      return obj1.value == (obj2 as RuntimeFloatValue).value;
    }

    // Other Value type (using proper Equals: list, string, divert path)
    if (obj1 is RuntimeValue) {
      return obj1.valueObject == (obj2 as RuntimeValue).valueObject;
    }

    throw Exception(
      "FastRoughDefinitelyEquals: Unsupported runtime object type: "
      "${obj1.runtimeType}",
    );
  }

  /// Get variable with name
  RuntimeObject? getVariableWithName(String? name) {
    return getVariableWithNameAndContextIndex(name, -1);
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
  RuntimeObject? getVariableWithNameAndContextIndex(
    String? name,
    int contextIndex,
  ) {
    final varValue = getRawVariableWithName(name, contextIndex);
    if (varValue == null) return null;

    // Get value from pointer?
    if (varValue is RuntimeVariablePointerValue) {
      return valueAtVariablePointer(varValue);
    }

    return varValue;
  }

  /// Get raw variable with name and context index
  RuntimeObject? getRawVariableWithName(String? name, int contextIndex) {
    RuntimeObject? varValue;

    // 0 context = global
    if (contextIndex == 0 || contextIndex == -1) {
      if (patch != null) {
        varValue = patch!.tryGetGlobal(name);
        if (varValue != null) return varValue;
      }

      if (_globalVariables.containsKey(name)) {
        return _globalVariables[name];
      }

      // Getting variables can actually happen during globals set up since you
      // can do:
      //  VAR x = A_LIST_ITEM
      // So _defaultGlobalVariables may be null.
      // We need to do this check though in case a new global is added, so we
      // need to revert to the default globals dictionary since an initial
      // value hasn't yet been set.
      if (_defaultGlobalVariables != null &&
          _defaultGlobalVariables!.containsKey(name)) {
        return _defaultGlobalVariables![name];
      }

      final listItemValue = _listDefsOrigin?.findSingleItemListWithName(name);
      if (listItemValue != null) return listItemValue;
    }

    // Temporary
    return callStack?.getTemporaryVariableWithName(
      name,
      contextIndex: contextIndex,
    );
  }

  /// Get value at variable pointer
  RuntimeObject? valueAtVariablePointer(RuntimeVariablePointerValue pointer) {
    return getVariableWithNameAndContextIndex(
      pointer.variableName,
      pointer.contextIndex,
    );
  }

  /// Assign value to variable
  void assign(RuntimeVariableAssignment varAss, RuntimeObject value) {
    var name = varAss.variableName;
    if (name == null) return;

    var contextIndex = -1;

    // Are we assigning to a global variable?
    var shouldSetGlobal = false;
    if (varAss.isNewDeclaration) {
      shouldSetGlobal = varAss.isGlobal;
    } else {
      shouldSetGlobal = globalVariableExistsWithName(name);
    }

    // Constructing new variable pointer reference
    if (varAss.isNewDeclaration) {
      if (value is RuntimeVariablePointerValue) {
        final fullyResolvedVariablePointer = resolveVariablePointer(value);
        value = fullyResolvedVariablePointer;
      }
    } else {
      // Assign to existing variable pointer?
      // Then assign to the variable that the pointer is pointing to by name.
      RuntimeVariablePointerValue? existingPointer;
      do {
        existingPointer =
            getRawVariableWithName(name!, contextIndex)
                as RuntimeVariablePointerValue?;
        if (existingPointer != null) {
          name = existingPointer.variableName;
          contextIndex = existingPointer.contextIndex;
          shouldSetGlobal = (contextIndex == 0);
        }
      } while (existingPointer != null);
    }

    if (shouldSetGlobal) {
      setGlobal(name, value);
    } else {
      callStack?.setTemporaryVariable(
        name,
        value,
        declareNew: varAss.isNewDeclaration,
        contextIndex: contextIndex,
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
    if (patch == null || patch!.tryGetGlobal(variableName) == null) {
      oldValue = _globalVariables[variableName];
    }

    RuntimeListValue.retainListOriginsForAssignment(oldValue!, value);

    if (patch != null) {
      patch!.setGlobal(variableName, value);
    } else {
      _globalVariables[variableName] = value;
    }

    if (_variableChangedEventCallbacks.isNotEmpty && value != oldValue) {
      if (_batchObservingVariableChanges) {
        if (patch != null) {
          patch!.addChangedVariable(variableName);
        } else if (_changedVariablesForBatchObs != null) {
          _changedVariablesForBatchObs!.add(variableName);
        }
      } else {
        // Call variableChangedEvent directly (matches inkjs)
        variableChangedEvent(variableName, value);
      }
    }
  }

  /// Resolve variable pointer
  RuntimeVariablePointerValue resolveVariablePointer(
    RuntimeVariablePointerValue varPointer,
  ) {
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
    // recursive functions that take a variable references, ensure we don't
    // create a chain of indirection by just returning the final target.
    if (valueOfVariablePointedTo is RuntimeVariablePointerValue) {
      return valueOfVariablePointedTo;
    }

    // Make copy of the variable pointer so we're not using the value direct
    // from the runtime. Temporary must be local to the current scope.
    return RuntimeVariablePointerValue(varPointer.variableName, contextIndex);
  }

  /// Get context index of variable named
  int getContextIndexOfVariableNamed(String varName) {
    if (globalVariableExistsWithName(varName)) return 0;
    return callStack?.currentElementIndex ?? 0;
  }

  //----------------------------
  // OPERATORS

  /// Get or set the value of a named global ink variable.
  /// The types available are the standard ink types. Certain
  /// types will be implicitly casted when setting.
  /// For example, doubles to floats, longs to ints, and bools
  /// to ints.
  dynamic operator [](String variableName) {
    RuntimeObject? varContents;

    if (patch != null) {
      varContents = patch!.tryGetGlobal(variableName);
      if (varContents != null) {
        return (varContents as RuntimeAbstractValue).valueObject;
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
      return (varContents as RuntimeAbstractValue).valueObject;
    }

    return null;
  }

  void operator []=(String variableName, dynamic value) {
    if (_defaultGlobalVariables == null ||
        !_defaultGlobalVariables!.containsKey(variableName)) {
      throw RuntimeStoryException(
        "Cannot assign to a variable ($variableName) that hasn't been "
        "declared in the story",
      );
    }

    final val = RuntimeAbstractValue.create(value);
    if (val == null) {
      if (value == null) {
        throw Exception("Cannot pass null to VariableState");
      } else {
        throw Exception("Invalid value passed to VariableState: $value");
      }
    }

    setGlobal(variableName, val);
  }
}
