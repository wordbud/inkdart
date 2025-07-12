import 'dart:math';

import 'container.dart';
import 'debug_metadata.dart';
import 'i_named_content.dart';
import 'path.dart';
import 'search_result.dart';

/// Base class for all ink runtime content.
///
/// (Class name changed from original 'Object' in C# code so as to
/// not conflict with Dart 'Object' type).
class RuntimeObject {
  //----------------------------
  // INSTANCE VARIABLES

  /// [RuntimeObject]s can be included in the main Story as a hierarchy.
  /// Usually parents are [RuntimeContainer] objects.
  RuntimeObject? parent;

  RuntimeDebugMetadata? _debugMetadata;

  RuntimePath? _path;

  //----------------------------
  // GETTERS & SETTERS

  RuntimeDebugMetadata? get debugMetadata =>
      _debugMetadata ?? parent?.debugMetadata;
  set debugMetadata(RuntimeDebugMetadata? value) => _debugMetadata = value;

  RuntimeDebugMetadata? get ownDebugMetadata => _debugMetadata;

  RuntimePath get path {
    if (_path == null) {
      if (parent == null) {
        _path = RuntimePath();
      } else {
        // Maintain a Stack so that the order of the components
        // is reversed when they're added to the Path.
        // We're iterating up the hierarchy from the leaves/children to the root.
        final List<RuntimePathComponent> comps = [];

        RuntimeObject child = this;
        RuntimeContainer? container = child.parent is RuntimeContainer
            ? child.parent as RuntimeContainer
            : null;

        while (container != null) {
          final namedChild = child is RuntimeINamedContent
              ? child as RuntimeINamedContent
              : null;
          if (namedChild != null && namedChild.hasValidName) {
            comps.insert(0, RuntimePathComponent.fromName(namedChild.name));
          } else {
            comps.insert(
              0,
              RuntimePathComponent.fromIndex(container.content.indexOf(child)),
            );
          }

          child = container;
          container = container.parent is RuntimeContainer
              ? container.parent as RuntimeContainer
              : null;
        }

        _path = RuntimePath.fromComponents(comps);
      }
    }

    return _path!;
  }

  RuntimeContainer? get rootContentContainer {
    RuntimeObject ancestor = this;
    while (ancestor.parent != null) {
      ancestor = ancestor.parent!;
    }
    return (ancestor is RuntimeContainer) ? ancestor : null;
  }

  @override
  int get hashCode => path.hashCode;

  //----------------------------
  // PUBLIC METHODS

  /// Override this method to provide a copy of the object.
  ///
  /// The non-overridden default implementation throws an error.
  RuntimeObject copy() {
    throw UnimplementedError(
      "${runtimeType.toString()} doesn't support copying",
    );
  }

  int? debugLineNumberOfPath(RuntimePath? path) {
    if (path == null) {
      return null;
    }

    // Try to get a line number from debug metadata
    final RuntimeObject? targetContent = rootContentContainer
        ?.contentAtPath(path)
        .obj;
    if (targetContent != null) {
      final dm = targetContent.debugMetadata;
      if (dm != null) {
        return dm.startLineNumber;
      }
    }

    return null;
  }

  RuntimeSearchResult resolvePath(RuntimePath path) {
    if (path.isRelative) {
      RuntimeContainer? nearestContainer = this is RuntimeContainer
          ? this as RuntimeContainer
          : null;

      if (nearestContainer != null) {
        assert(
          parent != null,
          "Can't resolve relative path because we don't have a parent",
        );
        nearestContainer = parent is RuntimeContainer
            ? parent as RuntimeContainer
            : null;
        assert(nearestContainer != null, "Expected parent to be a container");
        assert(path.getComponent(0).isParent);
        path = path.tail;
      }

      if (nearestContainer == null) {
        throw ("nearestContainer");
      }
      return nearestContainer.contentAtPath(path);
    } else {
      if (rootContentContainer == null) {
        throw ("contentContainer");
      }
      return rootContentContainer!.contentAtPath(path);
    }
  }

  RuntimePath convertPathToRelative(RuntimePath globalPath) {
    // 1. Find last shared ancestor
    // 2. Drill up using ".." style (actually represented as "^")
    // 3. Re-build downward chain from common ancestor

    final ownPath = path;

    final minPathLength = min(globalPath.length, ownPath.length);
    var lastSharedPathCompIndex = -1;

    for (var i = 0; i < minPathLength; i++) {
      var ownComp = ownPath.getComponent(i);
      var otherComp = globalPath.getComponent(i);

      if (ownComp == otherComp) {
        lastSharedPathCompIndex = i;
      } else {
        break;
      }
    }

    // No shared path components, so just use global path
    if (lastSharedPathCompIndex == -1) return globalPath;

    final numUpwardsMoves = (ownPath.length - 1) - lastSharedPathCompIndex;

    final List<RuntimePathComponent> newPathComps = [];

    for (var up = 0; up < numUpwardsMoves; up++) {
      newPathComps.add(RuntimePathComponent.toParent());
    }

    for (
      var down = lastSharedPathCompIndex + 1;
      down < globalPath.length;
      down++
    ) {
      newPathComps.add(globalPath.getComponent(down));
    }

    final relativePath = RuntimePath.fromComponents(
      newPathComps,
      isRelative: true,
    );
    return relativePath;
  }

  /// Find most compact representation for a path, whether relative or global
  String compactPathString(RuntimePath otherPath) {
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

    if (relativePathStr.length < globalPathStr.length) {
      return relativePathStr;
    } else {
      return globalPathStr;
    }
  }

  //----------------------------
  // OPERATORS

  @override
  bool operator ==(Object other) =>
      other is RuntimeObject && other.path == path;
}
