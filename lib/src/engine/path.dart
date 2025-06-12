/// A component of a path
class PathComponent {
  final int index;
  final String? name;
  final bool isParent;

  PathComponent(this.index, {this.name, this.isParent = false});

  bool get isIndex => !isParent && name == null;

  @override
  String toString() {
    if (isIndex) {
      return index.toString();
    } else {
      return name!;
    }
  }
}

/// A path to a specific object in the story
class Path {
  final List<String> components;
  final String componentsString;

  Path(String pathString)
    : components = pathString.split('.'),
      componentsString = pathString;

  Path.fromString(String pathString) : this(pathString);

  Path pathByAppendingPath(Path pathToAppend) {
    var newComponents = List<String>.from(components);
    newComponents.addAll(pathToAppend.components);
    return Path(newComponents.join('.'));
  }

  Path pathByAppendingComponent(String component) {
    var newComponents = List<String>.from(components);
    newComponents.add(component);
    return Path(newComponents.join('.'));
  }

  Path get tail {
    if (components.length >= 2) {
      var tailComps = components.sublist(1);
      return Path(tailComps.join('.'));
    } else {
      return Path('');
    }
  }

  @override
  String toString() => componentsString;

  int get length => components.length;

  String getComponent(int index) {
    return components[index];
  }
}
