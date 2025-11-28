import 'i_named_content.dart';
import 'object.dart';
import 'path.dart';
import 'search_result.dart';
import 'value.dart';
import '../misc_helpers.dart';

class RuntimeContainer extends RuntimeObject implements RuntimeINamedContent {
  //----------------------------
  // INSTANCE VARIABLES

  @override
  String name = "";

  final List<RuntimeObject> _content = [];
  final Map<String, RuntimeINamedContent> namedContent = {};

  bool visitsShouldBeCounted = false;
  bool turnIndexShouldBeCounted = false;
  bool countingAtStartOnly = false;

  RuntimePath? _pathToFirstLeafContent;

  //----------------------------
  // GETTERS & SETTERS

  List<RuntimeObject> get content => _content;
  set content(List<RuntimeObject> value) => addContentList(value);

  Map<String, RuntimeObject>? get namedOnlyContent {
    Map<String, RuntimeObject>? namedOnlyContentDict = {};
    for (final kvPair in namedContent.entries) {
      namedOnlyContentDict[kvPair.key] = kvPair.value as RuntimeObject;
    }

    for (var c in content) {
      final named = c is RuntimeINamedContent
          ? c as RuntimeINamedContent
          : null;
      if (named != null && named.hasValidName) {
        namedOnlyContentDict.remove(named.name);
      }
    }

    if (namedOnlyContentDict.isEmpty) {
      namedOnlyContentDict = null;
    }

    return namedOnlyContentDict;
  }

  set namedOnlyContent(Map<String, RuntimeObject>? value) {
    final existingNamedOnly = namedOnlyContent;
    if (existingNamedOnly != null) {
      for (final kvPair in existingNamedOnly.entries) {
        namedContent.remove(kvPair.key);
      }
    }

    if (value == null) {
      return;
    }

    for (final kvPair in value.entries) {
      final named = kvPair.value is RuntimeINamedContent
          ? kvPair.value as RuntimeINamedContent
          : null;
      if (named != null) {
        addToNamedContentOnly(named);
      }
    }
  }

  int get countFlags {
    int flags = 0;
    if (visitsShouldBeCounted) {
      flags |= _intForCountFlagsValue(_CountFlags.visits);
    }
    if (turnIndexShouldBeCounted) {
      flags |= _intForCountFlagsValue(_CountFlags.turns);
    }
    if (countingAtStartOnly) {
      flags |= _intForCountFlagsValue(_CountFlags.countStartOnly);
    }

    // If we're only storing CountStartOnly, it serves no purpose,
    // since it's dependent on the other two to be used at all.
    // (e.g. for setting the fact that *if* a gather or choice's
    // content is counted, then is should only be counter at the start)
    // So this is just an optimisation for storage.
    if (flags == _intForCountFlagsValue(_CountFlags.countStartOnly)) {
      flags = 0;
    }

    return flags;
  }

  set countFlags(int value) {
    if ((value & _intForCountFlagsValue(_CountFlags.visits)) > 0) {
      visitsShouldBeCounted = true;
    }
    if ((value & _intForCountFlagsValue(_CountFlags.turns)) > 0) {
      turnIndexShouldBeCounted = true;
    }
    if ((value & _intForCountFlagsValue(_CountFlags.countStartOnly)) > 0) {
      countingAtStartOnly = true;
    }
  }

  @override
  bool get hasValidName => name.isNotEmpty;

  RuntimePath get pathToFirstLeafContent {
    _pathToFirstLeafContent ??= path.pathByAppendingPath(
      internalPathToFirstLeafContent,
    );

    return _pathToFirstLeafContent!;
  }

  RuntimePath get internalPathToFirstLeafContent {
    final List<RuntimePathComponent> components = [];
    RuntimeContainer? container = this;
    while (container != null) {
      if (container.content.isNotEmpty) {
        components.add(RuntimePathComponent.fromIndex(0));
        container = container.content.first is RuntimeContainer
            ? container.content.first as RuntimeContainer
            : null;
      } else {
        container = null;
      }
    }
    return RuntimePath.fromComponents(components);
  }

  //----------------------------
  // PUBLIC METHODS

  void addContentObj(RuntimeObject contentObj) {
    _content.add(contentObj);

    if (contentObj.parent != null) {
      throw Exception("content is already in ${contentObj.parent!}");
    }

    contentObj.parent = this;

    tryAddNamedContent(contentObj);
  }

  void addContentList(List<RuntimeObject> contentList) {
    for (final c in contentList) {
      addContentObj(c);
    }
  }

  void insertContent(RuntimeObject contentObj, int index) {
    content.insert(index, contentObj);

    if (contentObj.parent != null) {
      throw Exception("content is already in ${contentObj.parent!}");
    }

    contentObj.parent = this;

    tryAddNamedContent(contentObj);
  }

