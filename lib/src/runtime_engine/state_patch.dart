import 'container.dart';
import 'object.dart';

//TODO: revist this!
/// A patch to the story state that can be applied to a StoryState.
class StatePatch {
  Map<String, RuntimeObject> get globals => _globals;
  Set<String> get changedVariables => _changedVariables;
  Map<Container, int> get visitCounts => _visitCounts;
  Map<Container, int> get turnIndices => _turnIndices;

  StatePatch([StatePatch? toCopy]) {
    if (toCopy != null) {
      _globals = Map<String, RuntimeObject>.from(toCopy._globals);
      _changedVariables = Set<String>.from(toCopy._changedVariables);
      _visitCounts = Map<Container, int>.from(toCopy._visitCounts);
      _turnIndices = Map<Container, int>.from(toCopy._turnIndices);
    }
  }

  ({RuntimeObject? result, bool exists}) tryGetGlobal(
    String name, [
    RuntimeObject? value,
  ]) {
    if (_globals.containsKey(name)) {
      return (result: _globals[name], exists: true);
    }
    return (result: value, exists: false);
  }

  void setGlobal(String name, RuntimeObject value) {
    _globals[name] = value;
  }

  void addChangedVariable(String name) {
    _changedVariables.add(name);
  }

  ({int? result, bool exists}) tryGetVisitCount(
    Container container, [
    int? count,
  ]) {
    if (_visitCounts.containsKey(container)) {
      return (result: _visitCounts[container], exists: true);
    }
    return (result: count, exists: false);
  }

  void setVisitCount(Container container, int count) {
    _visitCounts[container] = count;
  }

  void setTurnIndex(Container container, int index) {
    _turnIndices[container] = index;
  }

  ({int? result, bool exists}) tryGetTurnIndex(
    Container container, [
    int? index,
  ]) {
    if (_turnIndices.containsKey(container)) {
      return (result: _turnIndices[container], exists: true);
    }
    return (result: index, exists: false);
  }

  Map<String, RuntimeObject> _globals = {};
  Set<String> _changedVariables = {};
  Map<Container, int> _visitCounts = {};
  Map<Container, int> _turnIndices = {};
}
