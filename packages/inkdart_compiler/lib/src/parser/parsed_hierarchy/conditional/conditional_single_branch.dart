import 'package:inkdart_runtime/src/container.dart';
import 'package:inkdart_runtime/src/control_command.dart';
import 'package:inkdart_runtime/src/divert.dart';
import 'package:inkdart_runtime/src/native_function_call.dart';
import 'package:inkdart_runtime/src/object.dart';
import 'package:inkdart_runtime/src/value.dart';
import 'package:inkdart_runtime/src/misc_helpers.dart';
import '../expression/expression.dart';
import '../object.dart';
import '../story.dart';
import '../text.dart';
import '../weave.dart';

class ParsedConditionalSingleBranch extends ParsedObject {
  //----------------------------
  // INSTANCE VARIABLES

  RuntimeContainer? _contentContainer;
  RuntimeDivert? _conditionalDivert;
  ParsedExpression? _ownExpression;
  ParsedWeave? _innerWeave;
  // bool condition, e.g.:
  // { 5 == 4:
  //   - the true branch
  //   - the false branch
  // }
  bool isTrueBranch = false;

  // In the above example, match equality of x with 4 for the first branch.
  // This is as opposed to simply evaluating boolean equality for each
  // branch, example when shouldMatchEquality is FALSE:
  // {
  //    3 > 2:  This will happen
  //    2 > 3:  This won't happen
  // }
  bool matchingEquality = false;
  bool isElse = false;
  bool isInline = false;
  RuntimeDivert? returnDivert;

  //----------------------------
  // CONSTRUCTORS

  ParsedConditionalSingleBranch([List<ParsedObject>? content]) : super() {
    // Branches are allowed to be empty
    if (content != null && content.isNotEmpty) {
      _innerWeave = ParsedWeave(content);
      addContent(_innerWeave!);
    }
  }

  //----------------------------
  // GETTERS & SETTERS

  // When each branch has its own expression like a switch statement, this
  // is non-null. e.g.
  // { x:
  //    - 4: the value of x is four (ownExpression is the value 4)
  //    - 3: the value of x is three
  // }
  ParsedExpression? get ownExpression => _ownExpression;

  set ownExpression(ParsedExpression? value) {
    _ownExpression = value;
    if (_ownExpression != null) {
      addContent(_ownExpression!);
    }
  }

  @override
  String get typeName => 'ConditionalSingleBranch';

  //----------------------------
  // PUBLIC METHODS

  // Runtime content can be summarised as follows:
  //  - Evaluate an expression if necessary to branch on
  //  - Branch to a named container if true
  //       - Divert back to main flow
  //         (owner Conditional is in control of this target point)
  @override
  RuntimeObject? generateRuntimeObject() {
    // Check for common mistake, of putting "else:" instead of "- else:"
    if (_innerWeave != null) {
      for (final c in _innerWeave!.content) {
        final text = castOrNull<ParsedText>(c);
        if (text != null) {
          // Don't need to trim at the start since the parser handles that
          // already
          if (text.text.startsWith('else:')) {
            warning(
              "Saw the text 'else:' which is being treated as content. Did "
              "you mean '- else:'?",
              text,
            );
          }
        }
      }
    }

    final container = RuntimeContainer();

    // Are we testing against a condition that's used for more than just this
    // branch? If so, the first thing we need to do is replicate the value
    // that's on the evaluation stack so that we don't fully consume it, in
    // case other branches need to use it.
    final duplicatesStackValue = matchingEquality && !isElse;

    if (duplicatesStackValue) {
      container.addContentObj(RuntimeControlCommand.duplicate());
    }

    _conditionalDivert = RuntimeDivert();

    // else clause is unconditional catch-all, otherwise the divert is
    // conditional
    _conditionalDivert!.isConditional = !isElse;

    // Need extra evaluation?
    if (!isTrueBranch && !isElse) {
      final needsEval = ownExpression != null;
      if (needsEval) {
        container.addContentObj(RuntimeControlCommand.evalStart());
      }

      if (ownExpression != null) {
        ownExpression!.generateIntoContainer(container);
      }

      // Uses existing duplicated value
      if (matchingEquality) {
        container.addContentObj(RuntimeNativeFunctionCall.callWithName('=='));
      }

      if (needsEval) {
        container.addContentObj(RuntimeControlCommand.evalEnd());
      }
    }

    // Will pop from stack if conditional
    container.addContentObj(_conditionalDivert!);

    _contentContainer = generateRuntimeForContent();
    _contentContainer!.name = 'b';

    // Multi-line conditionals get a newline at the start of each branch (as
    // opposed to the start of the multi-line conditional since the condition
    // may evaluate to false.)
    if (!isInline) {
      _contentContainer!.insertContent(RuntimeStringValue('\n'), 0);
    }

    if (duplicatesStackValue || (isElse && matchingEquality)) {
      _contentContainer!.insertContent(
        RuntimeControlCommand.popEvaluatedValue(),
        0,
      );
    }

    container.addToNamedContentOnly(_contentContainer!);

    returnDivert = RuntimeDivert();
    _contentContainer!.addContentObj(returnDivert!);

    return container;
  }

  RuntimeContainer generateRuntimeForContent() {
    // Empty branch - create empty container
    if (_innerWeave == null) {
      return RuntimeContainer();
    }

    return _innerWeave!.rootContainer;
  }

  @override
  void resolveReferences(ParsedStory context) {
    if (_conditionalDivert == null || _contentContainer == null) {
      throw Exception();
    }

    _conditionalDivert!.targetPath = _contentContainer!.path;
    super.resolveReferences(context);
  }
}
