import '../../../../runtime_engine/container.dart';
import '../../../../runtime_engine/control_command.dart';
import '../../../../runtime_engine/error.dart';
import '../../../../runtime_engine/list_definition.dart' as runtime;
import '../../../../runtime_engine/story.dart' as runtime;
import '../../../../runtime_engine/variable_assignment.dart' as runtime;
import '../../../../misc_helpers.dart';
import '../error_type.dart';
import '../flow/closest_flow_base.dart';
import '../flow/flow_base.dart';
import '../flow/flow_level.dart';
import '../function_call.dart';
import '../identifier.dart';
import '../path.dart';
import '../symbol_type.dart';
import '../variable/variable_assignment.dart';
import 'author_warning.dart';
import 'declaration/constant_declaration.dart';
import 'declaration/external_declaration.dart';
import 'expression/expression.dart';
import 'flow/flow_base.dart';
import 'included_file.dart';
import 'list/list_definition.dart';
import 'list/list_element_definition.dart';
import 'object.dart';
import 'text.dart';

class Story extends FlowBase {
  static bool isReservedKeyword(String? name) {
    switch (name) {
      case 'true':
      case 'false':
      case 'not':
      case 'return':
      case 'else':
      case 'VAR':
      case 'CONST':
      case 'temp':
      case 'LIST':
      case 'function':
        return true;
    }

    return false;
  }

  InkErrorHandler? _errorHandler;
  bool _hadError = false;
  bool _hadWarning = false;
  final Set<RuntimeContainer> _dontFlattenContainers = {};
  final Map<String, ListDefinition> _listDefs = {};

  @override
  FlowLevel get flowLevel => FlowLevel.story;

  bool get hadError => _hadError;

  bool get hadWarning => _hadWarning;

  final Map<String, Expression> constants = {};
  final Map<String, ExternalDeclaration> externals = {};

  // Build setting for exporting:
  // When true, the visit count for *all* knots, stitches, choices,
  // and gathers is counted. When false, only those that are direclty
  // referenced by the ink are recorded. Use this flag to allow game-side
  // querying of  arbitrary knots/stitches etc.
  // Storing all counts is more robust and future proof (updates to the story file
  // that reference previously uncounted visits are possible, but generates a much
  // larger safe file, with a lot of potentially redundant counts.
  bool countAllVisits = false;

  Story(List<ParsedObject> toplevelObjects, [bool isInclude = false])
      : super(null, toplevelObjects, null, false, isInclude);

  @override
  String get typeName => 'Story';

  // Before this function is called, we have IncludedFile objects interspersed
  // in our content wherever an include statement was.
  // So that the include statement can be added in a sensible place (e.g. the
  // top of the file) without side-effects of jumping into a knot that was
  // defined in that include, we separate knots and stitches from anything
  // else defined at the top scope of the included file.
  //
  // Algorithm: For each IncludedFile we find, split its contents into
  // knots/stiches and any other content. Insert the normal content wherever
  // the include statement was, and append the knots/stitches to the very
  // end of the main story.
  @override
  void preProcessTopLevelObjects(List<ParsedObject> topLevelContent) {
    super.preProcessTopLevelObjects(topLevelContent);

    final flowsFromOtherFiles = <ParsedObject>[];

    // Inject included files
    for (var i = 0; i < topLevelContent.length; i++) {
      final obj = topLevelContent[i];
      if (obj is IncludedFile) {
        final file = obj;

        // Remove the IncludedFile itself
        final posOfObj = i;
        topLevelContent.removeAt(posOfObj);

        // When an included story fails to load, the include
        // line itself is still valid, so we have to handle it here
        if (file.includedStory != null) {
          final nonFlowContent = <ParsedObject>[];
          final subStory = file.includedStory!;
          // Allow empty file
          if (subStory.content.isNotEmpty) {
            for (final subStoryObj in subStory.content) {
              if (subStoryObj is FlowBase) {
                flowsFromOtherFiles.add(subStoryObj);
              } else {
                nonFlowContent.add(subStoryObj);
              }
            }

            // Add newline on the end of the include
            nonFlowContent.add(Text('\n'));

            // Add contents of the file in its place
            topLevelContent.insertAll(posOfObj, nonFlowContent);

            // Skip past the content of this sub story
            // (since it will already have recursively included
            //  any lines from other files)
          }
        }

        // Include object has been removed, with possible content inserted,
        // and position of 'i' will have been determined already.
        i--; // Adjust index since we removed an element
        continue;
      }
    }

    // Add the flows we collected from the included files to the
    // end of our list of our content
    topLevelContent.insertAll(0, flowsFromOtherFiles);
  }

