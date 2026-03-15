import 'path.dart';
import 'pointer.dart';
import 'object.dart';
import 'container.dart';
import 'push_pop.dart';
import '../misc_helpers.dart';

class RuntimeDivert extends RuntimeObject {
  @override
  bool operator ==(covariant Object other) {
    if (identical(this, other)) return true;
    if (other is! RuntimeDivert) return false;
    if (hasVariableTarget != other.hasVariableTarget) return false;
    if (hasVariableTarget) {
      return variableDivertName == other.variableDivertName;
    } else {
      return targetPath == other.targetPath;
    }
  }

  //----------------------------
  // INSTANCE VARIABLES

  RuntimePath? _targetPath;
  RuntimePointer _targetPointer = RuntimePointer.nullPointer;

  String? variableDivertName;

  bool pushesToStack = false;

  RuntimePushPopType stackPushType = RuntimePushPopType.tunnel;

  bool isExternal = false;

  int externalArgs = 0;

  bool isConditional = false;

  //----------------------------
  // GETTERS & SETTERS

  RuntimePath? get targetPath {
    // Resolve any relative paths to global ones as we come across them
    if (_targetPath != null && _targetPath!.isRelative) {
      final targetObj = targetPointer.resolve();
      if (targetObj != null) {
        _targetPath = targetObj.path;
      }
    }
    return _targetPath;
  }

  set targetPath(RuntimePath? value) {
    _targetPath = value;
    _targetPointer = RuntimePointer.nullPointer;
  }

  RuntimePointer get targetPointer {
    if (_targetPointer.isNull) {
      final targetObj = resolvePath(_targetPath!).obj;

      if (_targetPath!.lastComponent!.isIndex) {
        if (targetObj == null) {
          throw Exception("targetObj is null");
        }
        _targetPointer.container = castOrNull<RuntimeContainer>(
          targetObj.parent,
        );
        _targetPointer.index = _targetPath!.lastComponent!.index;
      } else {
        _targetPointer = RuntimePointer.startOf(
          castOrNull<RuntimeContainer>(targetObj),
        );
      }
    }
    return _targetPointer.copy();
  }

  String? get targetPathString {
    if (targetPath == null) return null;
    return compactPathString(targetPath!);
  }

  set targetPathString(String? value) {
    if (value == null) {
      targetPath = null;
    } else {
      targetPath = RuntimePath.fromComponentsString(value);
    }
  }

  bool get hasVariableTarget => variableDivertName != null;

  @override
  int get hashCode {
    if (hasVariableTarget) {
      const variableTargetSalt = 12345;
      return variableDivertName.hashCode + variableTargetSalt;
    } else {
      const pathTargetSalt = 54321;
      return targetPath.hashCode + pathTargetSalt;
    }
  }

  //----------------------------
  // CONSTRUCTORS

  RuntimeDivert() : pushesToStack = false;

  RuntimeDivert.withStackPush(this.stackPushType) : pushesToStack = true;

  //----------------------------
  // PUBLIC METHODS

  @override
  String toString() {
    if (hasVariableTarget) {
      return 'Divert(variable: $variableDivertName)';
    } else if (targetPath == null) {
      return 'Divert(null)';
    } else {
      final sb = StringBuffer();

      var targetStr = targetPath.toString();
      final targetLineNum = debugLineNumberOfPath(targetPath!);
      if (targetLineNum != null) {
        targetStr = 'line $targetLineNum';
      }

      sb.write('Divert');

      if (isConditional) {
        sb.write('?');
      }

      if (pushesToStack) {
        if (stackPushType == RuntimePushPopType.function) {
          sb.write(' function');
        } else {
          sb.write(' tunnel');
        }
      }

      sb.write(' -> ');
      sb.write(targetPathString);

      sb.write(' (');
      sb.write(targetStr);
      sb.write(')');

      return sb.toString();
    }
  }
}
