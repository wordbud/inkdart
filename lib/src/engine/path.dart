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
  final String components;

  Path(this.components);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Path && other.components == components;
  }

  @override
  int get hashCode => components.hashCode;

  Path pathByAppendingPath(Path pathToAppend) {
    var newComponents = List<String>.from(components.split('.'))
      ..addAll(pathToAppend.components.split('.'));
    return Path(newComponents.join('.'));
  }

  Path pathByAppendingComponent(String component) {
    var newComponents = List<String>.from(components.split('.'))
      ..add(component);
    return Path(newComponents.join('.'));
  }

  Path get tail {
    if (components.length >= 2) {
      var tailComps = components.split('.').sublist(1);
      return Path(tailComps.join('.'));
    } else {
      return Path('');
    }
  }

  @override
  String toString() => components;

  int get length => components.split('.').length;

  String getComponent(int index) {
    return components.split('.')[index];
  }
}