  RuntimeStory? exportRuntime([InkErrorHandler? errorHandler]) {
    _errorHandler = errorHandler;

    // Find all constants before main export begins, so that VariableReferences know
    // whether to generate a runtime variable reference or the literal value
    constants.clear();
    for (final constDecl in findAll<ConstantDeclaration>(ConstantDeclaration)) {
      // Check for duplicate definitions
      final existingDefinition = constants[constDecl.constantName];

      if (existingDefinition != null) {
        if (!existingDefinition.equals(constDecl.expression)) {
          final errorMsg =
              'CONST \'${constDecl.constantName}\' has been redefined with a different value. Multiple definitions of the same CONST are valid so long as they contain the same value. Initial definition was on ${existingDefinition.debugMetadata}.';
          error(errorMsg, constDecl, false);
        }
      }

      if (constDecl.constantName != null) {
        constants[constDecl.constantName!] = constDecl.expression;
      }
    }

    // List definitions are treated like constants too - they should be usable
    // from other variable declarations.
    _listDefs.clear();
    for (final listDef in findAll<ListDefinition>(ListDefinition)) {
      if (listDef.identifier?.name != null) {
        _listDefs[listDef.identifier!.name!] = listDef;
      }
    }

    externals.clear();

    // Resolution of weave point names has to come first, before any runtime code generation
    // since names have to be ready before diverts start getting created.
    // (It used to be done in the constructor for a weave, but didn't allow us to generate
    // errors when name resolution failed.)
    resolveWeavePointNaming();

    // Get default implementation of runtimeObject, which calls ContainerBase's generation method
    final rootContainer = runtimeObject as RuntimeContainer;

    // Export initialisation of global variables
    // TODO: We *could* add this as a declarative block to the story itself...
    final variableInitialisation = RuntimeContainer();
    variableInitialisation.addContent(RuntimeControlCommand.evalStart());

    // Global variables are those that are local to the story and marked as global
    final runtimeLists = <RuntimeListDefinition>[];
    for (final entry in variableDeclarations.entries) {
      final value = entry.value;
      if (value.isGlobalDeclaration) {
        if (value.listDefinition != null) {
          _listDefs[entry.key] = value.listDefinition!;
          variableInitialisation.addContent(
            value.listDefinition!.runtimeObject!,
          );

          runtimeLists.add(value.listDefinition!.runtimeListDefinition);
        } else {
          if (value.expression == null) {
            throw Exception();
          }
          value.expression!.generateIntoContainer(variableInitialisation);
        }

        final runtimeVarAss = runtime.RuntimeVariableAssignment(entry.key, true);
        runtimeVarAss.isGlobal = true;
        variableInitialisation.addContent(runtimeVarAss);
      }
    }

    variableInitialisation.addContent(RuntimeControlCommand.evalEnd());
    variableInitialisation.addContent(RuntimeControlCommand.end());

    if (variableDeclarations.isNotEmpty) {
      variableInitialisation.name = 'global decl';
      rootContainer.addToNamedContentOnly(variableInitialisation);
    }

    // Signal that it's safe to exit without error, even if there are no choices generated
    // (this only happens at the end of top level content that isn't in any particular knot)
    rootContainer.addContent(RuntimeControlCommand.done());

    // Replace runtimeObject with Story object instead of the Runtime.Container generated by Parsed.ContainerBase
    final runtimeStory = RuntimeStory(rootContainer, runtimeLists);

    runtimeObject = runtimeStory;

    if (hadError) {
      return null;
    }

    // Optimisation step - inline containers that can be
    flattenContainersIn(rootContainer);

    // Now that the story has been fulled parsed into a hierarchy,
    // and the derived runtime hierarchy has been built, we can
    // resolve referenced symbols such as variables and paths.
    // e.g. for paths " -> knotName --> stitchName" into an INKPath (knotName.stitchName)
    // We don't make any assumptions that the INKPath follows the same
    // conventions as the script format, so we resolve to actual objects before
    // translating into an INKPath. (This also allows us to choose whether
    // we want the paths to be absolute)
    resolveReferences(this);

    if (hadError) {
      return null;
    }

    runtimeStory.resetState();

    return runtimeStory;
  }

  ListDefinition? resolveList(String listName) {
    final list = _listDefs[listName];
    if (list == null) {
      return null;
    }

    return list;
  }

