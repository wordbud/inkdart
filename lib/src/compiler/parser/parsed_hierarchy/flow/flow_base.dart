import '../../../../runtime_engine/container.dart';
import '../../../../runtime_engine/divert.dart';
import '../../../../runtime_engine/i_named_content.dart';
import '../../../../misc_helpers.dart';
import '../../../../runtime_engine/object.dart';
import '../../../../runtime_engine/variable_assignment.dart';
import '../argument.dart';
import '../choice.dart';
import '../divert/divert.dart';
import '../divert/divert_target.dart';
import '../identifier.dart';
import '../object.dart';
import '../return_type.dart';
import '../story.dart';
import '../symbol_type.dart';
import '../variable/variable_assignment.dart';
import '../weave.dart';
import 'closest_flow_base.dart';
import 'flow_level.dart';

class VariableResolveResult {
  bool found = false;
  bool isGlobal = false;
  bool isArgument = false;
  bool isTemporary = false;
  FlowBase ownerFlow;

  VariableResolveResult(this.ownerFlow);
}

// Base class for Knots and Stitches
abstract class FlowBase extends ParsedObject implements RuntimeINamedContent {
  FlowLevel get flowLevel;

  Weave? _rootWeave;
  final Map<String, FlowBase> _subFlowsByName = {};
  RuntimeDivert? _startingSubFlowDivert;
  RuntimeObject? _startingSubFlowRuntime;
  FlowBase? _firstChildFlow;
  final Map<String, VariableAssignment> variableDeclarations = {};

  bool get hasParameters => args != null && args!.isNotEmpty;

  Map<String, FlowBase> get subFlowsByName => _subFlowsByName;

  @override
  String get typeName {
    if (isFunction) {
      return 'Function';
    }

    return flowLevel.toString();
  }

  @override
  String get name => identifier?.name ?? '';

  @override
  bool get hasValidName => name != null && name!.isNotEmpty;

  Identifier? identifier;
  List<Argument>? args;
  final bool isFunction;

  FlowBase(
    this.identifier,
    List<ParsedObject>? topLevelObjects, [
    this.args,
    this.isFunction = false,
    bool isIncludedStory = false,
  ]) : super() {
    if (topLevelObjects == null) {
      topLevelObjects = [];
    }

    // Used by story to add includes
    preProcessTopLevelObjects(topLevelObjects);

    topLevelObjects = splitWeaveAndSubFlowContent(
      topLevelObjects,
      getType() == 'Story' && !isIncludedStory,
    );

    addContent(topLevelObjects);
  }

  bool iamFlowbase() => true;

  List<ParsedObject> splitWeaveAndSubFlowContent(
    List<ParsedObject> contentObjs,
    bool isRootStory,
  ) {
    final weaveObjs = <ParsedObject>[];
    final subFlowObjs = <ParsedObject>[];

    _subFlowsByName.clear();

    for (final obj in contentObjs) {
      final subFlow = castOrNull<FlowBase>(obj);
      if (subFlow != null) {
        if (_firstChildFlow == null) {
          _firstChildFlow = subFlow;
        }

        subFlowObjs.add(obj);
        if (subFlow.identifier?.name != null) {
          _subFlowsByName[subFlow.identifier!.name!] = subFlow;
        }
      } else {
        weaveObjs.add(obj);
      }
    }

    // Implicit final gather in top level story for ending without warning that you run out of content
    if (isRootStory) {
      // These will be created later, so we'll use dynamic for now
      // weaveObjs.add(new Gather(null, 1));
      // weaveObjs.add(new Divert(new Path(Identifier.Done())));
    }

    final finalContent = <ParsedObject>[];

    if (weaveObjs.isNotEmpty) {
      _rootWeave = Weave(weaveObjs, 0);
      finalContent.add(_rootWeave!);
    }

    if (subFlowObjs.isNotEmpty) {
      finalContent.addAll(subFlowObjs);
    }
    return finalContent;
  }

  // eslint-disable-next-line @typescript-eslint/no-unused-vars
  void preProcessTopLevelObjects(List<ParsedObject> _) {
    // empty by default, used by Story to process included file references
  }

  VariableResolveResult? variableResolveResult;

  VariableResolveResult resolveVariableWithName(
    String varName,
    ParsedObject fromNode,
  ) {
    final result = VariableResolveResult(this);

    // Search in the stitch / knot that owns the node first
    final ownerFlow = fromNode == null ? this : closestFlowBase(fromNode);

    if (ownerFlow != null) {
      // Argument
      if (ownerFlow.args != null) {
        for (final arg in ownerFlow.args!) {
          if (arg.identifier?.name == varName) {
            result.found = true;
            result.isArgument = true;
            result.ownerFlow = ownerFlow;
            return result;
          }
        }
      }

      // Temp
      if (ownerFlow != story &&
          ownerFlow.variableDeclarations.containsKey(varName)) {
        result.found = true;
        result.ownerFlow = ownerFlow;
        result.isTemporary = true;

        return result;
      }
    }

    // Global
    if (story.variableDeclarations.containsKey(varName)) {
      result.found = true;
      result.ownerFlow = story;
      result.isGlobal = true;

      return result;
    }

    result.found = false;

    return result;
  }

