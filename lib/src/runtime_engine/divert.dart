import 'package:inkdart/src/runtime_engine/path.dart';
import 'package:inkdart/src/runtime_engine/pointer.dart';
import 'package:inkdart/src/runtime_engine/object.dart';
import 'package:inkdart/src/runtime_engine/container.dart';
import 'package:inkdart/src/runtime_engine/push_pop.dart';
import 'package:inkdart/src/runtime_engine/search_result.dart';

/// Represents a divert in the ink story, which can redirect the flow of execution
/// to another part of the story.
class Divert extends Object {
  Path? _targetPath;
  Pointer _targetPointer = Pointer.null_;

  /// The target path for this divert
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
    _targetPointer = Pointer.null_;
  }

  /// The target pointer for this divert
  Pointer get targetPointer {
    if (_targetPointer.isNull) {
      final targetObj = resolvePath(_targetPath!).obj;

      if (_targetPath!.getComponent(_targetPath!.length - 1).isIndex) {
        _targetPointer.container = targetObj?.parent as Container?;
        _targetPointer.index = _targetPath!
            .getComponent(_targetPath!.length - 1)
            .index;
      } else {
        _targetPointer = Pointer.startOf(targetObj as Container);
      }
    }
    return _targetPointer;
  }

  /// The target path as a string
  String? get targetPathString {
    if (targetPath == null) return null;
    return targetPath.toString();
  }

  set targetPathString(String? value) {
    if (value == null) {
      targetPath = null;
    } else {
      targetPath = Path.fromString(value);
    }
  }

  /// The name of the variable target if this is a variable divert
  String? variableDivertName;

  /// Whether this divert targets a variable
  bool get hasVariableTarget => variableDivertName != null;

  /// Whether this divert pushes to the call stack
  bool pushesToStack = false;

  /// The type of stack push if this is a stack push divert
  PushPopType? stackPushType;

  /// Whether this is an external divert
  bool isExternal = false;

  /// Number of arguments for external diverts
  int externalArgs = 0;

  /// Whether this is a conditional divert
  bool isConditional = false;

  Divert() {
    pushesToStack = false;
  }

  Divert.withStackPush(PushPopType stackPushType) {
    pushesToStack = true;
    this.stackPushType = stackPushType;
  }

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

  /// Resolves a path to a search result
  SearchResult resolvePath(Path path) {
    if (path.isRelative) {
      Container? nearestContainer = parent as Container?;
      if (nearestContainer == null) {
        if (parent == null) {
          throw Exception(
            "Can't resolve relative path because we don't have a parent",
          );
        }
        nearestContainer = parent!.parent as Container?;
        if (nearestContainer == null) {
          throw Exception("Expected parent to be a container");
        }
        if (!path.getComponent(0).isParent) {
          throw Exception("Expected first component to be parent");
        }
        path = path.tail;
      }
      return nearestContainer.contentAtPath(path);
    } else {
      return (parent as Container).contentAtPath(path);
    }
  }

  /// Gets the debug line number for a path
  int? debugLineNumberOfPath(Path path) {
    if (path == null) return null;

    // Try to get a line number from debug metadata
    final root = parent as Container?;
    if (root != null) {
      final targetContent = root.contentAtPath(path).obj;
      if (targetContent != null) {
        final obj = targetContent as Object;
        final dm = obj.ownDebugMetadata;
        if (dm != null) {
          return dm.startLineNumber;
        }
      }
    }
    return null;
  }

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
