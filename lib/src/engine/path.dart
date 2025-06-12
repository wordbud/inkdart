import 'dart:collection';

/// Immutable component of a path, either a name or an index
class PathComponent {
  final int index;
  final String? name;
  bool get isIndex => index >= 0;
  bool get isParent => name == Path.parentId;

  PathComponent(this.index, this.name) {
    assert(index >= 0 || (name != null && name!.isNotEmpty));
  }

  PathComponent.index(int index) : this(index, null);
  PathComponent.name(String name) : this(-1, name);

  static PathComponent toParent() => PathComponent.name(Path.parentId);

  @override
  String toString() => isIndex ? index.toString() : name!;

  @override
  bool operator ==(Object other) {
    if (other is! PathComponent) return false;
    if (isIndex != other.isIndex) return false;
    return isIndex ? index == other.index : name == other.name;
  }

  @override
  int get hashCode => isIndex ? index : name.hashCode;
}

/// Represents a path in the ink story, similar to a file system path.
class Path {
  static const String parentId = '^';
  final List<PathComponent> _components = [];
  bool isRelative = false;
  String? _componentsString;

  Path();
  Path.self() : isRelative = true;

  Path.fromComponents(
    Iterable<PathComponent> components, {
    bool relative = false,
  }) {
    _components.addAll(components);
    isRelative = relative;
  }

  Path.fromString(String componentsString) {
    this.componentsString = componentsString;
  }

  PathComponent? get head => _components.isNotEmpty ? _components.first : null;

  Path get tail {
    if (_components.length >= 2) {
      return Path.fromComponents(_components.sublist(1));
    }
    return Path.self();
  }

  int get length => _components.length;

  PathComponent? get lastComponent =>
      _components.isNotEmpty ? _components.last : null;

  bool get containsNamedComponent => _components.any((comp) => !comp.isIndex);

  PathComponent getComponent(int index) => _components[index];

  Path pathByAppendingPath(Path pathToAppend) {
    final p = Path();
    int upwardMoves = 0;

    for (var i = 0; i < pathToAppend._components.length; i++) {
      if (pathToAppend._components[i].isParent) {
        upwardMoves++;
      } else {
        break;
      }
    }

    for (var i = 0; i < _components.length - upwardMoves; i++) {
      p._components.add(_components[i]);
    }

    for (var i = upwardMoves; i < pathToAppend._components.length; i++) {
      p._components.add(pathToAppend._components[i]);
    }

    return p;
  }

  Path pathByAppendingComponent(PathComponent c) {
    final p = Path();
    p._components.addAll(_components);
    p._components.add(c);
    return p;
  }

  String get componentsString {
    if (_componentsString == null) {
      _componentsString = _components.map((c) => c.toString()).join('.');
      if (isRelative) _componentsString = '.$_componentsString';
    }
    return _componentsString!;
  }

  set componentsString(String value) {
    _components.clear();
    _componentsString = value;

    if (value.isEmpty) return;

    if (value[0] == '.') {
      isRelative = true;
      value = value.substring(1);
    } else {
      isRelative = false;
    }

    final componentStrings = value.split('.');
    for (final str in componentStrings) {
      final index = int.tryParse(str);
      if (index != null) {
        _components.add(PathComponent.index(index));
      } else {
        _components.add(PathComponent.name(str));
      }
    }
  }

  @override
  String toString() => componentsString;

  @override
  bool operator ==(Object other) {
    if (other is! Path) return false;
    if (other._components.length != _components.length) return false;
    if (other.isRelative != isRelative) return false;

    for (var i = 0; i < _components.length; i++) {
      if (_components[i] != other._components[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => toString().hashCode;
}
