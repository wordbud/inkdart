import 'package:inkdart_runtime/src/container.dart';
import 'package:inkdart_runtime/src/object.dart';
import 'package:inkdart_runtime/src/divert.dart';
import 'package:inkdart_runtime/src/misc_helpers.dart';
import 'author_warning.dart';
import 'choice.dart';
import 'conditional/conditional.dart';
import 'declaration/constant_declaration.dart';
import 'divert/divert.dart';
import 'divert/divert_target.dart';
import 'flow/flow_base.dart';
import 'gather/gather.dart';
import 'gather/gather_point_to_resolve.dart';
import 'i_weave_point.dart';
import 'object.dart';
import 'sequence/sequence.dart';
import 'story.dart';
import 'text.dart';
import 'tunnel_onwards.dart';
import 'variable/variable_assignment.dart';

typedef BadTerminationHandler = void Function(ParsedObject terminatingObj);

/// Used by the FlowBase when constructing the weave flow from a flat list
/// of content objects.
class ParsedWeave extends ParsedObject {
  //----------------------------
  // INSTANCE VARIABLES

  // Keep track of previous weave point (Choice or Gather) at the current
  // indentation level:
  //  - to add ordinary content to be nested under it
  //  - to add nested content under it when it's indented
  //  - to remove it from the list of loose ends when
  //     - it has indented content since it's no longer a loose end
  //     - it's a gather and it has a choice added to it
  ParsedIWeavePoint? _previousWeavePoint;

  bool _addContentToPreviousWeavePoint = false;

  // Used for determining whether the next Gather should auto-enter
  bool _hasSeenChoiceInSection = false;

  RuntimeContainer? _currentContainer;
  final int _baseIndentIndex;
  int _choiceCount = 0;
  int _unnamedGatherCount = 0;
  RuntimeContainer? _rootContainer;
  final Map<String, ParsedIWeavePoint> _namedWeavePoints = {};

  // Loose ends are:
  //  - Choices or Gathers that need to be joined up
  //  - Explicit Divert to gather points (i.e. "->" without a target)
  List<ParsedIWeavePoint> _looseEnds = [];

  List<ParsedGatherPointToResolve> _gatherPointsToResolve = [];

  //----------------------------
  // CONSTRUCTORS

  ParsedWeave(List<ParsedObject> cont, [int indentIndex = -1])
    : _baseIndentIndex = indentIndex == -1
          ? _determineBaseIndentationFromContentStatic(cont)
          : indentIndex,
      super() {
    addContent(cont);

    constructWeaveHierarchyFromIndentation();
  }

  //----------------------------
  // GETTERS & SETTERS

  // Containers can be chained as multiple gather points get created as
  // the same indentation level. rootContainer is always the first in
  // the chain, while currentContainer is the latest.
  RuntimeContainer get rootContainer {
    _rootContainer ??= generateRuntimeObject() as RuntimeContainer;

    return _rootContainer!;
  }

  Map<String, ParsedIWeavePoint> get namedWeavePoints => _namedWeavePoints;

  @override
  String get typeName => 'Weave';

  ParsedObject? get lastParsedSignificantObject {
    if (content.isEmpty) {
      return null;
    }

    // Don't count extraneous newlines or VAR/CONST declarations, since
    // they're "empty" statements outside of the main flow.
    ParsedObject? lastObject;
    for (var ii = content.length - 1; ii >= 0; --ii) {
      lastObject = content[ii];

      final lastText = castOrNull<ParsedText>(lastObject);
      if (lastText != null && lastText.text == '\n') {
        continue;
      }

      if (isGlobalDeclaration(lastObject)) {
        continue;
      }

      break;
    }

    final lastWeave = castOrNull<ParsedWeave>(lastObject);
    if (lastWeave != null) {
      lastObject = lastWeave.lastParsedSignificantObject;
    }

    return lastObject;
  }

  //----------------------------
  // PUBLIC METHODS