  void tryAddNamedContent(RuntimeObject contentObj) {
    final namedContentObj = contentObj is RuntimeINamedContent
        ? contentObj as RuntimeINamedContent
        : null;
    if (namedContentObj != null && namedContentObj.hasValidName) {
      addToNamedContentOnly(namedContentObj);
    }
  }

  void addToNamedContentOnly(RuntimeINamedContent namedContentObj) {
    assert(
      namedContentObj is RuntimeObject,
      "Can only add RuntimeObjects to a Runtime.Container",
    );
    final runtimeObj = namedContentObj as RuntimeObject;
    runtimeObj.parent = this;

    namedContent[namedContentObj.name] = namedContentObj;
  }

  void addContentsOfContainer(RuntimeContainer otherContainer) {
    content.addAll(otherContainer.content);
    for (final obj in otherContainer.content) {
      obj.parent = this;
      tryAddNamedContent(obj);
    }
  }

  RuntimeSearchResult contentAtPath(
    RuntimePath path, {
    int partialPathStart = 0,
    int partialPathLength = -1,
  }) {
    if (partialPathLength == -1) {
      partialPathLength = path.length;
    }

    final result = RuntimeSearchResult();
    result.approximate = false;

    RuntimeContainer? currentContainer = this;
    RuntimeObject currentObj = this;

    for (var i = partialPathStart; i < partialPathLength; i++) {
      final comp = path.getComponent(i);

      // Path component was wrong type
      if (currentContainer == null) {
        result.approximate = true;
        break;
      }

      final foundObj = currentContainer._contentWithPathComponent(comp);

      // Couldn't resolve entire path?
      if (foundObj == null) {
        result.approximate = true;
        break;
      }

      // Are we about to loop into another container?
      // Is the object a container as expected? It might
      // no longer be if the content has shuffled around, so what
      // was originally a container no longer is.
      var nextContainer = castOrNull<RuntimeContainer>(foundObj);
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

  void buildStringOfHierarchy(
    StringBuffer sb,
    int indentation,
    RuntimeObject? pointedObj,
  ) {
    void appendIndentation() {
      const int spacesPerIndent = 4;
      for (var i = 0; i < spacesPerIndent * indentation; i++) {
        sb.write(" ");
      }
    }

    appendIndentation();
    sb.write("[");

    if (hasValidName) {
      sb.write(" ($name)");
    }

    if (this == pointedObj) {
      sb.write("  <---");
    }

    sb.write("\n");

    indentation++;

    for (int i = 0; i < content.length; i++) {
      final obj = content[i];

      if (obj is RuntimeContainer) {
        final RuntimeContainer container = obj;

        container.buildStringOfHierarchy(sb, indentation, pointedObj);
      } else {
        appendIndentation();
        if (obj is RuntimeStringValue) {
          sb.write("\"");
          sb.write(obj.toString().replaceAll("\n", "\\n"));
          sb.write("\"");
        } else {
          sb.write(obj.toString());
        }
      }

      if (i != content.length - 1) {
        sb.write(",");
      }

      if (obj is! RuntimeContainer && obj == pointedObj) {
        sb.write("  <---");
      }

      sb.write("\n");
    }

    final Map<String, RuntimeINamedContent> onlyNamed = {};

    for (final objKV in namedContent.entries) {
      if (content.contains(objKV.value as RuntimeObject)) {
        continue;
      } else {
        onlyNamed[objKV.key] = objKV.value;
      }
    }

    if (onlyNamed.isNotEmpty) {
      appendIndentation();
      sb.writeln("-- named: --");

      for (final objKV in onlyNamed.entries) {
        assert(
          objKV.value is RuntimeContainer,
          "Can only print out named Containers",
        );
        final container = objKV.value as RuntimeContainer;
        container.buildStringOfHierarchy(sb, indentation, pointedObj);

        sb.write("\n");
      }
    }

    indentation--;

    appendIndentation();
    sb.write("]");
  }

  //----------------------------
  // PRIVATE METHODS

  RuntimeObject? _contentWithPathComponent(RuntimePathComponent component) {
    if (component.isIndex) {
      if (component.index >= 0 && component.index < content.length) {
        return content[component.index];
      }
      // When path is out of range, quietly return nil
      // (useful as we step/increment forwards through content)
      else {
        return null;
      }
    } else if (component.isParent) {
      return parent;
    } else {
      final foundContent = namedContent[component.name];
      if (foundContent != null && foundContent is RuntimeObject) {
        return foundContent as RuntimeObject;
      } else {
        return null;
      }
    }
  }

  int _intForCountFlagsValue(_CountFlags enumValue) {
    switch (enumValue) {
      case _CountFlags.visits:
        return 1;
      case _CountFlags.turns:
        return 2;
      case _CountFlags.countStartOnly:
        return 4;
    }
  }
}

enum _CountFlags {
  visits, // = 1,
  turns, // = 2,
  countStartOnly, // = 4
}
