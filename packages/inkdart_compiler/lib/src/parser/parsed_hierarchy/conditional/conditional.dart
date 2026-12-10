import 'package:inkdart_runtime/src/container.dart';
import 'package:inkdart_runtime/src/control_command.dart';
import 'package:inkdart_runtime/src/object.dart';
import '../expression/expression.dart';
import '../object.dart';
import '../story.dart';
import 'conditional_single_branch.dart';

class ParsedConditional extends ParsedObject {
  //----------------------------
  // INSTANCE VARIABLES

  RuntimeControlCommand? _reJoinTarget;
  final ParsedExpression? _initialCondition;
  final List<ParsedConditionalSingleBranch> _branches;

  //----------------------------
  // CONSTRUCTORS

  ParsedConditional(this._initialCondition, this._branches) : super() {
    if (_initialCondition != null) {
      addContent(_initialCondition);
    }

    if (_branches.isNotEmpty) {
      addContent(_branches);
    }
  }

  //----------------------------
  // GETTERS & SETTERS

  @override
  String get typeName => 'Conditional';

  //----------------------------
  // PUBLIC METHODS

  @override
  RuntimeObject? generateRuntimeObject() {
    final container = RuntimeContainer();

    // Initial condition
    if (_initialCondition != null) {
      container.addContentObj(_initialCondition.runtimeObject);
    }

    // Individual branches
    for (final branch in _branches) {
      final branchContainer = branch.runtimeObject;
      container.addContentObj(branchContainer);
    }

    // If it's a switch-like conditional, each branch will have a
    // "duplicate" operation for the original switched value. If there's
    // no final else clause and we fall all the way through, we need to
    // clean up. (An else clause doesn't dup but it *does* pop)
    if (_initialCondition != null &&
        _branches.isNotEmpty &&
        _branches[0].ownExpression != null &&
        !_branches[_branches.length - 1].isElse) {
      container.addContentObj(RuntimeControlCommand.popEvaluatedValue());
    }

    // Target for branches to rejoin to
    _reJoinTarget = RuntimeControlCommand.noOp();
    container.addContentObj(_reJoinTarget!);

    return container;
  }

  @override
  void resolveReferences(ParsedStory context) {
    final pathToReJoin = _reJoinTarget!.path;

    for (final branch in _branches) {
      if (branch.returnDivert == null) {
        throw Exception();
      }

      branch.returnDivert!.targetPath = pathToReJoin;
    }

    super.resolveReferences(context);
  }
}
