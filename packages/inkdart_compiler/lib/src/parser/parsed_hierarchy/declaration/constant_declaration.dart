import 'package:inkdart_runtime/object_model.dart';
import '../expression/expression.dart';
import '../identifier.dart';
import '../object.dart';
import '../story.dart';
import '../symbol_type.dart';

class ParsedConstantDeclaration extends ParsedObject {
  //----------------------------
  // INSTANCE VARIABLES

  final ParsedIdentifier _constantIdentifier;
  ParsedExpression? _expression;

  //----------------------------
  // CONSTRUCTORS

  ParsedConstantDeclaration(
    ParsedIdentifier name,
    ParsedExpression assignedExpression,
  ) : _constantIdentifier = name,
      super() {
    // Defensive programming in case parsing of assignedExpression failed
    _expression = addContent<ParsedExpression>(assignedExpression);
  }

  //----------------------------
  // GETTERS & SETTERS

  ParsedExpression get expression {
    if (_expression == null) {
      throw Exception();
    }

    return _expression!;
  }

  String? get constantName => _constantIdentifier.name;

  @override
  String get typeName => 'CONST';

  //----------------------------
  // PUBLIC METHODS

  @override
  RuntimeObject? generateRuntimeObject() {
    // Global declarations don't generate actual procedural runtime objects,
    // but instead add a global variable to the story itself. The story then
    // initialises them all in one go at the start of the game.
    return null;
  }

  @override
  void resolveReferences(ParsedStory context) {
    super.resolveReferences(context);
    context.checkForNamingCollisions(
      this,
      _constantIdentifier,
      ParsedSymbolType.var_,
    );
  }
}
