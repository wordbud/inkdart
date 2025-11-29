import '../../../../runtime_engine/object.dart' show RuntimeObject;
import '../expression/expression.dart';
import '../identifier.dart';
import '../object.dart';
import '../story.dart';
import '../symbol_type.dart';

class ParsedConstantDeclaration extends ParsedObject {
  ParsedIdentifier constantIdentifier;

  ParsedExpression? _expression;

  ParsedExpression get expression {
    if (_expression == null) {
      throw Exception();
    }

    return _expression!;
  }

  String? get constantName => constantIdentifier.name;

  ParsedConstantDeclaration(
    ParsedIdentifier name,
    ParsedExpression assignedExpression,
  ) : constantIdentifier = name,
      super() {
    // Defensive programming in case parsing of assignedExpression failed
    _expression = addContent<ParsedExpression>(assignedExpression);
  }

  @override
  String get typeName => 'CONST';

  @override
  RuntimeObject? generateRuntimeObject() {
    // Global declarations don't generate actual procedural
    // runtime objects, but instead add a global variable to the story itself.
    // The story then initialises them all in one go at the start of the game.
    return null;
  }

  @override
  void resolveReferences(ParsedStory context) {
    super.resolveReferences(context);
    context.checkForNamingCollisions(
      this,
      constantIdentifier,
      ParsedSymbolType.var_,
    );
  }
}