  void resolveWeavePointNaming() {
    final namedWeavePoints = <ParsedIWeavePoint>[
      ...findAll<ParsedGather>(ParsedGather, (w) => w.name.isNotEmpty),
      ...findAll<ParsedChoice>(ParsedChoice, (w) => w.name.isNotEmpty),
    ];
    _namedWeavePoints.clear();

    for (final weavePoint in namedWeavePoints) {
      // Check for weave point naming collisions
      final existingWeavePoint =
          _namedWeavePoints[weavePoint.identifier?.name ?? ''];

      if (existingWeavePoint != null) {
        final typeName = existingWeavePoint is ParsedGather
            ? 'gather'
            : 'choice';
        final existingObj = existingWeavePoint as ParsedObject;

        error(
          'A $typeName with the same label name \'${weavePoint.name}\' '
          'already exists in this context on line '
          '${existingObj.debugMetadata?.startLineNumber ?? 'NO DEBUG METADATA AVAILABLE'}',
          weavePoint as ParsedObject,
        );
      }
      if (weavePoint.identifier?.name != null) {
        _namedWeavePoints[weavePoint.identifier!.name] = weavePoint;
      }
    }
  }

  void constructWeaveHierarchyFromIndentation() {
    // Find nested indentation and convert to a proper object hierarchy
    // (i.e. indented content is replaced with a Weave object that
    // contains that nested content)
    var contentIdx = 0;
    while (contentIdx < content.length) {
      final obj = content[contentIdx];

      // Choice or Gather
      if (obj is ParsedChoice || obj is ParsedGather) {
        final weavePoint = obj as ParsedIWeavePoint;
        final weaveIndentIdx = weavePoint.indentationDepth - 1;

        // Inner level indentation - recurse
        if (weaveIndentIdx > _baseIndentIndex) {
          // Step through content until indent jumps out again
          final innerWeaveStartIdx = contentIdx;
          while (contentIdx < content.length) {
            final innerWeaveObj =
                castOrNull<ParsedChoice>(content[contentIdx]) ??
                castOrNull<ParsedGather>(content[contentIdx]);
            if (innerWeaveObj != null) {
              final innerIndentIdx = innerWeaveObj.indentationDepth - 1;
              if (innerIndentIdx <= _baseIndentIndex) {
                break;
              }
            }

            contentIdx += 1;
          }

          final weaveContentCount = contentIdx - innerWeaveStartIdx;
          final weaveContent = content.sublist(
            innerWeaveStartIdx,
            innerWeaveStartIdx + weaveContentCount,
          );

          content.removeRange(
            innerWeaveStartIdx,
            innerWeaveStartIdx + weaveContentCount,
          );

          final weave = ParsedWeave(weaveContent, weaveIndentIdx);
          insertContent(innerWeaveStartIdx, weave);

          // Continue iteration from this point
          contentIdx = innerWeaveStartIdx;
        }
      }

      contentIdx += 1;
    }
  }

  int determineBaseIndentationFromContent(List<ParsedObject> contentList) {
    return _determineBaseIndentationFromContentStatic(contentList);
  }

  @override
  RuntimeObject? generateRuntimeObject() {
    _rootContainer = RuntimeContainer();
    _currentContainer = _rootContainer;
    _looseEnds = [];
    _gatherPointsToResolve = [];

    // Iterate through content for the block at this level of indentation
    //  - Normal content is nested under Choices and Gathers
    //  - Blocks that are further indented cause recursion
    //  - Keep track of loose ends so that they can be diverted to Gathers
    for (final obj in content) {
      // Choice or Gather
      if (obj is ParsedChoice || obj is ParsedGather) {
        addRuntimeForWeavePoint(obj as ParsedIWeavePoint);
      } else {
        // Non-weave point
        if (obj is ParsedWeave) {
          // Nested weave
          final weave = obj;
          addRuntimeForNestedWeave(weave);
          _gatherPointsToResolve.insertAll(0, weave._gatherPointsToResolve);
        } else {
          // Other object
          // May be complex object that contains statements - e.g. a multi-line
          // conditional
          final runtime = obj.generateRuntimeObject();
          if (runtime != null) {
            addGeneralRuntimeContent(runtime);
          }
        }
      }
    }

    // Pass any loose ends up the hierarhcy
    passLooseEndsToAncestors();

    return _rootContainer;
  }

