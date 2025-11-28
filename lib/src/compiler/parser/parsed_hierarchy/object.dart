import '../../../../runtime_engine/container.dart';
import '../../../../runtime_engine/debug_metadata.dart';
import '../../../../runtime_engine/object.dart' as runtime;
import '../../../../runtime_engine/path.dart' as runtime;
import '../../../../misc_helpers.dart';
import 'find_query_func.dart';
import 'story.dart';

abstract class ParsedObject {
  RuntimeObject? generateRuntimeObject();

  bool _alreadyHadError = false;
  bool _alreadyHadWarning = false;
  RuntimeDebugMetadata? _debugMetadata;
  RuntimeObject? _runtimeObject;

  List<ParsedObject> content = [];
  ParsedObject? parent;

  RuntimeDebugMetadata? get debugMetadata {
    if (_debugMetadata == null && parent != null) {
      return parent!.debugMetadata;
    }

    return _debugMetadata;
  }

  set debugMetadata(RuntimeDebugMetadata? value) {
    _debugMetadata = value;
  }

  bool get hasOwnDebugMetadata => debugMetadata != null;

  String get typeName => 'ParsedObject';

  String getType() => typeName;

  Story get story {
    ParsedObject ancestor = this;
    while (ancestor.parent != null) {
      ancestor = ancestor.parent!;
    }

    return ancestor as Story;
  }

  RuntimeObject get runtimeObject {
    if (_runtimeObject == null) {
      _runtimeObject = generateRuntimeObject();
      if (_runtimeObject != null) {
        _runtimeObject!.debugMetadata = debugMetadata;
      }
    }

    return _runtimeObject!;
  }

  set runtimeObject(RuntimeObject value) {
    _runtimeObject = value;
  }

  RuntimePath get runtimePath {
    if (runtimeObject.path == null) {
      throw Exception();
    }

    return runtimeObject.path!;
  }

  // When counting visits and turns since, different object
  // types may have different containers that needs to be counted.
  // For most it'll just be the object's main runtime object,
  // but for e.g. choices, it'll be the target container.
  RuntimeContainer? get containerForCounting =>
      runtimeObject as RuntimeContainer?;

  List<ParsedObject> get ancestry {
    final result = <ParsedObject>[];

    var ancestor = parent;
    while (ancestor != null) {
      result.add(ancestor);
      ancestor = ancestor.parent;
    }

    return result.reversed.toList();
  }

  /*
  String get descriptionOfScope {
    final locationNames = <String>[];

    ParsedObject? ancestor = this;
    while (ancestor != null) {
      var ancestorFlow = ancestor as FlowBase?;
      if (ancestorFlow != null && ancestorFlow.name != null) {
        locationNames.add("'${ancestorFlow.name}'");
      }
      ancestor = ancestor.parent;
    }

    var scopeSB = '';
    if (locationNames.isNotEmpty) {
      final locationsListStr = locationNames.join(', ');
      scopeSB += '$locationsListStr and';
    }

    scopeSB += 'at top scope';

    return scopeSB;
  }
  */

  // Return the object so that method can be chained easily
  T? addContent<T extends ParsedObject>(Object subContent) {
    if (content.isEmpty) {
      content = [];
    }

    final sub = subContent is List
        ? (subContent as List).cast<ParsedObject>()
        : [subContent as ParsedObject];

    // Make resilient to content not existing, which can happen
    // in the case of parse errors where we've already reported
    // an error but still want a valid structure so we can
    // carry on parsing.
    for (final ss in sub) {
      ss.parent = this;
      content.add(ss);
    }

    if (subContent is List) {
      return null;
    } else {
      return subContent as T;
    }
  }

  T insertContent<T extends ParsedObject>(int index, T subContent) {
    if (content.isEmpty) {
      content = [];
    }

    subContent.parent = this;
    content.insert(index, subContent);

    return subContent;
  }

  T? find<T extends ParsedObject>(
    Type type, [
    FindQueryFunc<T>? queryFunc,
  ]) {
    final tObj = castOrNull<T>(this);
    if (tObj != null && (queryFunc == null || queryFunc(tObj))) {
      return tObj;
    }

    if (content.isEmpty) {
      return null;
    }

    for (final obj in content) {
      final nestedResult = obj.find<T>(type, queryFunc);
      if (nestedResult != null) {
        return nestedResult;
      }
    }

    return null;
  }

  List<T> findAll<T extends ParsedObject>(
    Type type, [
    FindQueryFunc<T>? queryFunc,
    List<T>? foundSoFar,
  ]) {
    final found = foundSoFar ?? <T>[];

    final tObj = castOrNull<T>(this);
    if (tObj != null && (queryFunc == null || queryFunc(tObj))) {
      found.add(tObj);
    }

    if (content.isEmpty) {
      return found;
    }

    for (final obj in content) {
      obj.findAll<T>(type, queryFunc, found);
    }

    return found;
  }

  void resolveReferences(Story context) {
    if (content.isNotEmpty) {
      for (final obj in content) {
        obj.resolveReferences(context);
      }
    }
  }

  void error(
    String message, [
    ParsedObject? source,
    bool isWarning = false,
  ]) {
    if (source == null) {
      source = this;
    }

    // Only allow a single parsed object to have a single error *directly* associated with it
    if ((source._alreadyHadError && !isWarning) ||
        (source._alreadyHadWarning && isWarning)) {
      return;
    }

    if (parent != null) {
      parent!.error(message, source, isWarning);
    } else {
      throw Exception('No parent object to send error to: $message');
    }

    if (isWarning) {
      source._alreadyHadWarning = true;
    } else {
      source._alreadyHadError = true;
    }
  }

  void warning(String message, [ParsedObject? source]) {
    error(message, source, true);
  }
}

