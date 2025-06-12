import 'dart:collection';
import 'package:inkdart/src/runtime_engine/object.dart';
import 'package:inkdart/src/runtime_engine/path.dart';
import 'package:inkdart/src/runtime_engine/search_result.dart';
import 'package:inkdart/src/runtime_engine/i_named_content.dart';
import 'package:inkdart/src/runtime_engine/string_value.dart';

/// A container that can hold other objects and named content
class Container extends RuntimeObject implements INamedContent {
  @override
  String? name;
  final List<RuntimeObject> _content = [];
  Map<String, INamedContent> namedContent = {};

  bool visitsShouldBeCounted = false;
  bool turnIndexShouldBeCounted = false;
  bool countingAtStartOnly = false;

  Path? _pathToFirstLeafContent;

  Container() {
    namedContent = {};
  }

  List<RuntimeObject> get content => _content;
  set content(List<RuntimeObject> value) {
    addContentList(value);
  }

  Map<String, RuntimeObject>? get namedOnlyContent {
    final namedOnlyContentDict = <String, RuntimeObject>{};

    for (final kvPair in namedContent.entries) {
      namedOnlyContentDict[kvPair.key] = kvPair.value as RuntimeObject;
    }

    for (final c in content) {
      if (c is INamedContent && c.hasValidName) {
        namedOnlyContentDict.remove((c as INamedContent).name);
      }
    }

    return namedOnlyContentDict.isEmpty ? null : namedOnlyContentDict;
  }

  set namedOnlyContent(Map<String, RuntimeObject>? value) {
    final existingNamedOnly = namedOnlyContent;
    if (existingNamedOnly != null) {
      for (final kvPair in existingNamedOnly.entries) {
        namedContent.remove(kvPair.key);
      }
    }

    if (value == null) return;

    for (final kvPair in value.entries) {
      if (kvPair.value is INamedContent) {
        addToNamedContentOnly(kvPair.value as INamedContent);
      }
    }
  }

  int get countFlags {
    int flags = 0;
    if (visitsShouldBeCounted) flags |= CountFlags.visits;
    if (turnIndexShouldBeCounted) flags |= CountFlags.turns;
    if (countingAtStartOnly) flags |= CountFlags.countStartOnly;

    // If we're only storing CountStartOnly, it serves no purpose
    if (flags == CountFlags.countStartOnly) {
      flags = 0;
    }

    return flags;
  }

  set countFlags(int value) {
    if ((value & CountFlags.visits) > 0) visitsShouldBeCounted = true;
    if ((value & CountFlags.turns) > 0) turnIndexShouldBeCounted = true;
    if ((value & CountFlags.countStartOnly) > 0) countingAtStartOnly = true;
  }

  @override
  bool get hasValidName => name != null && name!.isNotEmpty;

  Path get pathToFirstLeafContent {
    if (_pathToFirstLeafContent == null) {
      _pathToFirstLeafContent = path.pathByAppendingPath(
        internalPathToFirstLeafContent,
      );
    }
    return _pathToFirstLeafContent!;
  }

  Path get internalPathToFirstLeafContent {
    final components = <PathComponent>[];
    Container? container = this;
    while (container != null) {
      if (container.content.isNotEmpty) {
        components.add(PathComponent(0));
        container = container.content[0] is Container
            ? container.content[0] as Container
            : null;
      } else {
        break;
      }
    }
    return Path(components);
  }

  void addContent(RuntimeObject contentObj) {
    content.add(contentObj);

    if (contentObj.parent != null) {
      throw Exception('content is already in ${contentObj.parent}');
    }

    contentObj.parent = this;
    tryAddNamedContent(contentObj);
  }

  void addContentList(List<RuntimeObject> contentList) {
    for (final c in contentList) {
      addContent(c);
    }
  }

  void insertContent(RuntimeObject contentObj, int index) {
    content.insert(index, contentObj);

    if (contentObj.parent != null) {
      throw Exception('content is already in ${contentObj.parent}');
    }

    contentObj.parent = this;
    tryAddNamedContent(contentObj);
  }

