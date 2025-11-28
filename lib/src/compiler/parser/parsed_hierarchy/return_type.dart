import '../../../../runtime_engine/container.dart';
import '../../../../runtime_engine/control_command.dart';
import '../../../../runtime_engine/object.dart' as runtime;
import '../../../../runtime_engine/void.dart';
import '../expression/expression.dart';
import '../object.dart';

class ReturnType extends ParsedObject {
  Expression? returnedExpression;

  ReturnType([this.returnedExpression]) : super() {
    if (returnedExpression != null) {
      this.returnedExpression = addContent<Expression>(returnedExpression!);
    }
  }

  @override
  String get typeName => 'ReturnType';

  @override
  RuntimeObject? generateRuntimeObject() {
    final container = RuntimeContainer();

    if (returnedExpression != null) {
      // Evaluate expression
      container.addContent(returnedExpression!.runtimeObject);
    } else {
      // Return Runtime.Void when there's no expression to evaluate
      // (This evaluation will just add the Void object to the evaluation stack)
      container.addContent(RuntimeControlCommand.evalStart());
      container.addContent(RuntimeVoid());
      container.addContent(RuntimeControlCommand.evalEnd());
    }

    // Then pop the call stack
    // (the evaluated expression will leave the return value on the evaluation stack)
    container.addContent(RuntimeControlCommand.popFunction());

    return container;
  }
}

