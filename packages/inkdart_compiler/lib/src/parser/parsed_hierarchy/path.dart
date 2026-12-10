import 'package:inkdart_runtime/src/misc_helpers.dart';
import 'flow/flow_base.dart';
import 'flow/flow_level.dart';
import 'identifier.dart';
import 'object.dart';
import 'weave.dart';

class ParsedPath {
  //----------------------------
  // INSTANCE VARIABLES

  ParsedFlowLevel? _baseTargetLevel;
  List<ParsedIdentifier>? _components;
  String? _dotSeparatedComponents;

  //----------------------------
  // GETTERS & SETTERS

  ParsedFlowLevel get baseTargetLevel {
    if (baseLevelIsAmbiguous) {
      return ParsedFlowLevel.story;
    }

    return _baseTargetLevel!;
  }

  bool get baseLevelIsAmbiguous => _baseTargetLevel == null;

  String? get firstComponent {
    if (_components == null || _components!.isEmpty) {
      return null;
    }

    return _components![0].name;
  }

  int get numberOfComponents => _components?.length ?? 0;

  String get dotSeparatedComponents {
    _dotSeparatedComponents ??= (_components ?? [])
        .map((c) => c.name)
        .where((name) => name.isNotEmpty)
        .join('.');
    return _dotSeparatedComponents!;
  }

  String get typeName => 'Path';

  //----------------------------
  // CONSTRUCTORS

  ParsedPath(Object argOne, [List<ParsedIdentifier>? argTwo]) {
    if (argOne is ParsedFlowLevel) {
      _baseTargetLevel = argOne;
      _components = argTwo ?? [];
    } else if (argOne is List<ParsedIdentifier>) {
      _baseTargetLevel = null;
      _components = argOne;
    } else if (argOne is ParsedIdentifier) {
      _baseTargetLevel = null;
      _components = [argOne];
    } else {
      throw ArgumentError('Invalid argument type');
    }
  }

  //----------------------------
  // PUBLIC METHODS

  @override
  String toString() {
    if (_components == null || _components!.isEmpty) {
      if (_baseTargetLevel == ParsedFlowLevel.weavePoint) {
        return '-> <next gather point>';
      }

      return '<invalid Path>';
    }

    return '-> $dotSeparatedComponents';
  }

  ParsedObject? resolveFromContext(ParsedObject context) {
    if (_components == null || _components!.isEmpty) {
      return null;
    }

    // Find base target of path from current context. e.g.
    //   ==> BASE.sub.sub
    final baseTargetObject = _resolveBaseTarget(context);
    if (baseTargetObject == null) {
      return null;
    }

    // Given base of path, resolve final target by working deeper into
    // hierarchy e.g. ==> base.mid.FINAL
    if (_components!.length > 1) {
      return _resolveTailComponents(baseTargetObject);
    }

    return baseTargetObject;
  }

  //----------------------------
  // PRIVATE METHODS

  // Find the root object from the base, i.e. root from:
  //    root.sub1.sub2
  ParsedObject? _resolveBaseTarget(ParsedObject originalContext) {
    final firstComp = firstComponent;

    // Work up the ancestry to find the node that has the named object
    ParsedObject? ancestorContext = originalContext;
    while (ancestorContext != null) {
      // Only allow deep search when searching deeper from original
      // context. Don't allow search upward *then* downward, since that's
      // searching *everywhere*! Allowed examples:
      //  - From an inner gather of a stitch, you should search up to find
      //    a knot called 'x' at the root of a story, but not a stitch
      //    called 'x' in that knot.
      //  - However, from within a knot, you should be able to find a
      //    gather/choice anywhere called 'x'
      // (that latter example is quite loose, but we allow it)
      final deepSearch = identical(ancestorContext, originalContext);

      final foundBase = _getChildFromContext(
        ancestorContext,
        firstComp,
        null,
        deepSearch,
      );

      if (foundBase != null) {
        return foundBase;
      }

      ancestorContext = ancestorContext.parent;
    }

    return null;
  }

  // Find the final child from path given root, i.e.:
  //   root.sub.finalChild
  ParsedObject? _resolveTailComponents(ParsedObject rootTarget) {
    ParsedObject? foundComponent = rootTarget;

    if (_components == null) return null;

    for (var ii = 1; ii < _components!.length; ++ii) {
      final compName = _components![ii].name;

      ParsedFlowLevel minimumExpectedLevel;
      final foundFlow = castOrNull<ParsedFlowBase>(foundComponent);
      if (foundFlow != null) {
        minimumExpectedLevel =
            ParsedFlowLevel.values[foundFlow.flowLevel.index + 1];
      } else {
        minimumExpectedLevel = ParsedFlowLevel.weavePoint;
      }

      foundComponent = _getChildFromContext(
        foundComponent!,
        compName,
        minimumExpectedLevel,
      );

      if (foundComponent == null) {
        break;
      }
    }

    return foundComponent;
  }

  // See whether "context" contains a child with a given name at a given
  // flow level. Can either be a named knot/stitch (a FlowBase) or a weave
  // point within a Weave (Choice or Gather). This function also ignores
  // any other object types that are neither FlowBase nor Weave. Called
  // from both ResolveBase (force deep) and ResolveTail for the individual
  // components.
  ParsedObject? _getChildFromContext(
    ParsedObject context,
    String? childName,
    ParsedFlowLevel? minimumLevel, [
    bool forceDeepSearch = false,
  ]) {
    // null childLevel means that we don't know where to find it
    final ambiguousChildLevel = minimumLevel == null;

    // Search for WeavePoint within Weave
    final weaveContext = castOrNull<ParsedWeave>(context);
    if (childName != null &&
        weaveContext != null &&
        (ambiguousChildLevel || minimumLevel == ParsedFlowLevel.weavePoint)) {
      return weaveContext.weavePointNamed(childName) as ParsedObject?;
    }

    // Search for content within Flow (either a sub-Flow or a WeavePoint)
    final flowContext = castOrNull<ParsedFlowBase>(context);
    if (childName != null && flowContext != null) {
      // When searching within a Knot, allow a deep searches so that named
      // weave points (choices and gathers) can be found within any stitch.
      // Otherwise, we just search within the immediate object.
      final shouldDeepSearch =
          forceDeepSearch || flowContext.flowLevel == ParsedFlowLevel.knot;

      return flowContext.contentWithNameAtLevel(
        childName,
        minimumLevel,
        shouldDeepSearch,
      );
    }

    return null;
  }
}
