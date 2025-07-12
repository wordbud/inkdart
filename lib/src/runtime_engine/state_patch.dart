import 'container.dart';
import 'object.dart';

/// A patch to the story state that can be applied to a StoryState.
class RuntimeStatePatch {
  //----------------------------
  // INSTANCE VARIABLES

  Map<String, RuntimeObject> _globals = {};
  Set<String> _changedVariables = {};
  Map<RuntimeContainer, int> _visitCounts = {};
  Map<RuntimeContainer, int> _turnIndices = {};

  //----------------------------
  // GETTERS & SETTERS

  Map<String, RuntimeObject> get globals => _globals;
  Set<String> get changedVariables => _changedVariables;
  Map<RuntimeContainer, int> get visitCounts => _visitCounts;
  Map<RuntimeContainer, int> get turnIndices => _turnIndices;

  //----------------------------
  // CONSTRUCTORS

  RuntimeStatePatch([RuntimeStatePatch? toCopy]) {
    if (toCopy != null) {
      _globals = Map<String, RuntimeObject>.from(toCopy._globals);
      _changedVariables = Set<String>.from(toCopy._changedVariables);
      _visitCounts = Map<RuntimeContainer, int>.from(toCopy._visitCounts);
      _turnIndices = Map<RuntimeContainer, int>.from(toCopy._turnIndices);
    }
  }

  //----------------------------
  // PUBLIC METHODS

  RuntimeObject? tryGetGlobal(String? name) {
    if (name != null) {
      return _globals[name];
    } else {
      return null;
    }
  }

  void setGlobal(String name, RuntimeObject value) {
    _globals[name] = value;
  }

  // ~~~~~~~~~~~~~~~~~~~~~~~~~~

  int? tryGetVisitCount(RuntimeContainer container) {
    return _visitCounts[container];
  }

  void setVisitCount(RuntimeContainer container, int count) {
    _visitCounts[container] = count;
  }

  // ~~~~~~~~~~~~~~~~~~~~~~~~~~

  int? tryGetTurnIndex(RuntimeContainer container) {
    return _turnIndices[container];
  }

  void setTurnIndex(RuntimeContainer container, int index) {
    _turnIndices[container] = index;
  }

  // ~~~~~~~~~~~~~~~~~~~~~~~~~~

  void addChangedVariable(String name) {
    _changedVariables.add(name);
  }
}
