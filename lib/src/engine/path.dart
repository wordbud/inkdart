/// Represents a path in the ink runtime hierarchy
class Path {
  final List<Component> components;
  final bool isRelative;

  Path(this.components, {this.isRelative = false});

  Path.empty() : components = [], isRelative = false;

  int get length => components.length;

  Component getComponent(int index) => components[index];

  Path get tail {
    if (components.isEmpty) return Path.empty();
    final tailComps = components.sublist(1);
    return Path(tailComps, isRelative: isRelative);
  }

  String get componentsString {
    if (components.isEmpty) return "";
    return components.map((c) => c.toString()).join(".");
  }

  Path pathByAppendingPath(Path pathToAppend) {
    final newComps = List<Component>.from(components);
    newComps.addAll(pathToAppend.components);
    return Path(newComps, isRelative: isRelative);
  }
}

/// Represents a component in a Path
class Component {
  final String name;
  final int? index;
  final bool isParent;

  Component(this.name) : index = null, isParent = false;
  Component.index(this.index) : name = "", isParent = false;
  Component.parent() : name = "^", index = null, isParent = true;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Component &&
        other.name == name &&
        other.index == index &&
        other.isParent == isParent;
  }

  @override
  int get hashCode => Object.hash(name, index, isParent);

  @override
  String toString() {
    if (isParent) return "^";
    if (index != null) return index.toString();
    return name;
  }
}
