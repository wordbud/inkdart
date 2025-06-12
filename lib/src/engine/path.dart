class PathComponent {
  final int? index;
  final String? name;
  final bool isIndex;

  PathComponent(this.index) : name = null, isIndex = true;
  PathComponent.named(this.name) : index = null, isIndex = false;

  @override
  String toString() {
    if (isIndex) {
      return index.toString();
    } else {
      return name!;
    }
  }
}

class Path {
  final List<PathComponent> components;
  final bool isRelative;

  Path(this.components, {this.isRelative = false});
  Path.fromString(String pathString)
    : this(
        pathString
            .split('.')
            .map(
              (c) => c.startsWith('[') && c.endsWith(']')
                  ? PathComponent(int.parse(c.substring(1, c.length - 1)))
                  : PathComponent.named(c),
            )
            .toList(),
      );

  String get componentsString => components.map((c) => c.toString()).join('.');

  Path pathByAppendingComponent(PathComponent component) {
    var newComponents = List<PathComponent>.from(components);
    newComponents.add(component);
    return Path(newComponents, isRelative: isRelative);
  }

  @override
  String toString() => componentsString;
}
