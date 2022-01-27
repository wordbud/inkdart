import 'package:equatable/equatable.dart';

class Path extends Equatable {
  //----------------------------
  // CONSTANTS

  static const parentId = "^";

  //----------------------------
  // INSTANCE VARIABLES

  final List<PathComponent> _components = [];
  final String _componentsString;
  final bool _isRelative;

  //----------------------------
  // GETTERS & SETTERS

  bool get isRelative => _isRelative;

  String get componentsString => _componentsString;

  int get componentCount => _components.length;

  PathComponent? get lastComponent =>
      _components.isNotEmpty ? _components.last : null;

  bool get containsNamedComponent {
    for (var i = 0; i < _components.length; i++) {
      if (!_components[i].isIndex) {
        return true;
      }
    }
    return false;
  }

  PathComponent? get head => _components.isNotEmpty ? _components.first : null;

  Path get tail {
    if (_components.length > 1) {
      final tailComps = _components.sublist(1, _components.length);
      return Path.fromComponents(tailComps);
    } else {
      return Path.fromComponents([], isRelative: true);
    }
  }

  @override
  List<Object?> get props => [
        _components,
        componentsString,
        isRelative,
      ];

  //----------------------------
  // CONSTRUCTORS

  Path()
      : _componentsString = componentsStringFromNull([], false),
        _isRelative = false;

  Path.fromHeadTail(
    PathComponent head,
    Path tail,
  )   : _componentsString =
            componentsStringFromNull([head] + tail._components, false),
        _isRelative = false {
    _components.add(head);
    _components.addAll(tail._components);
  }

  Path.fromComponents(List<PathComponent> components, {bool? isRelative})
      : _componentsString =
            componentsStringFromNull(components, isRelative ?? false),
        _isRelative = isRelative ?? false {
    _components.addAll(components);
  }

  Path.fromComponentsString(
    String componentsString,
  )   : _componentsString = componentsString,
        // When components start with ".", it indicates a relative path, e.g.
        //   .^.^.hello.5
        // is equivalent to file system style path:
        //  ../../hello/5
        //
        // Empty path, empty components
        // (path is to root, like "/" in file system)
        _isRelative =
            (componentsString.isNotEmpty && componentsString[0] == '.')
                ? true
                : false {
    final componentStrings = componentsString.split('.');
    for (final str in componentStrings) {
      if (str.isEmpty) {
        continue;
      }
      final int? index = int.tryParse(str);
      if (index != null) {
        _components.add(PathComponent.fromIndex(index));
      } else {
        _components.add(PathComponent.fromName(str));
      }
    }
  }

  //----------------------------
  // STATIC METHODS

  static String componentsStringFromNull(
    List<PathComponent> components,
    bool isRelative,
  ) {
    var generatedComponentsString = components.join('.');
    if (isRelative) generatedComponentsString = "." + generatedComponentsString;
    return generatedComponentsString;
  }

  //----------------------------
  // PUBLIC METHODS

  PathComponent getComponent(int index) => _components[index];

  Path pathByAppendingPath(Path pathToAppend) {
    final p = Path();

    var upwardMoves = 0;
    for (var i = 0; i < pathToAppend._components.length; i++) {
      if (pathToAppend._components[i].isParent) {
        upwardMoves++;
      } else {
        break;
      }
    }

    for (var i = 0; i < _components.length - upwardMoves; ++i) {
      p._components.add(_components[i]);
    }

    for (var i = upwardMoves; i < pathToAppend._components.length; ++i) {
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

  @override
  String toString() {
    return _componentsString;
  }
}

class PathComponent extends Equatable {
  //----------------------------
  // INSTANCE VARIABLES

  final int _index;
  final String? _name;

  //----------------------------
  // GETTERS & SETTERS

  int get index => _index;
  String? get name => _name;
  bool get isIndex {
    return _index >= 0;
  }

  bool get isParent {
    return _name == Path.parentId;
  }

  @override
  List<Object?> get props => [
        index,
        name,
      ];

  //----------------------------
  // CONSTRUCTORS

  PathComponent.fromIndex(int index)
      : _index = index,
        _name = null {
    assert(index >= 0);
  }

  PathComponent.fromName(String name)
      : _name = name,
        _index = -1 {
    assert(name.isNotEmpty);
  }

  //----------------------------
  // STATIC METHODS

  static PathComponent toParent() {
    return PathComponent.fromName(Path.parentId);
  }

  //----------------------------
  // PUBLIC METHODS

  @override
  String toString() {
    return name ?? index.toString();
  }
}
