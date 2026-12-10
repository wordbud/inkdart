import 'package:inkdart_runtime/src/container.dart';
import 'package:inkdart_runtime/src/misc_helpers.dart';
import 'package:inkdart_runtime/src/object.dart';
import 'package:inkdart_runtime/src/variable_assignment.dart';
import '../expression/expression.dart';
import '../flow/closest_flow_base.dart';
import '../flow/flow_base.dart';
import '../identifier.dart';
import '../list/list_definition.dart';
import '../object.dart';
import '../story.dart';
import '../symbol_type.dart';
import 'variable_reference.dart';

class ParsedVariableAssignment extends ParsedObject {
  //----------------------------
  // INSTANCE VARIABLES

  RuntimeVariableAssignment? _runtimeAssignment;
  final ParsedIdentifier variableIdentifier;
  ParsedExpression? expression;
  ParsedListDefinition? listDefinition;
  final bool isGlobalDeclaration;
  final bool _isNewTemporaryDeclaration;

  //----------------------------
  // CONSTRUCTORS

  ParsedVariableAssignment({
    ParsedExpression? assignedExpression,
    this.isGlobalDeclaration = false,
    bool isTemporaryNewDeclaration = false,
    ParsedListDefinition? listDef,
    required this.variableIdentifier,
  }) : _isNewTemporaryDeclaration = isTemporaryNewDeclaration,
       super() {
    // Defensive programming in case parsing of assignedExpression failed
    if (listDef != null) {
      listDefinition = addContent<ParsedListDefinition>(listDef);
      listDefinition!.variableAssignment = this;

      // List definitions are always global
      // isGlobalDeclaration = true; // This is already set in the parameter
    } else if (assignedExpression != null) {
      expression = addContent<ParsedExpression>(assignedExpression);
    }
  }

  //----------------------------
  // GETTERS & SETTERS

  String get variableName => variableIdentifier.name;

  bool get isDeclaration => isGlobalDeclaration || _isNewTemporaryDeclaration;

  @override
  String get typeName {
    if (_isNewTemporaryDeclaration) {
      return 'temp';
    } else if (isGlobalDeclaration) {
      if (listDefinition != null) {
        return 'LIST';
      }
      return 'VAR';
    }

    return 'variable assignment';
  }

  //----------------------------
  // PUBLIC METHODS

  @override
  RuntimeObject? generateRuntimeObject() {
    ParsedFlowBase? newDeclScope;
    if (isGlobalDeclaration) {
      newDeclScope = story;
    } else if (_isNewTemporaryDeclaration) {
      newDeclScope = closestFlowBase(this);
    }

    if (newDeclScope != null) {
      newDeclScope.addNewVariableDeclaration(this);
    }

    // Global declarations don't generate actual procedural runtime objects,
    // but instead add a global variable to the story itself. The story then
    // initialises them all in one go at the start of the game.
    if (isGlobalDeclaration) {
      return null;
    }

    final container = RuntimeContainer();

    // The expression's runtimeObject is actually another nested container
    if (expression != null) {
      container.addContentObj(expression!.runtimeObject);
    } else if (listDefinition != null) {
      container.addContentObj(listDefinition!.runtimeObject);
    }

    _runtimeAssignment = RuntimeVariableAssignment(
      variableName,
      _isNewTemporaryDeclaration,
    );

    container.addContentObj(_runtimeAssignment!);

    return container;
  }

  @override
  void resolveReferences(ParsedStory context) {
    super.resolveReferences(context);

    // List definitions are checked for conflicts separately
    if (isDeclaration && listDefinition == null) {
      context.checkForNamingCollisions(
        this,
        variableIdentifier,
        isGlobalDeclaration ? ParsedSymbolType.var_ : ParsedSymbolType.temp,
      );
    }

    // Initial VAR x = [intialValue] declaration, not re-assignment
    if (isGlobalDeclaration) {
      final variableReference = castOrNull<ParsedVariableReference>(expression);
      if (variableReference != null &&
          !variableReference.isConstantReference &&
          !variableReference.isListItemReference) {
        error(
          'global variable assignments cannot refer to other variables, only '
          'literal values, constants and list items',
        );
      }
    }

    if (!_isNewTemporaryDeclaration) {
      final resolvedVarAssignment = context.resolveVariableWithName(
        variableName,
        this,
      );

      if (!resolvedVarAssignment.found) {
        if (story.constants.containsKey(variableName)) {
          error(
            'Can\'t re-assign to a constant (do you need to use VAR when declaring \'$variableName\'?)',
            this,
          );
        } else {
          error(
            'Variable could not be found to assign to: \'$variableName\'',
            this,
          );
        }
      }

      // A runtime assignment may not have been generated if it's the initial
      // global declaration, since these are hoisted out and handled specially
      // in Story.ExportRuntime.
      if (_runtimeAssignment != null) {
        _runtimeAssignment!.isGlobal = resolvedVarAssignment.isGlobal;
      }
    }
  }

  @override
  String toString() {
    if (isGlobalDeclaration) {
      return 'VAR $variableName';
    } else if (_isNewTemporaryDeclaration) {
      return '~ temp $variableName';
    }
    return variableName;
  }
}