  void addNewVariableDeclaration(VariableAssignment varDecl) {
    final varName = varDecl.variableName;
    if (variableDeclarations.containsKey(varName)) {
      final varab = variableDeclarations[varName]!;
      var prevDeclError = '';
      final debugMetadata = varab.debugMetadata;
      if (debugMetadata != null) {
        prevDeclError = ' ($debugMetadata)';
      }

      error(
        "found declaration variable '$varName' that was already declared$prevDeclError",
        varDecl,
        false,
      );

      return;
    }

    variableDeclarations[varDecl.variableName] = varDecl;
  }

  void resolveWeavePointNaming() {
    // Find all weave points and organise them by name ready for
    // diverting. Also detect naming collisions.
    if (_rootWeave != null) {
      _rootWeave!.resolveWeavePointNaming();
    }

    for (final value in _subFlowsByName.values) {
      value.resolveWeavePointNaming();
    }
  }

  @override
  RuntimeObject? generateRuntimeObject() {
    ReturnType? foundReturn;
    if (isFunction) {
      checkForDisallowedFunctionFlowControl();
    } else if (flowLevel == FlowLevel.knot || flowLevel == FlowLevel.stitch) {
      // Non-functon: Make sure knots and stitches don't attempt to use Return statement
      foundReturn = find<ReturnType>(ReturnType);

      if (foundReturn != null) {
        error(
          'Return statements can only be used in knots that are declared as functions: == function $identifier ==',
          foundReturn,
        );
      }
    }

    final container = RuntimeContainer();
    container.name = identifier?.name ?? '';

    if (story.countAllVisits) {
      container.visitsShouldBeCounted = true;
    }

    generateArgumentVariableAssignments(container);

    // Run through content defined for this knot/stitch:
    //  - First of all, any initial content before a sub-stitch
    //    or any weave content is added to the main content container
    //  - The first inner knot/stitch is automatically entered, while
    //    the others are only accessible by an explicit divert
    //       - The exception to this rule is if the knot/stitch takes
    //         parameters, in which case it can't be auto-entered.
    //  - Any Choices and Gathers (i.e. IWeavePoint) found are
    //    processsed by GenerateFlowContent.
    var contentIdx = 0;
    while (content.isNotEmpty && contentIdx < content.length) {
      final obj = content[contentIdx];

      // Inner knots and stitches
      if (obj is FlowBase) {
        final childFlow = obj;
        final childFlowRuntime = childFlow.runtimeObject;

        // First inner stitch - automatically step into it
        // 20/09/2016 - let's not auto step into knots
        if (contentIdx == 0 &&
            !childFlow.hasParameters &&
            flowLevel == FlowLevel.knot) {
          _startingSubFlowDivert = RuntimeDivert();
          container.addContentObj(_startingSubFlowDivert!);
          _startingSubFlowRuntime = childFlowRuntime;
        }

        // Check for duplicate knots/stitches with same name
        final namedChild = childFlowRuntime as RuntimeINamedContent;
        final existingChild = container.namedContent[namedChild.name];

        if (existingChild != null) {
          final errorMsg =
              '${getType()} already contains flow named \'${namedChild.name}\' (at ${(existingChild as RuntimeObject).debugMetadata})';
          error(errorMsg, childFlow);
        }

        final namedContent = namedChild as RuntimeINamedContent;
        container.addToNamedContentOnly(namedContent);
      } else if (obj != null) {
        // Other content (including entire Weaves that were grouped in the constructor)
        // At the time of writing, all FlowBases have a maximum of one piece of "other content"
        // and it's always the root Weave
        container.addContentObj(obj.runtimeObject);
      }

      contentIdx += 1;
    }

    // CHECK FOR FINAL LOOSE ENDS!
    // Notes:
    //  - Functions don't need to terminate - they just implicitly return
    //  - If return statement was found, don't continue finding warnings for missing control flow,
    // since it's likely that a return statement has been used instead of a ->-> or something,
    // or the writer failed to mark the knot as a function.
    //  - _rootWeave may be null if it's a knot that only has stitches
    if (flowLevel != FlowLevel.story &&
        !isFunction &&
        _rootWeave != null &&
        foundReturn == null) {
      _rootWeave!.validateTermination(warningInTermination);
    }

    return container;
  }

  void generateArgumentVariableAssignments(RuntimeContainer container) {
    if (args == null || args!.isEmpty) {
      return;
    }

    // Assign parameters in reverse since they'll be popped off the evaluation stack
    // No need to generate EvalStart and EvalEnd since there's nothing being pushed
    // back onto the evaluation stack.
    for (var ii = args!.length - 1; ii >= 0; --ii) {
      final paramName = args![ii].identifier?.name;
      final assign = RuntimeVariableAssignment(paramName, true);
      container.addContentObj(assign);
    }
  }

