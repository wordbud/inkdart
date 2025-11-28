import 'path.dart';
import 'container.dart';
import 'object.dart';

/// The ChoicePoint represents the point within the Story where
/// a Choice instance gets generated. The distinction is made
/// because the text of the Choice can be dynamically generated.
class RuntimeChoicePoint extends RuntimeObject {
  //----------------------------
  // INSTANCE VARIABLES

  RuntimePath? _pathOnChoice;

  bool hasCondition = false;
  bool hasStartContent = false;
  bool hasChoiceOnlyContent = false;
  bool onceOnly = false;
  bool isInvisibleDefault = false;

  //----------------------------
  // GETTERS & SETTERS

  RuntimePath? get pathOnChoice {
    // Resolve any relative paths to global ones as we come across them
    if (_pathOnChoice != null && _pathOnChoice!.isRelative) {
      final choiceTargetObj = choiceTarget;
      if (choiceTargetObj != null) {
        _pathOnChoice = choiceTargetObj.path;
      }
    }
    return _pathOnChoice;
  }

  set pathOnChoice(RuntimePath? value) {
    _pathOnChoice = value;
  }

  RuntimeContainer? get choiceTarget {
    return resolvePath(_pathOnChoice!).container;
  }

  String get pathStringOnChoice {
    return compactPathString(pathOnChoice!);
  }

  set pathStringOnChoice(String value) {
    pathOnChoice = RuntimePath.fromComponentsString(value);
  }

  int get flags {
    int flags = 0;
    if (hasCondition) flags |= 1;
    if (hasStartContent) flags |= 2;
    if (hasChoiceOnlyContent) flags |= 4;
    if (isInvisibleDefault) flags |= 8;
    if (onceOnly) flags |= 16;
    return flags;
  }

  set flags(int value) {
    hasCondition = (value & 1) > 0;
    hasStartContent = (value & 2) > 0;
    hasChoiceOnlyContent = (value & 4) > 0;
    isInvisibleDefault = (value & 8) > 0;
    onceOnly = (value & 16) > 0;
  }

  //----------------------------
  // CONSTRUCTORS

  RuntimeChoicePoint({bool? onceOnly}) {
    this.onceOnly = onceOnly ?? true;
  }

  //----------------------------
  // PUBLIC METHODS

  @override
  String toString() {
    final targetLineNum = debugLineNumberOfPath(pathOnChoice);
    String targetString = pathOnChoice?.toString() ?? '';

    if (targetLineNum != null) {
      targetString = ' line $targetLineNum($targetString)';
    }

    return 'Choice: -> $targetString';
  }
}
