import 'package:inkdart/src/runtime_engine/story.dart';

class VariablesState {
  final Story story;
  final Map<String, dynamic> _globalVariables = {};
  final Map<String, dynamic> _defaultGlobalValues = {};

  VariablesState(this.story);

  dynamic operator [](String name) => _globalVariables[name];
  void operator []=(String name, dynamic value) {
    _globalVariables[name] = value;
  }

  void SetGlobal(String name, dynamic value) {
    _globalVariables[name] = value;
  }

  dynamic GetGlobal(String name) {
    return _globalVariables[name];
  }

  bool HasGlobal(String name) {
    return _globalVariables.containsKey(name);
  }

  void SetDefaultGlobal(String name, dynamic value) {
    _defaultGlobalValues[name] = value;
  }

  void ResetGlobals() {
    _globalVariables.clear();
    _globalVariables.addAll(_defaultGlobalValues);
  }
}
