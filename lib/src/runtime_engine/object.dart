import 'package:inkdart/src/runtime_engine/container.dart';
import 'package:inkdart/src/runtime_engine/debug_metadata.dart';
import 'package:inkdart/src/runtime_engine/path.dart';
import 'package:inkdart/src/runtime_engine/search_result.dart';

/// Base class for all ink runtime content.
class RuntimeObject {
  /// Runtime.Objects can be included in the main Story as a hierarchy.
  /// Usually parents are Container objects.
  RuntimeObject? parent;

  DebugMetadata? _debugMetadata;

  DebugMetadata? get debugMetadata {
    if (_debugMetadata == null) {
      if (parent != null) {
        return parent!.debugMetadata;
      }
    }
    return _debugMetadata;
  }

  set debugMetadata(DebugMetadata? value) {
    _debugMetadata = value;
  }

  DebugMetadata? get ownDebugMetadata => _debugMetadata;

  int? debugLineNumberOfPath(Path? path) {
    if (path == null) return null;

    // Try to get a line number from debug metadata
    final root = rootContentContainer;
    if (root != null) {
      final targetContent = root.contentAtPath(path).obj;
      if (targetContent != null) {
        final dm = targetContent.debugMetadata;
        if (dm != null) {
          return dm.startLineNumber;
        }
      }
    }

    return null;
  }

  Path? _path;
  Path get path {
    if (_path == null) {
      if (parent == null) {
        _path = Path.empty();
      } else {
        // Maintain a Stack so that the order of the components
        // is reversed when they're added to the Path.
        // We're iterating up the hierarchy from the leaves/children to the root.
        final comps = <Component>[];

        var child = this;
        var container = child.parent as Container?;

        while (container != null) {
          final namedChild = child as INamedContent?;
          if (namedChild != null && namedChild.hasValidName) {
            comps.insert(0, Component(namedChild.name));
          } else {
            comps.insert(0, Component.index(container.content.indexOf(child)));
          }

          child = container;
          container = container.parent as Container?;
        }

        _path = Path(comps);
      }
    }
    return _path!;
  }

  SearchResult resolvePath(Path path) {
    if (path.isRelative) {
      var nearestContainer = this as Container?;
      if (nearestContainer == null) {
        assert(
          parent != null,
          "Can't resolve relative path because we don't have a parent",
        );
        nearestContainer = parent as Container?;
        assert(nearestContainer != null, "Expected parent to be a container");
        assert(path.getComponent(0).isParent);
        path = path.tail;
      }

      return nearestContainer!.contentAtPath(path);
    } else {
      return rootContentContainer!.contentAtPath(path);
    }
  }

  Path convertPathToRelative(Path globalPath) {
    // 1. Find last shared ancestor
    // 2. Drill up using ".." style (actually represented as "^")
    // 3. Re-build downward chain from common ancestor

    final ownPath = path;

    final minPathLength = globalPath.length < ownPath.length
        ? globalPath.length
        : ownPath.length;
    var lastSharedPathCompIndex = -1;

    for (var i = 0; i < minPathLength; i++) {
      final ownComp = ownPath.getComponent(i);
      final otherComp = globalPath.getComponent(i);

      if (ownComp == otherComp) {
        lastSharedPathCompIndex = i;
      } else {
        break;
      }
    }

    // No shared path components, so just use global path
    if (lastSharedPathCompIndex == -1) return globalPath;

    final numUpwardsMoves = (ownPath.length - 1) - lastSharedPathCompIndex;

    final newPathComps = <Component>[];

    for (var up = 0; up < numUpwardsMoves; up++) {
      newPathComps.add(Component.parent());
    }

    for (
      var down = lastSharedPathCompIndex + 1;
      down < globalPath.length;
      down++
    ) {
      newPathComps.add(globalPath.getComponent(down));
    }

    return Path(newPathComps, isRelative: true);
  }

  // Find most compact representation for a path, whether relative or global
  String compactPathString(Path otherPath) {
    String? globalPathStr;
    String? relativePathStr;
    if (otherPath.isRelative) {
      relativePathStr = otherPath.componentsString;
      globalPathStr = path.pathByAppendingPath(otherPath).componentsString;
    } else {
      final relativePath = convertPathToRelative(otherPath);
      relativePathStr = relativePath.componentsString;
      globalPathStr = otherPath.componentsString;
    }

    if (relativePathStr!.length < globalPathStr!.length) {
      return relativePathStr;
    } else {
      return globalPathStr;
    }
  }

  Container? get rootContentContainer {
    var ancestor = this;
    while (ancestor.parent != null) {
      ancestor = ancestor.parent!;
    }
    return ancestor as Container?;
  }

  RuntimeObject() {}

  RuntimeObject copy() {
    throw UnimplementedError(
      '${runtimeType.toString()} doesn\'t support copying',
    );
  }

  void setChild<T extends RuntimeObject>(T? obj, T? value) {
    if (obj != null) {
      obj.parent = null;
    }

    obj = value;

    if (obj != null) {
      obj.parent = this;
    }
  }
}
