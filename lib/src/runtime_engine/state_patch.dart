import 'package:inkdart/src/runtime_engine/container.dart';
import 'package:inkdart/src/runtime_engine/object.dart';

class StatePatch {
  late Map<String, Object> _globals;
  late Set<String> _changedVariables;
  late Map<Container, int> _visitCounts;
  late Map<Container, int> _turnIndices;

  Map<String, Object> get globals => _globals;
  Set<String> get changedVariables => _changedVariables;
  Map<Container, int> get visitCounts => _visitCounts;
  Map<Container, int> get turnIndices => _turnIndices;

  StatePatch([StatePatch? toCopy]) {
    if (toCopy != null) {
      _globals = Map<String, Object>.from(toCopy._globals);
      _changedVariables = Set<String>.from(toCopy._changedVariables);
      _visitCounts = Map<Container, int>.from(toCopy._visitCounts);
      _turnIndices = Map<Container, int>.from(toCopy._turnIndices);
    } else {
      _globals = {};
      _changedVariables = {};
      _visitCounts = {};
      _turnIndices = {};
    }
  }

  Object? tryGetGlobal(String name) {
    return _globals[name];
  }

  void setGlobal(String name, Object value) {
    _globals[name] = value;
  }

  void addChangedVariable(String name) {
    _changedVariables.add(name);
  }

  int? tryGetVisitCount(Container container) {
    return _visitCounts[container];
  }

  void setVisitCount(Container container, int count) {
    _visitCounts[container] = count;
  }

  void setTurnIndex(Container container, int index) {
    _turnIndices[container] = index;
  }

  int? tryGetTurnIndex(Container container) {
    return _turnIndices[container];
  }
}
