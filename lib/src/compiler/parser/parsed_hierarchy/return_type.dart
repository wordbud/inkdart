import '../../../runtime_engine/container.dart';
import '../../../runtime_engine/control_command.dart';
import '../../../runtime_engine/object.dart';
import '../../../runtime_engine/void.dart';
import 'expression/expression.dart';
import 'object.dart';

class ParsedReturnType extends ParsedObject {
  ParsedExpression? returnedExpression;

  ParsedReturnType([this.returnedExpression]) : super() {
    if (returnedExpression != null) {
      returnedExpression = addContent<ParsedExpression>(returnedExpression!);
    }
  }

  @override
  String get typeName => 'ReturnType';

  @override
  RuntimeObject? generateRuntimeObject() {
    final container = RuntimeContainer();

    if (returnedExpression != null) {
      // Evaluate expression
      container.addContentObj(returnedExpression!.runtimeObject);
    } else {
      // Return Runtime.Void when there's no expression to evaluate
      // (This evaluation will just add the Void object to the evaluation stack)
      container.addContentObj(RuntimeControlCommand.evalStart());
      container.addContentObj(RuntimeVoid());
      container.addContentObj(RuntimeControlCommand.evalEnd());
    }

    // Then pop the call stack
    // (the evaluated expression will leave the return value on the evaluation stack)
    container.addContentObj(RuntimeControlCommand.popFunction());

    return container;
  }
}
