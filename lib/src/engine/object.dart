import 'path.dart';
import 'container.dart';

class DebugMetadata {
  final int startLineNumber;
  final int endLineNumber;
  final String? fileName;
  final String? sourceName;

  DebugMetadata({
    required this.startLineNumber,
    required this.endLineNumber,
    this.fileName,
    this.sourceName,
  });
}

abstract class Object {
  Object? parent;
  Path? _path;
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

  Path get path {
    if (_path == null) {
      if (parent == null) {
        _path = Path([]);
      } else {
        var comps = <PathComponent>[];
        var child = this;
        var container = child.parent as Container?;

        while (container != null) {
          if (child is INamedContent && child.hasValidName) {
            comps.insert(0, PathComponent.named(child.name));
          } else {
            comps.insert(0, PathComponent(container.content.indexOf(child)));
          }

          child = container;
          container = container.parent as Container?;
        }

        _path = Path(comps);
      }
    }
    return _path!;
  }
}