  ListElementDefinition? resolveListItem(
    String? listName,
    String itemName, [
    ParsedObject? source,
  ]) {
    ListDefinition? listDef;

    // Search a specific list if we know its name (i.e. the form listName.itemName)
    if (listName != null && listName.isNotEmpty) {
      listDef = _listDefs[listName];
      if (listDef == null) {
        return null;
      }

      return listDef.itemNamed(itemName);
    } else {
      // Otherwise, try to search all lists

      ListElementDefinition? foundItem;
      ListDefinition? originalFoundList;

      for (final entry in _listDefs.entries) {
        final itemInThisList = entry.value.itemNamed(itemName);
        if (itemInThisList != null) {
          if (foundItem != null) {
            error(
              'Ambiguous item name \'$itemName\' found in multiple sets, including ${originalFoundList!.identifier} and ${entry.value.identifier}',
              source,
              false,
            );
          } else {
            foundItem = itemInThisList;
            originalFoundList = entry.value;
          }
        }
      }

      return foundItem;
    }
  }

  void flattenContainersIn(RuntimeContainer container) {
    // Need to create a collection to hold the inner containers
    // because otherwise we'd end up modifying during iteration
    final innerContainers = <RuntimeContainer>{};
    if (container.content.isNotEmpty) {
      for (final c in container.content) {
        final innerContainer = castOrNull<RuntimeContainer>(c);
        if (innerContainer != null) {
          innerContainers.add(innerContainer);
        }
      }
    }

    // Can't flatten the named inner containers, but we can at least
    // iterate through their children
    if (container.namedContent.isNotEmpty) {
      for (final value in container.namedContent.values) {
        final namedInnerContainer = castOrNull<RuntimeContainer>(value);
        if (namedInnerContainer != null) {
          innerContainers.add(namedInnerContainer);
        }
      }
    }

    for (final innerContainer in innerContainers) {
      tryFlattenContainer(innerContainer);
      flattenContainersIn(innerContainer);
    }
  }

  void tryFlattenContainer(RuntimeContainer container) {
    if ((container.namedContent.isNotEmpty) ||
        container.hasValidName ||
        _dontFlattenContainers.contains(container)) {
      return;
    }

    // Inline all the content in container into the parent
    final parentContainer = castOrNull<RuntimeContainer>(container.parent);
    if (parentContainer != null) {
      final contentIdx = parentContainer.content.indexOf(container);
      parentContainer.content.removeAt(contentIdx);

      final dm = container.ownDebugMetadata;

      if (container.content.isNotEmpty) {
        var insertIdx = contentIdx;
        for (final innerContent in container.content) {
          innerContent.parent = null;
          if (dm != null && innerContent.ownDebugMetadata == null) {
            innerContent.debugMetadata = dm;
          }

          parentContainer.insertContent(insertIdx, innerContent);
          insertIdx += 1;
        }
      }
    }
  }

  void error(
    String message, [
    ParsedObject? source,
    bool? isWarning,
  ]) {
    var errorType = isWarning == true
        ? ErrorType.warning
        : ErrorType.error;

    var sb = '';
    if (source is AuthorWarning) {
      sb += 'TODO: ';
      errorType = ErrorType.author;
    } else if (isWarning == true) {
      sb += 'WARNING: ';
    } else {
      sb += 'ERROR: ';
    }

    if (source != null &&
        source.debugMetadata != null &&
        source.debugMetadata!.startLineNumber >= 1) {
      if (source.debugMetadata!.fileName != null) {
        sb += '\'${source.debugMetadata!.fileName}\' ';
      }

      sb += 'line ${source.debugMetadata!.startLineNumber}: ';
    }

    sb += message;

    message = sb;

    if (_errorHandler != null) {
      // Convert compiler ErrorType to runtime InkErrorType
      InkErrorType runtimeErrorType;
      switch (errorType) {
        case ErrorType.author:
          runtimeErrorType = InkErrorType.author;
          break;
        case ErrorType.warning:
          runtimeErrorType = InkErrorType.warning;
          break;
        case ErrorType.error:
          runtimeErrorType = InkErrorType.error;
          break;
      }
      _errorHandler!(message, runtimeErrorType);
    } else {
      throw Exception(message);
    }

    _hadError = errorType == ErrorType.error;
    _hadWarning = errorType == ErrorType.warning;
  }

  void resetError() {
    _hadError = false;
    _hadWarning = false;
  }

  bool isExternal(String namedFuncTarget) => externals.containsKey(namedFuncTarget);

