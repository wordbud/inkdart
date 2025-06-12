import 'path.dart';
import 'container.dart';

abstract class Object {
  Object? parent;
  Path? _path;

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
