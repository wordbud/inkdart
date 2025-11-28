import '../../../../runtime_engine/object.dart' as runtime;
import '../expression/expression.dart';
import '../identifier.dart';
import '../object.dart';
import '../story.dart';
import '../symbol_type.dart';

class ConstantDeclaration extends ParsedObject {
  Identifier constantIdentifier;

  Expression? _expression;

  Expression get expression {
    if (_expression == null) {
      throw Exception();
    }

    return _expression!;
  }

  String? get constantName => constantIdentifier.name;

  ConstantDeclaration(Identifier name, Expression assignedExpression)
      : constantIdentifier = name,
        super() {
    // Defensive programming in case parsing of assignedExpression failed
    if (assignedExpression != null) {
      _expression = addContent<Expression>(assignedExpression);
    }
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
  void resolveReferences(Story context) {
    super.resolveReferences(context);
    context.checkForNamingCollisions(
      this,
      constantIdentifier,
      SymbolType.var_,
    );
  }
}