  // Found gather point:
  //  - gather any loose ends
  //  - set the gather as the main container to dump new content in
  void addRuntimeForGather(ParsedGather gather) {
    // Determine whether this Gather should be auto-entered:
    //  - It is auto-entered if there were no choices in the last section
    //  - A section is "since the previous gather" - so reset now
    final autoEnter = !_hasSeenChoiceInSection;
    _hasSeenChoiceInSection = false;

    final gatherContainer = gather.runtimeContainer;

    if (gather.name.isEmpty) {
      // Use disallowed character so it's impossible to have a name collision
      gatherContainer.name = 'g-$_unnamedGatherCount';
      _unnamedGatherCount++;
    }

    if (autoEnter) {
      if (_currentContainer == null) {
        throw Exception();
      }

      // Auto-enter: include in main content
      _currentContainer!.addContentObj(gatherContainer);
    } else {
      // Don't auto-enter:
      // Add this gather to the main content, but only accessible
      // by name so that it isn't stepped into automatically, but only via
      // a divert from a loose end.
      rootContainer.addToNamedContentOnly(gatherContainer);
    }

    // Consume loose ends: divert them to this gather
    for (final looseEndWeavePoint in _looseEnds) {
      final looseEnd = looseEndWeavePoint as ParsedObject;

      // Skip gather loose ends that are at the same level
      // since they'll be handled by the auto-enter code below
      // that only jumps into the gather if (current runtime choices == 0)
      if (looseEnd is ParsedGather) {
        final prevGather = looseEnd;
        if (prevGather.indentationDepth == gather.indentationDepth) {
          continue;
        }
      }

      RuntimeDivert? divert;
      if (looseEnd is ParsedDivert) {
        divert = looseEnd.runtimeObject as RuntimeDivert;
      } else {
        divert = RuntimeDivert();
        final looseWeavePoint = looseEnd as ParsedIWeavePoint;
        if (looseWeavePoint.runtimeContainer == null) {
          throw Exception();
        }

        looseWeavePoint.runtimeContainer!.addContentObj(divert);
      }

      // Pass back knowledge of this loose end being diverted
      // to the FlowBase so that it can maintain a list of them,
      // and resolve the divert references later
      _gatherPointsToResolve.add(
        ParsedGatherPointToResolve(divert, gatherContainer),
      );
    }

    _looseEnds = [];

    // Replace the current container itself
    _currentContainer = gatherContainer;
  }

  void addRuntimeForWeavePoint(ParsedIWeavePoint weavePoint) {
    // Current level Gather
    if (weavePoint is ParsedGather) {
      addRuntimeForGather(weavePoint);
    }
    // Current level choice
    else if (weavePoint is ParsedChoice) {
      if (_currentContainer == null) {
        throw Exception();
      }

      // Gathers that contain choices are no longer loose ends
      // (same as when weave points get nested content)
      if (_previousWeavePoint is ParsedGather) {
        _looseEnds.remove(_previousWeavePoint);
      }

      // Add choice point content
      final choice = weavePoint;

      _currentContainer!.addContentObj(choice.runtimeObject);
      if (choice.innerContentContainer == null) {
        throw Exception();
      } //guaranteed not to happen

      // Add choice's inner content to self
      choice.innerContentContainer!.name = 'c-$_choiceCount';
      _currentContainer!.addToNamedContentOnly(choice.innerContentContainer!);
      _choiceCount += 1;

      _hasSeenChoiceInSection = true;
    }

    // Keep track of loose ends
    _addContentToPreviousWeavePoint = false; // default
    if (weavePointHasLooseEnd(weavePoint)) {
      _looseEnds.add(weavePoint);

      final looseChoice = castOrNull<ParsedChoice>(weavePoint);
      if (looseChoice != null) {
        _addContentToPreviousWeavePoint = true;
      }
    }

    _previousWeavePoint = weavePoint;
  }

  // Add nested block at a greater indentation level
  void addRuntimeForNestedWeave(ParsedWeave nestedResult) {
    // Add this inner block to current container
    // (i.e. within the main container, or within the last defined
    // Choice/Gather)
    addGeneralRuntimeContent(nestedResult.rootContainer);

    // Now there's a deeper indentation level, the previous weave point doesn't
    // count as a loose end (since it will have content to go to)
    if (_previousWeavePoint != null) {
      _looseEnds.remove(_previousWeavePoint);
      _addContentToPreviousWeavePoint = false;
    }
  }

  // Normal content gets added into the latest Choice or Gather by default,
  // unless there hasn't been one yet.
  void addGeneralRuntimeContent(RuntimeObject? content) {
    // Content is allowed to evaluate runtimeObject to null
    // (e.g. AuthorWarning, which doesn't make it into the runtime)
    if (content == null) {
      return;
    }

    if (_addContentToPreviousWeavePoint) {
      if (_previousWeavePoint == null ||
          _previousWeavePoint!.runtimeContainer == null) {
        throw Exception();
      }

      _previousWeavePoint!.runtimeContainer!.addContentObj(content);
    } else {
      if (_currentContainer == null) {
        throw Exception();
      }

      _currentContainer!.addContentObj(content);
    }
  }