  void tryAddNamedContent(RuntimeObject contentObj) {
    if (contentObj is INamedContent && contentObj.hasValidName) {
      addToNamedContentOnly(contentObj as INamedContent);
    }
  }

  void addToNamedContentOnly(INamedContent namedContentObj) {
    assert(
      namedContentObj is RuntimeObject,
      'Can only add RuntimeObjects to a RuntimeContainer',
    );
    final runtimeObj = namedContentObj as RuntimeObject;
    runtimeObj.parent = this;

    namedContent[namedContentObj.name!] = namedContentObj;
  }

  void addContentsOfContainer(Container otherContainer) {
    content.addAll(otherContainer.content);
    for (final obj in otherContainer.content) {
      obj.parent = this;
      tryAddNamedContent(obj);
    }
  }

  RuntimeObject? contentWithPathComponent(PathComponent component) {
    if (component.isIndex) {
      if (component.index >= 0 && component.index < content.length) {
        return content[component.index];
      }
      return null;
    } else if (component.isParent) {
      return parent;
    } else {
      return namedContent[component.name] as RuntimeObject?;
    }
  }

  SearchResult contentAtPath(
    Path path, {
    int partialPathStart = 0,
    int partialPathLength = -1,
  }) {
    if (partialPathLength == -1) {
      partialPathLength = path.length;
    }

    final result = SearchResult();
    result.approximate = false;

    Container? currentContainer = this;
    RuntimeObject? currentObj = this;

    for (int i = partialPathStart; i < partialPathLength; ++i) {
      final comp = path.getComponent(i);

      if (currentContainer == null) {
        result.approximate = true;
        break;
      }

      final foundObj = currentContainer.contentWithPathComponent(comp);

      if (foundObj == null) {
        result.approximate = true;
        break;
      }

      final nextContainer = foundObj is Container ? foundObj : null;
      if (i < partialPathLength - 1 && nextContainer == null) {
        result.approximate = true;
        break;
      }

      currentObj = foundObj;
      currentContainer = nextContainer;
    }

    result.obj = currentObj;
    return result;
  }

  void _buildStringOfHierarchy(
    StringBuffer sb,
    int indentation,
    RuntimeObject? pointedObj,
  ) {
    void appendIndentation() {
      const spacesPerIndent = 4;
      for (int i = 0; i < spacesPerIndent * indentation; ++i) {
        sb.write(' ');
      }
    }

    appendIndentation();
    sb.write('[');

    if (hasValidName) {
      sb.write(' ($name)');
    }

    if (this == pointedObj) {
      sb.write('  <---');
    }

    sb.writeln();

    indentation++;

    for (int i = 0; i < content.length; ++i) {
      final obj = content[i];

      if (obj is Container) {
        obj._buildStringOfHierarchy(sb, indentation, pointedObj);
      } else {
        appendIndentation();
        if (obj is StringValue) {
          sb.write('"');
          sb.write(obj.toString().replaceAll('\n', '\\n'));
          sb.write('"');
        } else {
          sb.write(obj.toString());
        }
      }

      if (i != content.length - 1) {
        sb.write(',');
      }

      if (!(obj is Container) && obj == pointedObj) {
        sb.write('  <---');
      }

      sb.writeln();
    }

    final onlyNamed = <String, INamedContent>{};

    for (final objKV in namedContent.entries) {
      if (!content.contains(objKV.value as RuntimeObject)) {
        onlyNamed[objKV.key] = objKV.value;
      }
    }

    if (onlyNamed.isNotEmpty) {
      appendIndentation();
      sb.writeln('-- named: --');

      for (final objKV in onlyNamed.entries) {
        assert(objKV.value is Container, 'Can only print out named Containers');
        final container = objKV.value as Container;
        container._buildStringOfHierarchy(sb, indentation, pointedObj);
        sb.writeln();
      }
    }

    indentation--;

    appendIndentation();
    sb.write(']');
  }

  String buildStringOfHierarchy() {
    final sb = StringBuffer();
    _buildStringOfHierarchy(sb, 0, null);
    return sb.toString();
  }
}

/// Flags for counting behavior
class CountFlags {
  static const int visits = 1;
  static const int turns = 2;
  static const int countStartOnly = 4;
}
