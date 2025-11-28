import 'object.dart';
import 'path.dart';
import 'container.dart';

class RuntimeVariableReference extends RuntimeObject {
  //----------------------------
  // INSTANCE VARIABLES

  // Normal named variable
  String? name;

  // Variable reference is actually a path for a visit (read) count
  RuntimePath? pathForCount;

  //----------------------------
  // GETTERS & SETTERS

  RuntimeContainer? get containerForCount {
    if (pathForCount == null) return null;
    return resolvePath(pathForCount!).container;
  }

  String? get pathStringForCount {
    if (pathForCount == null) return null;
    return compactPathString(pathForCount!);
  }

  set pathStringForCount(String? value) {
    if (value == null) {
      pathForCount = null;
    } else {
      pathForCount = RuntimePath.fromComponentsString(value);
    }
  }

  //----------------------------
  // CONSTRUCTORS

  RuntimeVariableReference([this.name]);

  //----------------------------
  // PUBLIC METHODS

  @override
  String toString() {
    if (name != null) {
      return 'var($name)';
    } else {
      final pathStr = pathStringForCount;
      return 'read_count($pathStr)';
    }
  }
}
