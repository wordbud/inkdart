import 'package:inkdart_runtime/src/choice_point.dart';
import 'package:inkdart_runtime/src/container.dart';
import 'package:inkdart_runtime/src/control_command.dart';
import 'package:inkdart_runtime/src/divert.dart';
import 'package:inkdart_runtime/src/i_named_content.dart';
import 'package:inkdart_runtime/src/object.dart';
import 'package:inkdart_runtime/src/path.dart';
import 'package:inkdart_runtime/src/value.dart';
import 'package:inkdart_runtime/src/variable_assignment.dart';
import 'content_list.dart';
import 'expression/expression.dart';
import 'i_weave_point.dart';
import 'identifier.dart';
import 'object.dart';
import 'story.dart';
import 'symbol_type.dart';

class ParsedChoice extends ParsedObject
    implements ParsedIWeavePoint, RuntimeINamedContent {
  //----------------------------
  // INSTANCE VARIABLES

  ParsedExpression? _condition;
  RuntimeContainer? _innerContentContainer;
  RuntimeContainer? _outerContainer;
  RuntimeChoicePoint? _runtimeChoice;
  RuntimeDivertTargetValue? _returnToR1;
  RuntimeDivertTargetValue? _returnToR2;
  RuntimeContainer? _r1Label;
  RuntimeContainer? _r2Label;
  RuntimeDivert? _divertToStartContentOuter;
  RuntimeDivert? _divertToStartContentInner;
  RuntimeContainer? _startContentRuntimeContainer;
  final ParsedContentList _startContent;
  final ParsedContentList _choiceOnlyContent;
  final ParsedContentList _innerContent;

  @override
  ParsedIdentifier? identifier;

  bool onceOnly;
  bool isInvisibleDefault = false;

  @override
  final int indentationDepth;

  bool hasWeaveStyleInlineBrackets = false;

  //----------------------------
  // GETTERS & SETTERS

  RuntimeChoicePoint get runtimeChoice {
    if (_runtimeChoice == null) {
      throw Exception();
    }

    return _runtimeChoice!;
  }

  @override
  String get name => identifier?.name ?? '';
  @override
  bool get hasValidName => name.isNotEmpty;

  ParsedExpression? get condition => _condition;

  set condition(ParsedExpression? value) {
    _condition = value;
    if (value != null) {
      addContent(value);
    }
  }

  // Required for IWeavePoint interface. Choice's target container. Used
  // by weave to append any extra nested weave content into.
  @override
  RuntimeContainer? get runtimeContainer => _innerContentContainer;

  RuntimeContainer? get innerContentContainer => _innerContentContainer;

  @override
  RuntimeContainer? get containerForCounting => _innerContentContainer;

  // Override runtimePath to point to the Choice's target content (after
  // it's chosen), as opposed to the default implementation which would
  // point to the choice itself (or it's outer container), which is what
  // runtimeObject is.
  @override
  RuntimePath get runtimePath {
    if (_innerContentContainer == null) {
      throw Exception();
    }

    return _innerContentContainer!.path;
  }

  @override
  String get typeName => 'Choice';

  //----------------------------
  // CONSTRUCTORS

  ParsedChoice(
    this._startContent,
    this._choiceOnlyContent,
    this._innerContent, [
    int? indentDepth,
  ]) : indentationDepth = indentDepth ?? 1,
       onceOnly = true,
       super() {
    // default
    addContent(_startContent);

    addContent(_choiceOnlyContent);

    addContent(_innerContent);
  }

  //----------------------------
  // PUBLIC METHODS

  @override
  RuntimeObject? generateRuntimeObject() {
    _outerContainer = RuntimeContainer();

    // Content names for different types of choice:
    //  * start content [choice only content] inner content
    //  * start content   -> divert
    //  * start content
    //  * [choice only content]

    // Hmm, this structure has become slightly insane!
    //
    // [
    //     EvalStart
    //     assign $r = $r1   -- return target = return label 1
    //     BeginString
    //     -> s
    //     [(r1)]            -- return label 1 (after start content)
    //     EndString
    //     BeginString
    //     ... choice only content
    //     EndEval
    //     Condition expression
    //     choice: -> "c-0"
    //     (s) = [
    //         start content
    //         -> r          -- goto return label 1 or 2
    //     ]
    //  ]
    //
    //  in parent's container: (the inner content for the choice)
    //
    //  (c-0) = [
    //      EvalStart
    //      assign $r = $r2   -- return target = return label 2
    //      EndEval
    //      -> s
    //      [(r2)]            -- return label 1 (after start content)
    //      inner content
    //  ]
    //

    _runtimeChoice = RuntimeChoicePoint(onceOnly: onceOnly);
    _runtimeChoice!.isInvisibleDefault = isInvisibleDefault;

    // Check if we have actual content in start/choiceOnly content lists
    final hasStartContent = _startContent.content.isNotEmpty;
    final hasChoiceOnlyContent = _choiceOnlyContent.content.isNotEmpty;

    if (hasStartContent || hasChoiceOnlyContent || condition != null) {
      _outerContainer!.addContentObj(RuntimeControlCommand.evalStart());
    }

    // Start content is put into a named container that's referenced both
    // when displaying the choice initially, and when generating the text
    // when the choice is chosen.
    if (hasStartContent) {
      // Generate start content and return
      //  - We can't use a function since it uses a call stack element, which
      //    would put temporary values out of scope. Instead we manually divert
      //    around.
      //  - $r is a variable divert target contains the return point
      _returnToR1 = RuntimeDivertTargetValue(RuntimePath());
      _outerContainer!.addContentObj(_returnToR1!);

      _outerContainer!.addContentObj(RuntimeVariableAssignment('\$r', true));

      // Mark the start of the choice text generation, so that the runtime
      // knows where to rewind to to extract the content from the output
      // stream.
      _outerContainer!.addContentObj(RuntimeControlCommand.beginString());

      _divertToStartContentOuter = RuntimeDivert();
      _outerContainer!.addContentObj(_divertToStartContentOuter!);

      // Start content itself in a named container
      _startContentRuntimeContainer =
          _startContent.generateRuntimeObject() as RuntimeContainer;
      _startContentRuntimeContainer!.name = 's';

      // Effectively, the "return" statement - return to the point specified by
      // $r
      final varDivert = RuntimeDivert();
      varDivert.variableDivertName = '\$r';
      _startContentRuntimeContainer!.addContentObj(varDivert);

      // Add the container
      _outerContainer!.addToNamedContentOnly(_startContentRuntimeContainer!);

      // This is the label to return to
      _r1Label = RuntimeContainer();
      _r1Label!.name = '\$r1';
      _outerContainer!.addContentObj(_r1Label!);

      _outerContainer!.addContentObj(RuntimeControlCommand.endString());

      _runtimeChoice!.hasStartContent = true;
    }

    // Choice only content - mark the start, then generate it directly into
    // the outer container
    if (hasChoiceOnlyContent) {
      _outerContainer!.addContentObj(RuntimeControlCommand.beginString());

      final choiceOnlyRuntimeContent =
          _choiceOnlyContent.generateRuntimeObject() as RuntimeContainer;
      _outerContainer!.addContentsOfContainer(choiceOnlyRuntimeContent);

      _outerContainer!.addContentObj(RuntimeControlCommand.endString());

      _runtimeChoice!.hasChoiceOnlyContent = true;
    }

    // Generate any condition for this choice
    if (condition != null) {
      condition!.generateIntoContainer(_outerContainer!);
      _runtimeChoice!.hasCondition = true;
    }

    if (hasStartContent || hasChoiceOnlyContent || condition != null) {
      _outerContainer!.addContentObj(RuntimeControlCommand.evalEnd());
    }

    // Add choice itself
    _outerContainer!.addContentObj(_runtimeChoice!);

    // Container that choice points to for when it's chosen
    _innerContentContainer = RuntimeContainer();

    // Repeat start content by diverting to its container
    if (hasStartContent) {
      // Set the return point when jumping back into the start content
      //  - In this case, it's the $r2 point, within the choice content "c".
      _returnToR2 = RuntimeDivertTargetValue(RuntimePath());
      _innerContentContainer!.addContentObj(RuntimeControlCommand.evalStart());
      _innerContentContainer!.addContentObj(_returnToR2!);
      _innerContentContainer!.addContentObj(RuntimeControlCommand.evalEnd());
      _innerContentContainer!.addContentObj(
        RuntimeVariableAssignment('\$r', true),
      );

      // Main divert into start content
      _divertToStartContentInner = RuntimeDivert();
      _innerContentContainer!.addContentObj(_divertToStartContentInner!);

      // Define label to return to
      _r2Label = RuntimeContainer();
      _r2Label!.name = '\$r2';
      _innerContentContainer!.addContentObj(_r2Label!);
    }

    // Choice's own inner content
    final hasInnerContent = _innerContent.content.isNotEmpty;
    if (hasInnerContent) {
      final innerChoiceOnlyContent =
          _innerContent.generateRuntimeObject() as RuntimeContainer;
      _innerContentContainer!.addContentsOfContainer(innerChoiceOnlyContent);
    }

    if (story.countAllVisits) {
      _innerContentContainer!.visitsShouldBeCounted = true;
    }

    _innerContentContainer!.countingAtStartOnly = true;

    return _outerContainer;
  }

  @override
  void resolveReferences(ParsedStory context) {
    // Weave style choice - target own content container
    if (_innerContentContainer != null) {
      runtimeChoice.pathOnChoice = _innerContentContainer!.path;

      if (onceOnly) {
        _innerContentContainer!.visitsShouldBeCounted = true;
      }
    }

    if (_returnToR1 != null) {
      if (_r1Label == null) {
        throw Exception();
      }

      _returnToR1!.targetPath = _r1Label!.path;
    }

    if (_returnToR2 != null) {
      if (_r2Label == null) {
        throw Exception();
      }

      _returnToR2!.targetPath = _r2Label!.path;
    }

    if (_divertToStartContentOuter != null) {
      if (_startContentRuntimeContainer == null) {
        throw Exception();
      }

      _divertToStartContentOuter!.targetPath =
          _startContentRuntimeContainer!.path;
    }

    if (_divertToStartContentInner != null) {
      if (_startContentRuntimeContainer == null) {
        throw Exception();
      }

      _divertToStartContentInner!.targetPath =
          _startContentRuntimeContainer!.path;
    }

    super.resolveReferences(context);

    if (identifier != null && (identifier!.name).isNotEmpty) {
      context.checkForNamingCollisions(
        this,
        identifier!,
        ParsedSymbolType.subFlowAndWeave,
      );
    }
  }

  @override
  String toString() {
    return '* $_startContent[$_choiceOnlyContent]...';
  }
}