  void addExternal(ExternalDeclaration decl) {
    if (externals.containsKey(decl.name)) {
      error(
        'Duplicate EXTERNAL definition of \'${decl.name}\'',
        decl,
        false,
      );
    } else if (decl.name != null) {
      externals[decl.name!] = decl;
    }
  }

  void dontFlattenContainer(RuntimeContainer container) {
    _dontFlattenContainers.add(container);
  }

  void nameConflictError(
    ParsedObject obj,
    String name,
    ParsedObject existingObj,
    String typeNameToPrint,
  ) {
    obj.error(
      '${typeNameToPrint} \'$name\': name has already been used for a ${existingObj.typeName.toLowerCase()} on ${existingObj.debugMetadata}',
    );
  }

  // Check given symbol type against everything that's of a higher priority in the ordered SymbolType enum (above).
  // When the given symbol type level is reached, we early-out / return.
  void checkForNamingCollisions(
    ParsedObject obj,
    Identifier identifier,
    SymbolType symbolType, [
    String typeNameOverride = '',
  ]) {
    final typeNameToPrint = typeNameOverride.isNotEmpty
        ? typeNameOverride
        : obj.typeName;
    if (isReservedKeyword(identifier.name)) {
      obj.error(
        '\'$identifier\' cannot be used for the name of a ${typeNameToPrint.toLowerCase()} because it\'s a reserved keyword',
      );
      return;
    } else if (FunctionCall.isBuiltIn(identifier.name ?? '')) {
      obj.error(
        '\'$identifier\' cannot be used for the name of a ${typeNameToPrint.toLowerCase()} because it\'s a built in function',
      );

      return;
    }

    // Top level knots
    final maybeKnotOrFunction = contentWithNameAtLevel(
      identifier.name ?? '',
      FlowLevel.knot,
    );

    final knotOrFunction = castOrNull<FlowBase>(maybeKnotOrFunction);

    if (knotOrFunction != null &&
        (knotOrFunction != obj || symbolType == SymbolType.arg)) {
      nameConflictError(
        obj,
        identifier.name ?? '',
        knotOrFunction,
        typeNameToPrint,
      );
      return;
    }

    if (symbolType.index < SymbolType.list.index) {
      return;
    }

    // Lists
    for (final entry in _listDefs.entries) {
      if (identifier.name == entry.key &&
          obj != entry.value &&
          entry.value.variableAssignment != obj) {
        nameConflictError(obj, identifier.name ?? '', entry.value, typeNameToPrint);
      }

      // We don't check for conflicts between individual elements in
      // different lists because they are namespaced.
      if (obj is! ListElementDefinition) {
        for (final item in entry.value.itemDefinitions) {
          if (identifier.name == item.name) {
            nameConflictError(
              obj,
              identifier.name ?? '',
              item,
              typeNameToPrint,
            );
          }
        }
      }
    }

    // Don't check for VAR->VAR conflicts because that's handled separately
    // (necessary since checking looks up in a dictionary)
    if (symbolType.index <= SymbolType.var_.index) {
      return;
    }

    // Global variable collision
    final varDecl = (identifier.name != null &&
            variableDeclarations.containsKey(identifier.name))
        ? variableDeclarations[identifier.name]
        : null;
    if (varDecl != null &&
        varDecl != obj &&
        varDecl.isGlobalDeclaration &&
        varDecl.listDefinition == null) {
      nameConflictError(
        obj,
        identifier.name ?? '',
        varDecl,
        typeNameToPrint,
      );
    }

    if (symbolType.index < SymbolType.subFlowAndWeave.index) {
      return;
    }

    // Stitches, Choices and Gathers
    final path = Path(identifier);
    final targetContent = path.resolveFromContext(obj);
    if (targetContent != null && targetContent != obj) {
      nameConflictError(
        obj,
        identifier.name ?? '',
        targetContent,
        typeNameToPrint,
      );
      return;
    }

    if (symbolType.index < SymbolType.arg.index) {
      return;
    }

    // Arguments to the current flow
    if (symbolType != SymbolType.arg) {
      FlowBase? flow = castOrNull<FlowBase>(obj);
      if (flow == null) {
        flow = closestFlowBase(obj);
      }

      if (flow != null &&
          flow.hasParameters &&
          flow.args != null) {
        for (final arg in flow.args!) {
          if (arg.identifier?.name == identifier.name) {
            obj.error(
              '${typeNameToPrint} \'$identifier\': name has already been used for a argument to ${flow.identifier} on ${flow.debugMetadata}',
            );

            return;
          }
        }
      }
    }
  }
}