  void passLooseEndsToAncestors() {
    if (_looseEnds.isEmpty) {
      return;
    }

    // Search for Weave ancestor to pass loose ends to for gathering.
    // There are two types depending on whether the current weave
    // is separated by a conditional or sequence.
    //  - An "inner" weave is one that is directly connected to the current
    //    weave - i.e. you don't have to pass through a conditional or
    //    sequence to get to it. We're allowed to pass all loose ends to
    //    one of these.
    //  - An "outer" weave is one that is outside of a conditional/sequence
    //    that the current weave is nested within. We're only allowed to
    //    pass gathers (i.e. 'normal flow') loose ends up there, not normal
    //    choices. The rule is that choices have to be diverted explicitly
    //    by the author since it's ambiguous where flow should go otherwise.
    //
    // e.g.:
    //
    //   - top                       <- e.g. outer weave
    //   {true:
    //       * choice                <- e.g. inner weave
    //         * * choice 2
    //             more content      <- e.g. current weave
    //       * choice 2
    //   }
    //   - more of outer weave
    //
    ParsedWeave? closestInnerWeaveAncestor;
    ParsedWeave? closestOuterWeaveAncestor;

    // Find inner and outer ancestor weaves as defined above.
    var nested = false;
    for (var ancestor = parent; ancestor != null; ancestor = ancestor.parent) {
      // Found ancestor?
      final weaveAncestor = castOrNull<ParsedWeave>(ancestor);
      if (weaveAncestor != null) {
        if (!nested && closestInnerWeaveAncestor == null) {
          closestInnerWeaveAncestor = weaveAncestor;
        }

        if (nested && closestOuterWeaveAncestor == null) {
          closestOuterWeaveAncestor = weaveAncestor;
        }
      }

      // Weaves nested within Sequences or Conditionals are
      // "sealed" - any loose ends require explicit diverts.
      if (ancestor is ParsedSequence || ancestor is ParsedConditional) {
        nested = true;
      }
    }

    // No weave to pass loose ends to at all?
    if (closestInnerWeaveAncestor == null &&
        closestOuterWeaveAncestor == null) {
      return;
    }

    // Follow loose end passing logic as defined above
    for (var ii = _looseEnds.length - 1; ii >= 0; ii -= 1) {
      final looseEnd = _looseEnds[ii];
      var received = false;

      if (nested) {
        // This weave is nested within a conditional or sequence:
        //  - choices can only be passed up to direct ancestor ("inner") weaves
        // - gathers can be passed up to either, but favour the closer (inner)
        // weave
        //    if there is one
        if (looseEnd is ParsedChoice && closestInnerWeaveAncestor != null) {
          closestInnerWeaveAncestor.receiveLooseEnd(looseEnd);
          received = true;
        } else if (looseEnd is! ParsedChoice) {
          final receivingWeave =
              closestInnerWeaveAncestor ?? closestOuterWeaveAncestor;
          if (receivingWeave != null) {
            receivingWeave.receiveLooseEnd(looseEnd);
            received = true;
          }
        }
      } else {
        // No nesting, all loose ends can be safely passed up
        if (closestInnerWeaveAncestor != null) {
          closestInnerWeaveAncestor.receiveLooseEnd(looseEnd);
        }
        received = true;
      }

      if (received) {
        _looseEnds.removeAt(ii);
      }
    }
  }

  void receiveLooseEnd(ParsedIWeavePoint childWeaveLooseEnd) {
    _looseEnds.add(childWeaveLooseEnd);
  }

  @override
  void resolveReferences(ParsedStory context) {
    super.resolveReferences(context);

    // Check that choices nested within conditionals and sequences are
    // terminated
    if (_looseEnds.isNotEmpty) {
      var isNestedWeave = false;
      for (
        var ancestor = parent;
        ancestor != null;
        ancestor = ancestor.parent
      ) {
        if (ancestor is ParsedSequence || ancestor is ParsedConditional) {
          isNestedWeave = true;
          break;
        }
      }

      if (isNestedWeave) {
        validateTermination(badNestedTerminationHandler);
      }
    }

    for (final gatherPoint in _gatherPointsToResolve) {
      gatherPoint.divert.targetPath = gatherPoint.targetRuntimeObj.path;
    }

    checkForWeavePointNamingCollisions();
  }