  ParsedObject? contentWithNameAtLevel(
    String name, [
    FlowLevel? level,
    bool deepSearch = false,
  ]) {
    // Referencing self?
    if (level == flowLevel || level == null) {
      if (name == identifier?.name) {
        return this;
      }
    }

    if (level == FlowLevel.weavePoint || level == null) {
      ParsedObject? weavePointResult;

      if (_rootWeave != null) {
        weavePointResult = _rootWeave!.weavePointNamed(name) as ParsedObject?;
        if (weavePointResult != null) {
          return weavePointResult;
        }
      }

      // Stop now if we only wanted a result if it's a weave point?
      if (level == FlowLevel.weavePoint) {
        return deepSearch ? deepSearchForAnyLevelContent(name) : null;
      }
    }

    // If this flow would be incapable of containing the requested level, early out
    // (e.g. asking for a Knot from a Stitch)
    if (level != null && level.index < flowLevel.index) {
      return null;
    }

    final subFlow = _subFlowsByName[name];

    if (subFlow != null && (level == null || level == subFlow.flowLevel)) {
      return subFlow;
    }

    return deepSearch ? deepSearchForAnyLevelContent(name) : null;
  }

  ParsedObject? deepSearchForAnyLevelContent(String name) {
    final weaveResultSelf = contentWithNameAtLevel(
      name,
      FlowLevel.weavePoint,
      false,
    );

    if (weaveResultSelf != null) {
      return weaveResultSelf;
    }

    for (final value in _subFlowsByName.values) {
      final deepResult = value.contentWithNameAtLevel(name, null, true);

      if (deepResult != null) {
        return deepResult;
      }
    }

    return null;
  }

  @override
  void resolveReferences(Story context) {
    if (_startingSubFlowDivert != null) {
      if (_startingSubFlowRuntime == null) {
        throw Exception();
      }

      _startingSubFlowDivert!.targetPath = _startingSubFlowRuntime!.path;
    }

    super.resolveReferences(context);

    // Check validity of parameter names
    if (args != null) {
      for (final arg in args!) {
        if (arg.identifier == null) continue;
        context.checkForNamingCollisions(
          this,
          arg.identifier!,
          SymbolType.arg,
          'argument',
        );
      }

      // Separately, check for duplicate arugment names, since they aren't Parsed.Objects,
      // so have to be checked independently.
      for (var ii = 0; ii < args!.length; ii += 1) {
        for (var jj = ii + 1; jj < args!.length; jj += 1) {
          if (args![ii].identifier?.name == args![jj].identifier?.name) {
            error(
              'Multiple arguments with the same name: \'${args![ii].identifier}\'',
            );
          }
        }
      }
    }

    // Check naming collisions for knots and stitches
    if (flowLevel != FlowLevel.story && identifier != null) {
      // Weave points aren't FlowBases, so this will only be knot or stitch
      final symbolType = flowLevel == FlowLevel.knot
          ? SymbolType.knot
          : SymbolType.subFlowAndWeave;

      context.checkForNamingCollisions(this, identifier!, symbolType);
    }
  }

  void checkForDisallowedFunctionFlowControl() {
    // if (!(this instanceof Knot)) { // cannont use Knot here because of circular dependancy
    if (flowLevel != FlowLevel.knot) {
      error(
        "Functions cannot be stitches - i.e. they should be defined as '== function myFunc ==' rather than internal to another knot.",
      );
    }

    // Not allowed sub-flows
    for (final entry in _subFlowsByName.entries) {
      error(
        'Functions may not contain stitches, but saw \'${entry.key}\' within the function \'$identifier\'',
        entry.value,
      );
    }

    if (_rootWeave == null) {
      throw Exception();
    }

    final allDiverts = _rootWeave!.findAll<Divert>(Divert);
    for (final divert in allDiverts) {
      if (!divert.isFunctionCall && !(divert.parent is DivertTarget)) {
        error('Functions may not contain diverts, but saw \'$divert\'', divert);
      }
    }

    final allChoices = _rootWeave!.findAll<Choice>(Choice);
    for (final choice in allChoices) {
      error('Functions may not contain choices, but saw \'$choice\'', choice);
    }
  }

  void warningInTermination(ParsedObject terminatingObject) {
    var message =
        "Apparent loose end exists where the flow runs out. Do you need a '-> DONE' statement, choice or divert?";
    if (terminatingObject.parent == _rootWeave && _firstChildFlow != null) {
      message =
          '$message Note that if you intend to enter \'${_firstChildFlow!.identifier}\' next, you need to divert to it explicitly.';
    }

    final terminatingDivert = castOrNull<Divert>(terminatingObject);
    if (terminatingDivert != null && terminatingDivert.isTunnel) {
      message +=
          ' When final tunnel to \'${terminatingDivert.target} ->\' returns it won\'t have anywhere to go.';
    }

    warning(message, terminatingObject);
  }

  @override
  String toString() => "${typeName} '$identifier'";
}
