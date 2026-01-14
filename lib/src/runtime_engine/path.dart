import 'package:equatable/equatable.dart';

class RuntimePath extends Equatable {
  //----------------------------
  // CONSTANTS

  static const parentId = "^";

  //----------------------------
  // INSTANCE VARIABLES

  final List<RuntimePathComponent> _components = [];
  final bool _isRelative;

  //----------------------------
  // GETTERS & SETTERS

  bool get isRelative => _isRelative;

  /// Computed components string - built dynamically from _components
  String get componentsString {
    var result = _components.join('.');
    if (_isRelative) {
      result = '.$result';
    }
    return result;
  }

  int get length => _components.length;

  RuntimePathComponent? get lastComponent =>
      _components.isNotEmpty ? _components.last : null;

  bool get containsNamedComponent {
    for (var i = 0; i < _components.length; i++) {
      if (!_components[i].isIndex) {
        return true;
      }
    }
    return false;
  }

  RuntimePathComponent? get head =>
      _components.isNotEmpty ? _components.first : null;

  RuntimePath get tail {
    if (_components.length > 1) {
      final tailComps = _components.sublist(1, _components.length);
      return RuntimePath.fromComponents(tailComps);
    } else {
      return RuntimePath.fromComponents([], isRelative: true);
    }
  }

  @override
  List<Object?> get props => [_components, _isRelative];

  //----------------------------
  // CONSTRUCTORS

  RuntimePath() : _isRelative = false;

  RuntimePath.fromHeadTail(RuntimePathComponent head, RuntimePath tail)
    : _isRelative = false {
    _components.add(head);
    _components.addAll(tail._components);
  }

  RuntimePath.fromComponents(
    List<RuntimePathComponent> components, {
    bool? isRelative,
  }) : _isRelative = isRelative ?? false {
    _components.addAll(components);
  }

  RuntimePath.fromComponentsString(String inputComponentsString)
    // When components start with ".", it indicates a relative path, e.g.
    //   .^.^.hello.5
    // is equivalent to file system style path:
    //  ../../hello/5
    //
    // Empty path, empty components
    // (path is to root, like "/" in file system)
    : _isRelative =
          inputComponentsString.isNotEmpty && inputComponentsString[0] == '.' {
    var workingString = inputComponentsString;
    if (_isRelative && workingString.isNotEmpty) {
      workingString = workingString.substring(1);
    }
    final componentStrings = workingString.split('.');
    for (final str in componentStrings) {
      if (str.isEmpty) {
        continue;
      }
      // Distinguish between named components that start with a number
      // (e.g. "42somewhere") and indexed components
      final int? index = int.tryParse(str);
      if (index != null && str == index.toString()) {
        _components.add(RuntimePathComponent.fromIndex(index));
      } else {
        _components.add(RuntimePathComponent.fromName(str));
      }
    }
  }

  //----------------------------
  // PUBLIC METHODS

  RuntimePathComponent getComponent(int index) => _components[index];

  RuntimePath pathByAppendingPath(RuntimePath pathToAppend) {
    final p = RuntimePath();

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

  RuntimePath pathByAppendingComponent(RuntimePathComponent c) {
    final p = RuntimePath();
    p._components.addAll(_components);
    p._components.add(c);
    return p;
  }

  @override
  String toString() {
    return componentsString;
  }
}

class RuntimePathComponent extends Equatable {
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
    return _name == RuntimePath.parentId;
  }

  @override
  List<Object?> get props => [index, name];

  //----------------------------
  // CONSTRUCTORS

  RuntimePathComponent.fromIndex(int index) : _index = index, _name = null {
    assert(index >= 0);
  }

  RuntimePathComponent.fromName(String name) : _name = name, _index = -1 {
    assert(name.isNotEmpty);
  }

  //----------------------------
  // STATIC METHODS

  static RuntimePathComponent toParent() {
    return RuntimePathComponent.fromName(RuntimePath.parentId);
  }

  //----------------------------
  // PUBLIC METHODS

  @override
  String toString() {
    return name ?? index.toString();
  }
}
