import 'package:inkdart_runtime/src/container.dart';
import 'package:inkdart_runtime/src/misc_helpers.dart';
import 'package:inkdart_runtime/src/variable_reference.dart';
import '../content_list.dart';
import '../expression/expression.dart';
import '../flow/flow_base.dart';
import '../identifier.dart';
import '../path.dart';
import '../story.dart';
import '../weave.dart';

class ParsedVariableReference extends ParsedExpression {
  //----------------------------
  // INSTANCE VARIABLES

  RuntimeVariableReference? _runtimeVarRef;
  final List<ParsedIdentifier> pathIdentifiers;
  // Only known after GenerateIntoContainer has run
  bool isConstantReference = false;
  bool isListItemReference = false;

  //----------------------------
  // CONSTRUCTORS

  ParsedVariableReference(this.pathIdentifiers) : super();

  //----------------------------
  // GETTERS & SETTERS

  // - Normal variables have a single item in their "path"
  // - Knot/stitch names for read counts are actual dot-separated paths
  //   (though this isn't actually used at time of writing)
  // - List names are dot separated: listName.itemName (or just itemName)
  String get name => path.join('.');

  List<String> get path => pathIdentifiers
      .map((id) => id.name)
      .where((name) => name.isNotEmpty)
      .toList();

  ParsedIdentifier? get identifier {
    if (pathIdentifiers.isEmpty) {
      return null;
    }
    final name = path.join('.');
    return ParsedIdentifier(name);
  }

  RuntimeVariableReference? get runtimeVarRef => _runtimeVarRef;

  @override
  String get typeName => 'ref';

  //----------------------------
  // PUBLIC METHODS

  @override
  void generateIntoContainer(RuntimeContainer container) {
    final constantValue = story.constants[name];

    // If it's a constant reference, just generate the literal expression
    // value. It's okay to access the constants at code generation time,
    // since the first thing the ExportRuntime function does it search for
    // all the constants in the story hierarchy, so they're all available.
    if (constantValue != null) {
      constantValue.generateConstantIntoContainer(container);
      isConstantReference = true;

      return;
    }

    _runtimeVarRef = RuntimeVariableReference(name);

    // List item reference?
    // Path might be to a list (listName.listItemName or just listItemName)
    if (path.length == 1 || path.length == 2) {
      String listItemName;
      String listName;

      if (path.length == 1) {
        listItemName = path[0];
        listName = '';
      } else {
        listName = path[0];
        listItemName = path[1];
      }

      final listItem = story.resolveListItem(listName, listItemName, this);

      if (listItem != null) {
        isListItemReference = true;
      }
    }

    container.addContentObj(_runtimeVarRef!);
  }

  @override
  void resolveReferences(ParsedStory context) {
    super.resolveReferences(context);

    // Work is already done if it's a constant or list item reference
    if (isConstantReference || isListItemReference) {
      return;
    }

    // Is it a read count?
    final parsedPath = ParsedPath(pathIdentifiers);
    final targetForCount = parsedPath.resolveFromContext(this);
    if (targetForCount != null) {
      if (targetForCount.containerForCounting == null) {
        throw Exception();
      }

      targetForCount.containerForCounting!.visitsShouldBeCounted = true;

      // If this is an argument to a function that wants a variable to be
      // passed by reference, then the Parsed.Divert will have generated a
      // Runtime.VariablePointerValue instead of allowing this object to
      // generate its RuntimeVariableReference. This only happens under
      // error condition since we shouldn't be passing a read count by
      // reference, but we don't want it to crash!
      if (_runtimeVarRef == null) {
        return;
      }

      _runtimeVarRef!.pathForCount = targetForCount.runtimePath;
      _runtimeVarRef!.name = null;

      // Check for very specific writer error: getting read count and
      // printing it as content rather than as a piece of logic
      // e.g. Writing {myFunc} instead of {myFunc()}
      final targetFlow = castOrNull<ParsedFlowBase>(targetForCount);
      if (targetFlow != null && targetFlow.isFunction) {
        // Is parent context content rather than logic?
        if (parent is ParsedWeave ||
            parent is ParsedContentList ||
            parent is ParsedFlowBase) {
          warning(
            '\'${targetFlow.identifier}\' being used as read count rather '
            'than being called as function. Perhaps you intended to write '
            '${targetFlow.identifier}()',
          );
        }
      }

      return;
    }

    // Couldn't find this multi-part path at all, whether as a divert
    // target or as a list item reference.
    if (path.length > 1) {
      var errorMsg = 'Could not find target for read count: $parsedPath';
      if (path.length <= 2) {
        errorMsg +=
            ', or couldn\'t find list item with the name ${path.join(',')}';
      }

      error(errorMsg);

      return;
    }

    if (!context.resolveVariableWithName(name, this).found) {
      error('Unresolved variable: $name', this);
    }
  }

  @override
  String toString() => '{${path.join('.')}}';
}