  ParsedIWeavePoint? weavePointNamed(String name) {
    if (_namedWeavePoints.isEmpty) {
      return null;
    }

    final weavePointResult = _namedWeavePoints[name];
    if (weavePointResult != null) {
      return weavePointResult;
    }

    return null;
  }

  // Global VARs and CONSTs are treated as "outside of the flow"
  // when iterating over content that follows loose ends
  bool isGlobalDeclaration(ParsedObject obj) {
    final varAss = castOrNull<ParsedVariableAssignment>(obj);
    if (varAss != null && varAss.isGlobalDeclaration && varAss.isDeclaration) {
      return true;
    }

    final constDecl = castOrNull<ParsedConstantDeclaration>(obj);
    if (constDecl != null) {
      return true;
    }

    return false;
  }

  // While analysing final loose ends, we look to see whether there
  // are any diverts etc which choices etc divert from
  List<ParsedObject> contentThatFollowsWeavePoint(
    ParsedIWeavePoint weavePoint,
  ) {
    final returned = <ParsedObject>[];
    final obj = weavePoint as ParsedObject;

    // Inner content first (e.g. for a choice)
    if (obj.content.isNotEmpty) {
      for (final contentObj in obj.content) {
        // Global VARs and CONSTs are treated as "outside of the flow"
        if (isGlobalDeclaration(contentObj)) {
          continue;
        }

        returned.add(contentObj);
      }
    }

    final parentWeave = castOrNull<ParsedWeave>(obj.parent);
    if (parentWeave == null) {
      throw Exception('Expected weave point parent to be weave?');
    }

    final weavePointIdx = parentWeave.content.indexOf(obj);
    for (var ii = weavePointIdx + 1; ii < parentWeave.content.length; ii += 1) {
      final laterObj = parentWeave.content[ii];

      // Global VARs and CONSTs are treated as "outside of the flow"
      if (isGlobalDeclaration(laterObj)) {
        continue;
      }

      // End of the current flow
      // if (laterObj instanceof IWeavePoint) // cannot test on interface in ts
      if (laterObj is ParsedChoice || laterObj is ParsedGather) {
        break;
      }

      // Other weaves will be have their own loose ends
      if (laterObj is ParsedWeave) {
        break;
      }

      returned.add(laterObj);
    }

    return returned;
  }

  void validateTermination(BadTerminationHandler badTerminationHandler) {
    // Don't worry if the last object in the flow is a "TODO",
    // even if there are other loose ends in other places
    if (lastParsedSignificantObject is ParsedAuthorWarning) {
      return;
    }

    // By now, any sub-weaves will have passed loose ends up to the root weave
    // (this).
    // So there are 2 possible situations:
    //  - There are loose ends from somewhere in the flow.
    //    These aren't necessarily "real" loose ends - they're weave points
    //    that don't connect to any lower weave points, so we just
    //    have to check that they terminate properly.
    //  - This weave is just a list of content with no actual weave points,
    //    so we just need to check that the list of content terminates.

    final hasLooseEnds = _looseEnds.isNotEmpty;

    if (hasLooseEnds) {
      for (final looseEnd in _looseEnds) {
        final looseEndFlow = contentThatFollowsWeavePoint(looseEnd);
        validateFlowOfObjectsTerminates(
          looseEndFlow,
          looseEnd as ParsedObject,
          badTerminationHandler,
        );
      }
    } else {
      // No loose ends... is there any inner weaving at all?
      // If not, make sure the single content stream is terminated correctly
      //
      // If there's any actual weaving, assume that content is
      // terminated correctly since we would've had a loose end otherwise
      for (final obj in content) {
        if (obj is ParsedChoice || obj is ParsedDivert) {
          return;
        }
      }

      // Straight linear flow? Check it terminates
      validateFlowOfObjectsTerminates(content, this, badTerminationHandler);
    }
  }

