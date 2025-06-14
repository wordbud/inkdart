import 'container.dart';
import 'object.dart';

/// A patch to the story state that can be applied to a StoryState.
class StatePatch {
  //----------------------------
  // INSTANCE VARIABLES

  Map<String, RuntimeObject> _globals = {};
  Set<String> _changedVariables = {};
  Map<Container, int> _visitCounts = {};
  Map<Container, int> _turnIndices = {};

  //----------------------------
  // GETTERS & SETTERS

  Map<String, RuntimeObject> get globals => _globals;
  Set<String> get changedVariables => _changedVariables;
  Map<Container, int> get visitCounts => _visitCounts;
  Map<Container, int> get turnIndices => _turnIndices;

  //----------------------------
  // CONSTRUCTORS

  StatePatch([StatePatch? toCopy]) {
    if (toCopy != null) {
      _globals = Map<String, RuntimeObject>.from(toCopy._globals);
      _changedVariables = Set<String>.from(toCopy._changedVariables);
      _visitCounts = Map<Container, int>.from(toCopy._visitCounts);
      _turnIndices = Map<Container, int>.from(toCopy._turnIndices);
    }
  }

  //----------------------------
  // PUBLIC METHODS

  RuntimeObject? tryGetGlobal(String name) {
    return _globals[name];
  }

  void setGlobal(String name, RuntimeObject value) {
    _globals[name] = value;
  }

  // ~~~~~~~~~~~~~~~~~~~~~~~~~~

  int? tryGetVisitCount(Container container) {
    return _visitCounts[container];
  }

  void setVisitCount(Container container, int count) {
    _visitCounts[container] = count;
  }

  // ~~~~~~~~~~~~~~~~~~~~~~~~~~

  int? tryGetTurnIndex(Container container) {
    return _turnIndices[container];
  }

  void setTurnIndex(Container container, int index) {
    _turnIndices[container] = index;
  }

  // ~~~~~~~~~~~~~~~~~~~~~~~~~~

  void addChangedVariable(String name) {
    _changedVariables.add(name);
  }
}
