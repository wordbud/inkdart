import '../../../../runtime_engine/container.dart';
import '../../../../runtime_engine/control_command.dart';
import '../../../../runtime_engine/object.dart' show RuntimeObject;
import '../object.dart';

abstract class Expression extends ParsedObject {
  void generateIntoContainer(RuntimeContainer container);

  RuntimeContainer? _prototypeRuntimeConstantExpression;
  bool outputWhenComplete = false;

  @override
  RuntimeObject? generateRuntimeObject() {
    final container = RuntimeContainer();

    // Tell Runtime to start evaluating the following content as an expression
    container.addContentObj(RuntimeControlCommand.evalStart());

    generateIntoContainer(container);

    // Tell Runtime to output the result of the expression evaluation to the output stream
    if (outputWhenComplete) {
      container.addContentObj(RuntimeControlCommand.evalOutput());
    }

    // Tell Runtime to stop evaluating the content as an expression
    container.addContentObj(RuntimeControlCommand.evalEnd());

    return container;
  }

  // When generating the value of a constant expression,
  // we can't just keep generating the same constant expression into
  // different places where the constant value is referenced, since then
  // the same runtime objects would be used in multiple places, which
  // is impossible since each runtime object should have one parent.
  // Instead, we generate a prototype of the runtime object(s), then
  // copy them each time they're used.
  void generateConstantIntoContainer(RuntimeContainer container) {
    if (_prototypeRuntimeConstantExpression == null) {
      _prototypeRuntimeConstantExpression = RuntimeContainer();
      generateIntoContainer(_prototypeRuntimeConstantExpression!);
    }

    for (final runtimeObj in _prototypeRuntimeConstantExpression!.content) {
      final copy = runtimeObj.copy();
      if (copy != null) {
        container.addContentObj(copy);
      }
    }
  }

  @override
  String get typeName => 'Expression';

  // eslint-disable-next-line @typescript-eslint/no-unused-vars
  @override
  bool equals(ParsedObject obj) => false;

  @override
  String toString() => 'No string value in JavaScript.';
}