  void badNestedTerminationHandler(ParsedObject terminatingObj) {
    ParsedConditional? conditional;
    for (
      var ancestor = terminatingObj.parent;
      ancestor != null;
      ancestor = ancestor.parent
    ) {
      if (ancestor is ParsedSequence || ancestor is ParsedConditional) {
        conditional = castOrNull<ParsedConditional>(ancestor);
        break;
      }
    }

    var errorMsg =
        'Choices nested in conditionals or sequences need to explicitly divert afterwards.';

    // Tutorialise proper choice syntax if this looks like a single choice
    // within a condition, e.g.
    // { condition:
    //      * choice
    // }
    if (conditional != null) {
      final numChoices = conditional.findAll<ParsedChoice>(ParsedChoice).length;
      if (numChoices == 1) {
        errorMsg =
            'Choices with conditions should be written: \'* {condition} choice\'. Otherwise, ${errorMsg.toLowerCase()}';
      }
    }

    error(errorMsg, terminatingObj);
  }

  void validateFlowOfObjectsTerminates(
    List<ParsedObject> objFlow,
    ParsedObject defaultObj,
    BadTerminationHandler badTerminationHandler,
  ) {
    var terminated = false;
    var terminatingObj = defaultObj;
    for (final flowObj in objFlow) {
      final divert = flowObj.find<ParsedDivert>(
        ParsedDivert,
        (d) =>
            !d.isThread &&
            !d.isTunnel &&
            !d.isFunctionCall &&
            d.parent is! ParsedDivertTarget,
      );

      if (divert != null) {
        terminated = true;
      }

      if (flowObj.find<ParsedTunnelOnwards>(ParsedTunnelOnwards) != null) {
        terminated = true;
        break;
      }

      terminatingObj = flowObj;
    }

    if (!terminated) {
      // Author has left a note to self here - clearly we don't need
      // to leave them with another warning since they know what they're doing.
      if (terminatingObj is ParsedAuthorWarning) {
        return;
      }

      badTerminationHandler(terminatingObj);
    }
  }

  bool weavePointHasLooseEnd(ParsedIWeavePoint weavePoint) {
    // No content, must be a loose end.
    if (weavePoint.content.isEmpty) {
      return true;
    }

    // If a weave point is diverted from, it doesn't have a loose end.
    // Detect a divert object within a weavePoint's main content
    // Work backwards since we're really interested in the end,
    // although it doesn't actually make a difference!
    // (content after a divert will simply be inaccessible)
    for (var ii = weavePoint.content.length - 1; ii >= 0; --ii) {
      final innerDivert = castOrNull<ParsedDivert>(weavePoint.content[ii]);
      if (innerDivert != null) {
        final willReturn =
            innerDivert.isThread ||
            innerDivert.isTunnel ||
            innerDivert.isFunctionCall;
        if (!willReturn) {
          return false;
        }
      }
    }

    return true;
  }

  // Enforce rule that weave points must not have the same
  // name as any stitches or knots upwards in the hierarchy
  void checkForWeavePointNamingCollisions() {
    if (_namedWeavePoints.isEmpty) {
      return;
    }

    final ancestorFlows = <ParsedFlowBase>[];
    for (final obj in ancestry) {
      final flow = castOrNull<ParsedFlowBase>(obj);
      if (flow != null) {
        ancestorFlows.add(flow);
      } else {
        break;
      }
    }

    for (final entry in _namedWeavePoints.entries) {
      final weavePointName = entry.key;
      final weavePoint = entry.value;
      for (final flow in ancestorFlows) {
        // Shallow search
        final otherContentWithName = flow.contentWithNameAtLevel(
          weavePointName,
        );
        if (otherContentWithName != null &&
            otherContentWithName != weavePoint) {
          final errorMsg =
              '${weavePoint.getType()} \'$weavePointName\' has the same label name as a ${otherContentWithName.getType()} (on ${otherContentWithName.debugMetadata})';
          error(errorMsg, weavePoint as ParsedObject);
        }
      }
    }
  }

  //----------------------------
  // PRIVATE METHODS

  // When the indentation wasn't told to us at construction time using a
  // choice point with a known indentation level, we may be told to
  // determine the indentation level by incrementing from our closest
  // ancestor.
  static int _determineBaseIndentationFromContentStatic(
    List<ParsedObject> contentList,
  ) {
    for (final obj in contentList) {
      if (obj is ParsedChoice || obj is ParsedGather) {
        return (obj as ParsedIWeavePoint).indentationDepth - 1;
      }
    }

    // No weave points, so it doesn't matter
    return 0;
  }
}
