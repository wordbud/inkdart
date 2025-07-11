import 'path.dart';
import 'pointer.dart';
import 'object.dart';
import 'container.dart';
import 'push_pop.dart';

class Divert extends RuntimeObject {
  @override
  bool operator ==(covariant Object other) {
    if (identical(this, other)) return true;
    if (other is! Divert) return false;
    if (hasVariableTarget != other.hasVariableTarget) return false;
    if (hasVariableTarget) {
      return variableDivertName == other.variableDivertName;
    } else {
      return targetPath == other.targetPath;
    }
  }

  //----------------------------
  // INSTANCE VARIABLES

  Path? _targetPath;
  Pointer _targetPointer = Pointer.nullPointer;

  String? variableDivertName;

  bool pushesToStack = false;

  PushPopType stackPushType = PushPopType.tunnel;

  bool isExternal = false;

  int externalArgs = 0;

  bool isConditional = false;

  //----------------------------
  // GETTERS & SETTERS

  Path? get targetPath {
    // Resolve any relative paths to global ones as we come across them
    if (_targetPath != null && _targetPath!.isRelative) {
      final targetObj = targetPointer.resolve();
      if (targetObj != null) {
        _targetPath = targetObj.path;
      }
    }
    return _targetPath;
  }

  set targetPath(Path? value) {
    _targetPath = value;
    _targetPointer = Pointer.nullPointer;
  }

  Pointer get targetPointer {
    if (_targetPointer.isNull) {
      final targetObj = resolvePath(_targetPath!).obj;

      if (_targetPath!.getComponent(_targetPath!.length - 1).isIndex) {
        _targetPointer.container = targetObj?.parent as RuntimeContainer?;
        _targetPointer.index = _targetPath!
            .getComponent(_targetPath!.length - 1)
            .index;
      } else {
        _targetPointer = Pointer.startOf(targetObj as RuntimeContainer);
      }
    }
    return _targetPointer;
  }

  String? get targetPathString {
    if (targetPath == null) return null;
    return targetPath.toString();
  }

  set targetPathString(String? value) {
    if (value == null) {
      targetPath = null;
    } else {
      targetPath = Path.fromComponentsString(value);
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

  Divert() : pushesToStack = false;

  Divert.withStackPush(this.stackPushType) : pushesToStack = true;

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
        if (stackPushType == PushPopType.function) {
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
