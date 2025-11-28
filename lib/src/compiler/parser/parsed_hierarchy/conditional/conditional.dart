import '../../../../runtime_engine/container.dart';
import '../../../../runtime_engine/control_command.dart';
import '../../../../runtime_engine/object.dart' show RuntimeObject;
import '../expression/expression.dart';
import '../object.dart';
import '../story.dart';
import 'conditional_single_branch.dart';

class Conditional extends ParsedObject {
  RuntimeControlCommand? _reJoinTarget;

  final Expression initialCondition;
  final List<ConditionalSingleBranch> branches;

  Conditional(this.initialCondition, this.branches) : super() {
    if (initialCondition != null) {
      addContent(initialCondition);
    }

    if (branches.isNotEmpty) {
      addContent(branches);
    }
  }

  @override
  String get typeName => 'Conditional';

  @override
  RuntimeObject? generateRuntimeObject() {
    final container = RuntimeContainer();

    // Initial condition
    if (initialCondition != null) {
      container.addContentObj(initialCondition.runtimeObject);
    }

    // Individual branches
    for (final branch in branches) {
      final branchContainer = branch.runtimeObject;
      container.addContentObj(branchContainer);
    }

    // If it's a switch-like conditional, each branch
    // will have a "duplicate" operation for the original
    // switched value. If there's no final else clause
    // and we fall all the way through, we need to clean up.
    // (An else clause doesn't dup but it *does* pop)
    if (initialCondition != null &&
        branches.isNotEmpty &&
        branches[0].ownExpression != null &&
        !branches[branches.length - 1].isElse) {
      container.addContentObj(RuntimeControlCommand.popEvaluatedValue());
    }

    // Target for branches to rejoin to
    _reJoinTarget = RuntimeControlCommand.noOp();
    container.addContentObj(_reJoinTarget!);

    return container;
  }

  @override
  void resolveReferences(Story context) {
    final pathToReJoin = _reJoinTarget!.path;

    for (final branch in branches) {
      if (branch.returnDivert == null) {
        throw Exception();
      }

      branch.returnDivert!.targetPath = pathToReJoin;
    }

    super.resolveReferences(context);
  }
}
