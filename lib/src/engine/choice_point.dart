import 'path.dart';
import 'container.dart';
import 'object.dart';

/// The ChoicePoint represents the point within the Story where
/// a Choice instance gets generated. The distinction is made
/// because the text of the Choice can be dynamically generated.
class ChoicePoint extends Object {
  Path? _pathOnChoice;

  Path? get pathOnChoice {
    // Resolve any relative paths to global ones as we come across them
    if (_pathOnChoice != null && _pathOnChoice!.isRelative) {
      final choiceTargetObj = choiceTarget;
      if (choiceTargetObj != null) {
        _pathOnChoice = choiceTargetObj.path;
      }
    }
    return _pathOnChoice;
  }

  set pathOnChoice(Path? value) {
    _pathOnChoice = value;
  }

  Container? get choiceTarget {
    return resolvePath(_pathOnChoice)?.container;
  }

  String? get pathStringOnChoice {
    return compactPathString(pathOnChoice);
  }

  set pathStringOnChoice(String? value) {
    if (value != null) {
      pathOnChoice = Path.fromString(value);
    }
  }

  bool hasCondition = false;
  bool hasStartContent = false;
  bool hasChoiceOnlyContent = false;
  bool onceOnly = false;
  bool isInvisibleDefault = false;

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

  ChoicePoint({bool? onceOnly}) {
    this.onceOnly = onceOnly ?? true;
  }

  @override
  String toString() {
    final targetLineNum = debugLineNumberOfPath(pathOnChoice);
    String targetString = pathOnChoice?.toString() ?? '';

    if (targetLineNum != null) {
      targetString = ' line $targetLineNum($targetString)';
    }

    return 'Choice: -> $targetString';
  }

  SearchResult? resolvePath(Path? path) {
    if (path == null) return null;

    if (path.isRelative) {
      var nearestContainer = this as Container?;
      if (nearestContainer == null) {
        if (parent == null) {
          throw Exception(
            "Can't resolve relative path because we don't have a parent",
          );
        }
        nearestContainer = parent as Container?;
        if (nearestContainer == null) {
          throw Exception("Expected parent to be a container");
        }
        if (!path.components.first.isParent) {
          throw Exception("Expected first component to be parent");
        }
        path = path.tail;
      }
      var result = nearestContainer.contentAtPath(path);
      return result != null
          ? SearchResult(obj: result, container: nearestContainer)
          : null;
    } else {
      var root = rootContentContainer;
      if (root == null) return null;
      var result = root.contentAtPath(path);
      return result != null ? SearchResult(obj: result, container: root) : null;
    }
  }

  String? compactPathString(Path? otherPath) {
    if (otherPath == null) return null;

    String? globalPathStr;
    String? relativePathStr;

    if (otherPath.isRelative) {
      relativePathStr = otherPath.componentsString;
      globalPathStr = path.pathByAppendingPath(otherPath).componentsString;
    } else {
      var relativePath = convertPathToRelative(otherPath);
      relativePathStr = relativePath.componentsString;
      globalPathStr = otherPath.componentsString;
    }

    if (relativePathStr.length < globalPathStr.length) {
      return relativePathStr;
    } else {
      return globalPathStr;
    }
  }

  Path convertPathToRelative(Path globalPath) {
    var ownPath = path;
    var minPathLength = globalPath.components.length < ownPath.components.length
        ? globalPath.components.length
        : ownPath.components.length;
    var lastSharedPathCompIndex = -1;

    for (var i = 0; i < minPathLength; i++) {
      var ownComp = ownPath.components[i];
      var otherComp = globalPath.components[i];

      if (ownComp.index == otherComp.index && ownComp.name == otherComp.name) {
        lastSharedPathCompIndex = i;
      } else {
        break;
      }
    }

    if (lastSharedPathCompIndex == -1) {
      return globalPath;
    }

    var numUpwardsMoves =
        (ownPath.components.length - 1) - lastSharedPathCompIndex;
    var newPathComps = <PathComponent>[];

    for (var up = 0; up < numUpwardsMoves; up++) {
      newPathComps.add(PathComponent.named('^'));
    }

    for (
      var down = lastSharedPathCompIndex + 1;
      down < globalPath.components.length;
      down++
    ) {
      newPathComps.add(globalPath.components[down]);
    }

    return Path(newPathComps, isRelative: true);
  }

  int? debugLineNumberOfPath(Path? path) {
    if (path == null) return null;

    var root = rootContentContainer;
    if (root != null) {
      var targetContent = root.contentAtPath(path);
      if (targetContent != null) {
        var dm = targetContent.debugMetadata;
        if (dm != null) {
          return dm.startLineNumber;
        }
      }
    }
    return null;
  }

  Container? get rootContentContainer {
    var ancestor = parent;
    while (ancestor?.parent != null) {
      ancestor = ancestor?.parent;
    }
    return ancestor is Container ? ancestor : null;
  }
}

class SearchResult {
  final Object? obj;
  final Container? container;
  final bool approximate;

  SearchResult({this.obj, this.container, this.approximate = false});
}
