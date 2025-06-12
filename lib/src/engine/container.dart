import 'package:inkdart/src/engine/object.dart';
import 'package:inkdart/src/engine/path.dart';

class Container extends Object {
  List<Object> content = [];
  Map<String, Object> namedContent = {};
  @override
  set parent(Object? value) {
    super.parent = value;
  }

  late Path path;

  Container() {
    path = Path([]);
  }

  void addContent(Object obj) {
    content.add(obj);
    if (obj is Container) {
      obj.parent = this;
    }
  }

  void addToNamedContentOnly(Object obj) {
    if (obj is INamedContent) {
      namedContent[obj.name] = obj;
    }
  }

  Object? contentAtPath(Path path, {int? partialPathLength}) {
    var length = partialPathLength ?? path.components.length;
    var currentContainer = this;
    var currentObj = this;

    for (var i = 0; i < length; i++) {
      var comp = path.components[i];
      if (comp.isIndex) {
        if (currentContainer == null) {
          throw Exception("Failed to find content at path $path");
        }
        if (comp.index! >= currentContainer.content.length) {
          throw Exception("Failed to find content at path $path");
        }
        currentObj = currentContainer.content[comp.index!];
        currentContainer = currentObj is Container ? currentObj : null;
      } else {
        if (currentContainer == null) {
          throw Exception("Failed to find content at path $path");
        }
        if (!currentContainer.namedContent.containsKey(comp.name)) {
          throw Exception("Failed to find content at path $path");
        }
        currentObj = currentContainer.namedContent[comp.name]!;
        currentContainer = currentObj is Container ? currentObj : null;
      }
    }

    return currentObj;
  }
}

abstract class INamedContent {
  String get name;
}
