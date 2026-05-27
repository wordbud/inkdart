import 'dart:convert';
import 'dart:math';

import 'choice_point.dart';
import 'container.dart';
import 'choice.dart';
import 'control_command.dart';
import 'debug_metadata.dart';
import 'divert.dart';
import 'error.dart';
import 'i_named_content.dart';
import 'ink_list.dart';
import 'json_serialisation.dart';
import 'native_function_call.dart';
import 'object.dart';
import 'push_pop.dart';
import 'simple_json.dart';
import 'story_exception.dart';
import 'story_state.dart';
import 'tag.dart';
import 'value.dart';
import 'variable_assignment.dart';
import 'variable_reference.dart';
import 'variables_state.dart';
import 'list_definitions_origin.dart';
import 'list_definition.dart';
import 'path.dart';
import 'pointer.dart';
import 'search_result.dart';
import 'profiler.dart';
import 'void.dart';
import '../misc_helpers.dart';

/// A Story is the core class that represents a complete Ink narrative, and
/// manages the evaluation and state of it.
///
/// Typical usage: load a compiled story via [RuntimeStory.fromJson], then
/// alternate between [continue_] (or [continueMaximally]) to read the next
/// line of text and [chooseChoiceIndex] to pick from [currentChoices], until
/// [canContinue] is false and [currentChoices] is empty. Use [variablesState]
/// to read or write globals, [bindExternalFunction] to hook game-code into
/// `EXTERNAL` declarations, and [state] / [toJson] to save and restore
/// progress.
class RuntimeStory extends RuntimeObject {
  //----------------------------
  // CONSTANTS

  /// The current version of the ink story file format.
  static const int inkVersionCurrent = 21;

  // Version numbers are for engine itself and story file, rather
  // than the story state save format
  //  -- old engine, new format: always fail
  //  -- new engine, old format: possibly cope, based on this number
  // When incrementing the version number above, the question you
  // should ask yourself is:
  //  -- Will the engine be able to load an old story file from
  //     before I made these changes to the engine?
  //     If possible, you should support it, though it's not as
  //     critical as loading old save games, since it's an
  //     in-development problem only.

  /// The minimum legacy version of ink that can be loaded by the current
  /// version of the code.
  static const int inkVersionMinimumCompatible = 18;

  //----------------------------
  // INSTANCE VARIABLES

  /// Error handler for all runtime errors in ink - i.e. problems
  /// with the source ink itself that are only discovered when playing
  /// the story.
  /// It's strongly recommended that you assign an error handler to your
  /// story instance to avoid getting exceptions for ink errors.
  InkErrorHandler? onError;

  /// Callback for when ContinueInternal is complete
  void Function()? onDidContinue;

  /// Callback for when a choice is about to be executed
  void Function(RuntimeChoice)? onMakeChoice;

  /// Callback for when a function is about to be evaluated
  void Function(String, List<Object>)? onEvaluateFunction;

  /// Callback for when a function has been evaluated
  /// This is necessary because evaluating a function can cause continuing
  void Function(String, List<Object>, String, Object)?
  onCompleteEvaluateFunction;

  /// Callback for when a path string is chosen
  void Function(String, List<Object>)? onChoosePathString;

  /// Optional hook applied to every string operand before it is
  /// handed to a native function call (e.g. `?`, `!?`, `==`, `+`).
  /// Consumers that route authored text through the runtime in a
  /// placeholder form — e.g. opaque references resolved to the real
  /// string at evaluation time — can use this to substitute the real
  /// value so that operations which inspect the string's bytes
  /// (substring tests, equality, concatenation, etc.) observe the
  /// same semantics they would on the raw text.
  ///
  /// The hook is invoked on the [RuntimeStringValue.value] string
  /// of each parameter that is a string value; non-string
  /// parameters pass through untouched. Returning the input
  /// unchanged is fine when no substitution is needed.
  String Function(String)? stringValueResolver;

  final List<RuntimeContainer> _prevContainers = <RuntimeContainer>[];

  /// An ink file can provide a fallback functions for when when an EXTERNAL has
  /// been left unbound by the client, and the fallback function will be called
  /// instead. Useful when testing a story in playmode, when it's not possible
  /// to write a client-side C# external function, but you don't want it to
  /// fail to run.
  bool allowExternalFunctionFallbacks = false;

  late RuntimeContainer _mainContentContainer;
  RuntimeListDefinitionsOrigin? _listDefinitions;

  Map<String, ExternalFunctionDef> _externals = {};
  final Map<String, List<VariableObserver>> _variableObservers = {};
  bool _hasValidatedExternals = false;

  RuntimeContainer? _temporaryEvaluationContainer;

  late RuntimeStoryState _state;

  bool _asyncContinueActive = false;
  RuntimeStoryState? _stateSnapshotAtLastNewline;
  bool _sawLookaheadUnsafeFunctionAfterNewline = false;

  int _recursiveContinueCount = 0;

  bool _asyncSaving = false;

  RuntimeProfiler? _profiler;

  //----------------------------
  // GETTERS & SETTERS

  /// The list of Choice objects available at the current point in
  /// the Story. This list will be populated as the Story is stepped
  /// through with the Continue() method. Once canContinue becomes
  /// false, this list will be populated, and is usually
  /// (but not always) on the final Continue() step.
  List<RuntimeChoice> get currentChoices {
    // Don't include invisible choices for external usage.
    var choices = <RuntimeChoice>[];
    for (var c in _state.currentChoices) {
      if (!c.isInvisibleDefault) {
        c.index = choices.length;
        choices.add(c);
      }
    }
    return choices;
  }

  /// The latest line of text to be generated from a Continue() call.
  String get currentText {
    _ifAsyncWeCant("call currentText since it's a work in progress");
    return state.currentText;
  }

  /// Gets a list of tags as defined with '#' in source that were seen
  /// during the latest Continue() call.
  List<String> get currentTags {
    _ifAsyncWeCant("call currentTags since it's a work in progress");
    return state.currentTags;
  }

  /// Any errors generated during evaluation of the Story.
  List<String>? get currentErrors {
    return state.currentErrors;
  }

  /// Any warnings generated during evaluation of the Story.
  List<String>? get currentWarnings {
    return state.currentWarnings;
  }

  /// The current flow name if using multi-flow functionality -
  /// see SwitchFlow
  String get currentFlowName => state.currentFlowName;

  /// Is the default flow currently active? By definition, will also
  /// return true if not using multi-flow functionality - see SwitchFlow
  bool get currentFlowIsDefaultFlow => state.currentFlowIsDefaultFlow;

  /// Names of currently alive flows (not including the default flow)
  List<String> get aliveFlowNames => state.aliveFlowNames;

  /// Whether the currentErrors list contains any errors.
  /// THIS MAY BE REMOVED - you should be setting an error handler directly
  /// using Story.onError.
  bool get hasError => state.hasError;

  /// Whether the currentWarnings list contains any warnings.
  bool get hasWarning => state.hasWarning;

  /// The VariablesState object contains all the global variables in the story.
  /// However, note that there's more to the state of a Story than just the
  /// global variables. This is a convenience accessor to the full state object.
  RuntimeVariablesState get variablesState => state.variablesState;

  /// The list definitions parsed from the compiled story, or `null` if
  /// the story doesn't define any `LIST` types.
  RuntimeListDefinitionsOrigin? get listDefinitions => _listDefinitions;

  /// The entire current state of the story including (but not limited to):
  ///
  ///  * Global variables
  ///  * Temporary variables
  ///  * Read/visit and turn counts
  ///  * The callstack and evaluation stacks
  ///  * The current threads
  ///
  RuntimeStoryState get state => _state;

  /// Check whether more content is available if you were to call [continue()]
  /// - i.e. are we mid story rather than at a choice point or at the end.
  /// `true` if it's possible to call [continue()].
  bool get canContinue {
    return state.canContinue;
  }

  /// If ContinueAsync was called (with milliseconds limit > 0) then this
  /// property will return false if the ink evaluation isn't yet finished, and
  /// you need to call it again in order for the Continue to fully complete.
  bool get asyncContinueComplete => !_asyncContinueActive;

  /// Get any global tags associated with the story. These are defined as
  /// hash tags defined at the very top of the story.
  List<String> get globalTags {
    return _tagsAtStartOfFlowContainerWithPathString("");
  }

  /// The [RuntimeDebugMetadata] (source filename, line number) for the
  /// content currently being executed. Falls back to the most recent
  /// available metadata in the callstack or output stream if the
  /// current pointer doesn't carry any.
  RuntimeDebugMetadata? get currentDebugMetadata {
    RuntimeDebugMetadata? dm;

    // Try to get from the current path first
    var pointer = state.currentPointer;
    if (!pointer.isNull) {
      dm = pointer.resolve()?.debugMetadata;
      if (dm != null) {
        return dm;
      }
    }

    // Move up callstack if possible
    for (int i = state.callStack.elements.length - 1; i >= 0; --i) {
      pointer = state.callStack.elements[i].currentPointer;
      if (!pointer.isNull && pointer.resolve() != null) {
        dm = pointer.resolve()?.debugMetadata;
        if (dm != null) {
          return dm;
        }
      }
    }

    // Current/previous path may not be valid if we've just had an error,
    // or if we've simply run out of content.
    // As a last resort, try to grab something from the output stream
    for (int i = state.outputStream.length - 1; i >= 0; --i) {
      var outputObj = state.outputStream[i];
      dm = outputObj.debugMetadata;
      if (dm != null) {
        return dm;
      }
    }

    return null;
  }

  /// The line number in the original Ink source that maps to the
  /// current execution point, or `0` if no metadata is available.
  int get currentLineNumber {
    var dm = currentDebugMetadata;
    if (dm != null) {
      return dm.startLineNumber;
    }
    return 0;
  }

  /// The root content container that the engine is executing. When the
  /// story is temporarily evaluating an expression (via
  /// `evaluateExpression`), returns that container instead.
  RuntimeContainer get mainContentContainer {
    if (_temporaryEvaluationContainer != null) {
      return _temporaryEvaluationContainer!;
    } else {
      return _mainContentContainer;
    }
  }

  //----------------------------
  // CONSTRUCTORS

  /// Warning: When creating a Story using this constructor, you need to
  /// call ResetState on it before use. Intended for compiler use only.
  /// For normal use, use the constructor that takes a json string.
  RuntimeStory(
    RuntimeContainer contentContainer, {
    List<RuntimeListDefinition>? lists,
  }) : _mainContentContainer = contentContainer {
    if (lists != null) {
      _listDefinitions = RuntimeListDefinitionsOrigin(lists);
    }

    _externals = <String, ExternalFunctionDef>{};
  }

  /// Construct a Story object using a JSON string compiled through inklecate.
  RuntimeStory.fromJson(String jsonString) {
    Map<String, dynamic> rootObject = json.decode(jsonString);

    dynamic versionObj = rootObject['inkVersion'];
    if (versionObj == null) {
      throw RuntimeStoryException(
        'ink version number not found. Are you sure it\'s a valid .ink.json '
        'file?',
      );
    }

    int formatFromFile = versionObj as int;
    if (formatFromFile > inkVersionCurrent) {
      throw RuntimeStoryException(
        'Version of ink used to build story was newer than the current '
        'version of the engine',
      );
    } else if (formatFromFile < inkVersionMinimumCompatible) {
      throw RuntimeStoryException(
        'Version of ink used to build story is too old to be loaded by this '
        'version of the engine',
      );
    } else if (formatFromFile != inkVersionCurrent) {
      print(
        'WARNING: Version of ink used to build story doesn\'t match current '
        'version of engine. Non-critical, but recommend synchronising.',
      );
    }

    var rootToken = rootObject['root'];
    if (rootToken == null) {
      throw RuntimeStoryException(
        'Root node for ink not found. Are you sure it\'s a valid .ink.json '
        'file?',
      );
    }

    if (rootObject.containsKey('listDefs')) {
      _listDefinitions = RuntimeJson.jTokenToListDefinitions(
        rootObject['listDefs'],
      );
    }

    _mainContentContainer =
        RuntimeJson.jTokenToRuntimeObject(rootToken) as RuntimeContainer;

    resetState();
  }

  //----------------------------
  // PUBLIC METHODS

  /// Start recording ink profiling information during calls to Continue on
  /// Story.
  /// Return a Profiler instance that you can request a report from when you're
  /// finished.
  RuntimeProfiler startProfiling() {
    _ifAsyncWeCant("start profiling");
    _profiler = RuntimeProfiler();
    return _profiler!;
  }

  /// Stop recording ink profiling information during calls to Continue on
  /// Story.
  /// To generate a report from the profiler, call
  void endProfiling() {
    _profiler = null;
  }

  /// The Story itself in JSON representation.
  ///
  /// Don't confuse this with [RuntimeStoryState.toJson], which is used to save
  /// the player's state in the game.
  String toJson() {
    //return ToJsonOld();
    var writer = RuntimeSimpleJsonWriter();
    _toJson(writer);
    return writer.toString();
  }

  /// The Story itself in JSON representation.
  void toJsonFromStream(Stream<List<int>> stream) {
    var writer = RuntimeSimpleJsonWriter.fromStream(stream);
    _toJson(writer);
  }

  /// Reset the Story back to its initial state as it was when it was
  /// first constructed.
  void resetState() {
    // INK-TODO: Could make this possible
    _ifAsyncWeCant("ResetState");

    _state = RuntimeStoryState(this);
    _state.variablesState.observeVariableChange(_variableStateDidChangeEvent);

    resetGlobals();
  }

  /// Clears the accumulated runtime errors and warnings on [state] so
  /// future calls to [continue_] start with a clean slate.
  void resetErrors() {
    _state.resetErrors();
  }

  /// Unwinds the callstack. Useful to reset the Story's evaluation
  /// without actually changing any meaningful state, for example if
  /// you want to exit a section of story prematurely and tell it to
  /// go elsewhere with a call to ChoosePathString(...).
  /// Doing so without calling ResetCallstack() could cause unexpected
  /// issues if, for example, the Story was in a tunnel already.
  void resetCallstack() {
    _ifAsyncWeCant("ResetCallstack");
    _state.forceEnd();
  }

  /// Re-runs the story's `VAR`/`CONST` declarations to restore globals
  /// to their initial values. Called automatically by [resetState].
  void resetGlobals() {
    if (_mainContentContainer.namedContent.containsKey("global decl")) {
      var originalPointer = state.currentPointer.copy();

      choosePath(
        RuntimePath.fromComponentsString("global decl"),
        incrementingTurnIndex: false,
      );

      // Continue, but without validating external bindings,
      // since we may be doing this reset at initialisation time.
      _continueInternal();

      state.currentPointer = originalPointer;
    }

    state.variablesState.snapshotDefaultGlobals();
  }

  /// Switches story evaluation to a named flow, creating it on first
  /// use. Use this to run parallel narrative threads from the same
  /// compiled story; switch back via [switchToDefaultFlow].
  void switchFlow(String flowName) {
    _ifAsyncWeCant("switch flow");
    if (_asyncSaving) {
      throw Exception(
        "Story is already in background saving mode, can't switch flow to "
        "$flowName",
      );
    }

    state.switchFlowInternal(flowName);
  }

  /// Discards a non-default flow previously created via [switchFlow].
  /// If the named flow is currently active, the engine switches back
  /// to the default flow first.
  void removeFlow(String flowName) {
    state.removeFlowInternal(flowName);
  }

  /// Switches back to the default flow, leaving any non-default flows
  /// intact so they can be resumed with [switchFlow].
  void switchToDefaultFlow() {
    state.switchToDefaultFlowInternal();
  }

  /// Continue the story for one line of content, if possible.
  /// If you're not sure if there's more content available, for example if you
  /// want to check whether you're at a choice point or at the end of the story,
  /// you should call [canContinue] before calling this function.
  /// Returns the line of text content.
  String continue_() {
    continueAsync(0);
    return currentText;
  }

  /// An "asnychronous" version of Continue that only partially evaluates the
  /// ink, with a budget of a certain time limit. It will exit ink evaluation
  /// early if the evaluation isn't complete within the time limit, with the
  /// asyncContinueComplete property being false.
  /// This is useful if ink evaluation takes a long time, and you want to
  /// distribute it over multiple game frames for smoother animation.
  /// If you pass a limit of zero, then it will fully evaluate the ink in the
  /// same way as calling Continue (and in fact, this exactly what Continue
  /// does internally).
  void continueAsync(double millisecsLimitAsync) {
    if (!_hasValidatedExternals) {
      validateExternalBindings();
    }

    _continueInternal(millisecsLimitAsync);
  }

  /// Internal helper used during glue-aware lookahead to classify what
  /// changed between two output-stream snapshots. Public because
  /// shared between [_continueInternal] paths.
  OutputStateChange calculateNewlineOutputStateChange(
    String prevText,
    String currText,
    int prevTagCount,
    int currTagCount,
  ) {
    // Simple case: nothing's changed, and we still have a newline
    // at the end of the current content
    var newlineStillExists =
        currText.length >= prevText.length &&
        prevText.isNotEmpty &&
        currText[prevText.length - 1] == '\n';
    if (prevTagCount == currTagCount &&
        prevText.length == currText.length &&
        newlineStillExists) {
      return OutputStateChange.noChange;
    }

    // Old newline has been removed, it wasn't the end of the line after all
    if (!newlineStillExists) {
      return OutputStateChange.newlineRemoved;
    }

    // Tag added - definitely the start of a new line
    if (currTagCount > prevTagCount) {
      return OutputStateChange.extendedBeyondNewline;
    }

    // There must be new content - check whether it's just whitespace
    for (int i = prevText.length; i < currText.length; i++) {
      var c = currText[i];
      if (c != ' ' && c != '\t') {
        return OutputStateChange.extendedBeyondNewline;
      }
    }

    // There's new text but it's just spaces and tabs, so there's still the
    // potential for glue to kill the newline.
    return OutputStateChange.noChange;
  }

  /// Continue the story until the next choice point or until it runs out of
  /// content. This is as opposed to the Continue() method which only evaluates
  /// one line of output at a time.
  ///
  /// The resulting text evaluated by the ink engine, concatenated together.
  String continueMaximally() {
    _ifAsyncWeCant("ContinueMaximally");

    var sb = StringBuffer();

    while (canContinue) {
      sb.write(continue_());
    }

    return sb.toString();
  }

  /// Resolves a [RuntimePath] against the main content container,
  /// returning a [RuntimeSearchResult] that includes the resolved
  /// object (if any) and whether the match was approximate.
  RuntimeSearchResult contentAtPath(RuntimePath path) {
    return _mainContentContainer.contentAtPath(path);
  }

  /// Looks up a top-level knot or function container by name, or
  /// `null` if no such container exists.
  RuntimeContainer? knotContainerWithName(String name) {
    RuntimeINamedContent? namedContainer =
        _mainContentContainer.namedContent[name];
    if (namedContainer != null) {
      return namedContainer as RuntimeContainer;
    }
    return null;
  }

  /// Resolves a [RuntimePath] to a [RuntimePointer] suitable for
  /// directly setting the current execution position. Surfaces an
  /// engine error if the path can't be resolved.
  RuntimePointer pointerAtPath(RuntimePath path) {
    if (path.length == 0) {
      return RuntimePointer.nullPointer;
    }

    var p = RuntimePointer.nullPointer;

    int pathLengthToUse = path.length;

    RuntimeSearchResult result;
    if (path.lastComponent!.isIndex) {
      pathLengthToUse = path.length - 1;
      result = _mainContentContainer.contentAtPath(
        path,
        partialPathLength: pathLengthToUse,
      );
      p.container = result.container;
      p.index = path.lastComponent!.index;
    } else {
      result = _mainContentContainer.contentAtPath(path);
      p.container = result.container;
      p.index = -1;
    }

    if (result.obj == null ||
        (result.obj == _mainContentContainer && pathLengthToUse > 0)) {
      error(
        "Failed to find content at path '$path', and no approximation of it "
        "was possible.",
      );
    } else if (result.approximate) {
      warning(
        "Failed to find content at path '$path', so it was approximated "
        "to: '${result.obj?.path}'.",
      );
    }

    return p;
  }

  /// Advanced usage!
  /// If you have a large story, and saving state to JSON takes too long for
  /// your framerate, you can temporarily freeze a copy of the state for saving
  /// on a separate thread. Internally, the engine maintains a "diff patch".
  /// When you've finished saving your state, call BackgroundSaveComplete()
  /// and that diff patch will be applied, allowing the story to continue
  /// in its usual mode.
  ///
  /// Returns the state for background thread save.
  RuntimeStoryState copyStateForBackgroundThreadSave() {
    _ifAsyncWeCant("start saving on a background thread");
    if (_asyncSaving) {
      throw Exception(
        "Story is already in background saving mode, can't call "
        "copyStateForBackgroundThreadSave again!",
      );
    }
    var stateToSave = _state;
    _state = _state.copyAndStartPatching(true);
    _asyncSaving = true;
    return stateToSave;
  }

  /// See CopyStateForBackgroundThreadSave. This method releases the
  /// "frozen" save state, applying its patch that it was using internally.
  void backgroundSaveComplete() {
    // CopyStateForBackgroundThreadSave must be called outside
    // of any async ink evaluation, since otherwise you'd be saving
    // during an intermediate state.
    // However, it's possible to *complete* the save in the middle of
    // a glue-lookahead when there's a state stored in
    // _stateSnapshotAtLastNewline.
    // This state will have its own patch that is newer than the save patch.
    // We hold off on the final apply until the glue-lookahead is finished.
    // In that case, the apply is always done, it's just that it may
    // apply the looked-ahead changes OR it may simply apply the changes
    // made during the save process to the old _stateSnapshotAtLastNewline
    // state.
    if (_stateSnapshotAtLastNewline == null) {
      _state.applyAnyPatch();
    }

    _asyncSaving = false;
  }

  /// Change the current position of the story to the given path. From here
  /// you can call Continue() to evaluate the next line.
  ///
  /// The path string is a dot-separated path as used internally by the engine.
  /// These examples should work:
  ///
  ///    myKnot
  ///    myKnot.myStitch
  ///
  /// Note however that this won't necessarily work:
  ///
  ///    myKnot.myStitch.myLabelledChoice
  ///
  /// ...because of the way that content is nested within a weave structure.
  ///
  /// By default this will reset the callstack beforehand, which means that any
  /// tunnels, threads or functions you were in at the time of calling will be
  /// discarded. This is different from the behaviour of ChooseChoiceIndex,
  /// which will always keep the callstack, since the choices are known to
  /// come from the correct state, and known their source thread.
  ///
  /// You have the option of passing false to the resetCallstack parameter if
  /// you don't want this behaviour, and will leave any active threads, tunnels
  /// or function calls in-tact.
  ///
  /// This is potentially dangerous! If you're in the middle of a tunnel,
  /// it'll redirect only the inner-most tunnel, meaning that when you
  /// tunnel-return
  /// using '->->', it'll return to where you were before. This may be what you
  /// want though. However, if you're in the middle of a function,
  /// ChoosePathString will throw an exception.
  ///
  /// [path] A dot-separted path string, as specified above.
  /// [resetCallstack] Whether to reset the callstack first (see summary
  /// description).
  /// [arguments] Optional set of arguments to pass, if path is to a knot that
  /// takes them.
  void choosePathString(
    String path, {
    bool resetCallstack = true,
    List<RuntimeObject> arguments = const [],
  }) {
    _ifAsyncWeCant("call choosePathString right now");
    if (onChoosePathString != null) onChoosePathString!(path, arguments);
    if (resetCallstack) {
      this.resetCallstack();
    } else {
      // ChoosePathString is potentially dangerous since you can call it when
      // the stack is pretty much in any state. Let's catch one of the worst
      // offenders.
      if (state.callStack.currentElement.type == RuntimePushPopType.function) {
        String funcDetail = "";
        var container = state.callStack.currentElement.currentPointer.container;
        if (container != null) {
          funcDetail = "(${container.path.toString()}) ";
        }
        throw Exception(
          "Story was running a function $funcDetail when you called "
          "choosePathString($path) - this is almost certainly not what you "
          "want! Full stack trace: \n${state.callStack.callStackTrace}",
        );
      }
    }

    state.passArgumentsToEvaluationStack(arguments);
    choosePath(RuntimePath.fromComponentsString(path));
  }

  /// Jumps story evaluation to the given [RuntimePath]. Prefer
  /// [choosePathString] for human-readable path syntax, or
  /// [chooseChoiceIndex] for picking from the current choices.
  void choosePath(RuntimePath p, {bool incrementingTurnIndex = true}) {
    state.setChosenPath(p, incrementingTurnIndex);

    // Take a note of newly visited containers for read counts etc
    _visitChangedContainersDueToDivert();
  }

  /// Chooses the Choice from the currentChoices list with the given
  /// index. Internally, this sets the current content path to that
  /// pointed to by the Choice, ready to continue story evaluation.
  void chooseChoiceIndex(int choiceIdx) {
    var choices = currentChoices;
    _storyAssert(
      choiceIdx >= 0 && choiceIdx < choices.length,
      "choice out of range",
    );

    // Replace callstack with the one from the thread at the choosing point,
    // so that we can jump into the right place in the flow.
    // This is important in case the flow was forked by a new thread, which
    // can create multiple leading edges for the story, each of
    // which has its own context.
    final choiceToChoose = choices[choiceIdx];
    if (onMakeChoice != null) {
      onMakeChoice!(choiceToChoose);
    }
    state.callStack.currentThread = choiceToChoose.threadAtGeneration!;

    choosePath(choiceToChoose.targetPath!);
  }

  /// Checks if a function exists.
  ///
  /// Returns true if the function exists, else false.
  ///
  /// [functionName] The name of the function as declared in ink.
  bool hasFunction(String functionName) {
    try {
      return knotContainerWithName(functionName) != null;
    } catch (e) {
      return false;
    }
  }

  /// (NOTE: This behaves more like the inkjs version, than the original C#,
  /// with note below):
  /// EvaluateFunction behaves slightly differently than the C# version.
  /// In C#, you can pass a (second) parameter `out textOutput` to get the
  /// text outputted by the function. This is not possible in js. Instead,
  /// we maintain the regular signature (functionName, args), plus an
  /// optional third parameter returnTextOutput. If set to true, we will
  /// return both the textOutput and the returned value, as an object.
  ///
  /// Evaluates a function defined in ink, and gathers the possibly multi-line
  /// text as generated by the function.
  /// This text output is any text written as normal content within the
  /// function, as opposed to the return value, as returned with `~ return`.
  ///
  /// Returns the return value as returned from the ink function with
  /// `~ return myValue`, or null if nothing is returned.
  ///
  /// [functionName] The name of the function as declared in ink.
  /// [returnTextOutput] Whether to return the text output of the function - if
  /// true will be returned in a Record as the second element, with first
  /// element being the return value.
  /// [arguments] The arguments that the ink function takes, if any. Note that
  /// we don't (can't) do any validation on the number of arguments right now,
  /// so make sure you get it right!
  dynamic evaluateFunction(
    String functionName, {
    List<Object> arguments = const [],
    bool returnTextOutput = false,
  }) {
    if (onEvaluateFunction != null) {
      onEvaluateFunction!(functionName, arguments);
    }
    _ifAsyncWeCant("evaluate a function");

    if (functionName.isEmpty || functionName.trim().isEmpty) {
      throw Exception("Function is empty or white space.");
    }

    // Get the content that we need to run
    var funcContainer = knotContainerWithName(functionName);
    if (funcContainer == null) {
      throw Exception("Function doesn't exist: '$functionName'");
    }

    // Snapshot the output stream
    var outputStreamBefore = List<RuntimeObject>.from(state.outputStream);
    state.resetOutput();

    // State will temporarily replace the callstack in order to evaluate
    state.startFunctionEvaluationFromGame(funcContainer, arguments);

    // Evaluate the function, and collect the string output
    var stringOutput = StringBuffer();
    while (canContinue) {
      stringOutput.write(continue_());
    }
    final textOutput = stringOutput.toString();

    // Restore the output stream in case this was called
    // during main story evaluation.
    state.resetOutput(outputStreamBefore);

    // Finish evaluation, and see whether anything was produced
    final result = state.completeFunctionEvaluationFromGame();
    if (onCompleteEvaluateFunction != null) {
      onCompleteEvaluateFunction!(functionName, arguments, textOutput, result);
    }

    return returnTextOutput ? (result, textOutput) : result;
  }

  /// Evaluates a "hot-compiled" expression container against the
  /// current story state and returns its top-of-stack value, or `null`
  /// if it produced none. Used by REPL-like tooling.
  RuntimeObject? evaluateExpression(RuntimeContainer exprContainer) {
    int startCallStackHeight = state.callStack.elements.length;

    state.callStack.push(RuntimePushPopType.tunnel);

    _temporaryEvaluationContainer = exprContainer;

    state.goToStart();

    int evalStackHeight = state.evaluationStack.length;

    continue_();

    _temporaryEvaluationContainer = null;

    // Should have fallen off the end of the RuntimeContainer, which should
    // have auto-popped, but just in case we didn't for some reason,
    // manually pop to restore the state (including currentPath).
    if (state.callStack.elements.length > startCallStackHeight) {
      state.popCallstack();
    }

    int endStackHeight = state.evaluationStack.length;
    if (endStackHeight > evalStackHeight) {
      return state.popEvaluationStack();
    } else {
      return null;
    }
  }

  /// Try to get a reference to an external function. This was originally
  /// exposed for the Ink-Unity integration plugin so that the inspector can
  /// list them.
  ExternalFunction? tryGetExternalFunction(
    String functionName,
    ExternalFunction? externalFunction,
  ) {
    var funcDef = _externals[functionName];
    if (funcDef != null) {
      return funcDef.function;
    } else {
      return null;
    }
  }

  /// Invokes a bound external function by name with the given number
  /// of arguments popped from the evaluation stack. Falls back to an
  /// ink-defined function of the same name when
  /// [allowExternalFunctionFallbacks] is true and no binding exists.
  /// Engine-internal; consumers should use [bindExternalFunction] and
  /// let the runtime call this for them.
  void callExternalFunction(String? funcName, int numberOfArguments) {
    if (funcName == null) {
      throw Exception("funcName is null");
    }

    var funcDef = _externals[funcName];
    var foundExternal = funcDef != null;

    RuntimeContainer? fallbackFunctionContainer;

    if (foundExternal && !funcDef.lookaheadSafe && state.inStringEvaluation) {
      // 16th Jan 2023: Example ink that was failing:
      //
      //      A line above
      //      ~ temp text = "{theFunc()}"
      //      {text}
      //
      //      === function theFunc()
      //          { external():
      //              Boom
      //          }
      //
      //      EXTERNAL external()
      //
      // What was happening: The external() call would exit out early due to
      // _stateSnapshotAtLastNewline having a value, leaving the evaluation
      // stack without a return value on it. When the if-statement tried to
      // pop a value, the evaluation stack would be empty, and there would be
      // an exception.
      //
      // The snapshot rewinding code is only designed to work when outside of
      // string generation code (there's a check for that in the snapshot
      // rewinding code), hence these things are incompatible, you can't have
      // unsafe functions that cause snapshot rewinding in the middle of string
      // generation.
      //
      error(
        "External function $funcName could not be called because 1) it wasn't "
        "marked as lookaheadSafe when BindExternalFunction was called and 2) "
        "the story is in the middle of string generation, either because "
        "choice text is being generated, or because you have ink "
        "like \"hello {func()}\". You can work around this by generating the "
        "result of your function into a temporary variable before the string "
        "or choice gets generated: ~ temp x = $funcName()",
      );
      return;
    }

    // Should this function break glue? Abort run if we've already seen a
    // newline. Set a bool to tell it to restore the snapshot at the end of
    // this instruction.
    if (foundExternal &&
        !funcDef.lookaheadSafe &&
        _stateSnapshotAtLastNewline != null) {
      _sawLookaheadUnsafeFunctionAfterNewline = true;
      return;
    }

    // Try to use fallback function?
    if (!foundExternal) {
      if (allowExternalFunctionFallbacks) {
        fallbackFunctionContainer = knotContainerWithName(funcName);
        _storyAssert(
          fallbackFunctionContainer != null,
          "Trying to call EXTERNAL function '$funcName' which has not been "
          "bound, and fallback ink function could not be found.",
        );

        // Divert direct into fallback function and we're done
        state.callStack.push(
          RuntimePushPopType.function,
          outputStreamLengthWithPushed: state.outputStream.length,
        );
        state.divertedPointer = RuntimePointer.startOf(
          fallbackFunctionContainer,
        );
        return;
      } else {
        _storyAssert(
          false,
          "Trying to call EXTERNAL function '$funcName' which has not been "
          "bound (and ink fallbacks disabled).",
        );
      }
    }

    // Pop arguments
    var arguments = <dynamic>[];
    for (var i = 0; i < numberOfArguments; ++i) {
      var poppedObj = state.popEvaluationStack() as RuntimeValue;
      var valueObj = poppedObj.valueObject;
      arguments.add(valueObj);
    }

    // Reverse arguments from the order they were popped,
    // so they're the right way round again.
    arguments = arguments.reversed.toList();

    // Run the function!
    var funcResult = funcDef!.function(arguments);

    // Convert return value (if any) to the a type that the ink engine can use
    RuntimeObject? returnObj;
    if (funcResult != null) {
      returnObj = RuntimeAbstractValue.create(funcResult);
      _storyAssert(
        returnObj != null,
        "Could not create ink value from returned object of type "
        "${funcResult.runtimeType}",
      );
    } else {
      returnObj = RuntimeVoid();
    }

    state.pushEvaluationStack(returnObj);
  }

  /// Most general form of function binding that returns an object
  /// and takes an array of object parameters.
  /// The only way to bind a function with more than 3 arguments.
  ///
  /// [funcName] EXTERNAL ink function name to bind to.
  /// [func] The C# function to bind.
  /// [lookaheadSafe] The ink engine often evaluates further
  /// than you might expect beyond the current line just in case it sees
  /// glue that will cause the two lines to become one. In this case it's
  /// possible that a function can appear to be called twice instead of
  /// just once, and earlier than you expect. If it's safe for your
  /// function to be called in this way (since the result and side effect
  /// of the function will not change), then you can pass 'true'.
  /// Usually, you want to pass 'false', especially if you want some action
  /// to be performed in game code when this function is called.
  void bindExternalFunctionGeneral(
    String funcName,
    ExternalFunction func, {
    bool lookaheadSafe = true,
  }) {
    _ifAsyncWeCant("bind an external function");
    _storyAssert(
      !_externals.containsKey(funcName),
      "Function '$funcName' has already been bound.",
    );
    _externals[funcName] = ExternalFunctionDef(func, lookaheadSafe);
  }

  /// Reserved hook for coercing an externally-supplied argument into
  /// the type [T] expected by ink. Currently a no-op pass-through —
  /// the Dart port relies on dynamic typing and does not perform
  /// numeric/list coercion the way the C# version does.
  dynamic tryCoerce<T>(dynamic value) {
    // As in the typescript version, we're not doing the type coercion in this
    // implementation. Can add this later if there's a need for it and there
    // is a clean way to do it in Dart.
    return value;
  }

  // Convenience overloads for standard functions and actions of various arities
  // Is there a better way of doing this?!

  /// Bind a C# function to an ink EXTERNAL function declaration.
  ///
  /// [funcName] EXTERNAL ink function name to bind to.
  /// [func] The C# function to bind.
  /// [lookaheadSafe] The ink engine often evaluates further
  /// than you might expect beyond the current line just in case it sees
  /// glue that will cause the two lines to become one. In this case it's
  /// possible that a function can appear to be called twice instead of
  /// just once, and earlier than you expect. If it's safe for your
  /// function to be called in this way (since the result and side effect
  /// of the function will not change), then you can pass 'true'.
  /// Usually, you want to pass 'false', especially if you want some action
  /// to be performed in game code when this function is called.
  void bindExternalFunction(
    String funcName,
    ExternalFunction? func, {
    bool lookaheadSafe = false,
  }) {
    _storyAssert(func != null, "Can't bind a null function");

    bindExternalFunctionGeneral(funcName, (List<dynamic> args) {
      var coercedArgs = args.map((a) => tryCoerce(a)).toList();
      return func!(coercedArgs);
    }, lookaheadSafe: lookaheadSafe);
  }

  /// Remove a binding for a named EXTERNAL ink function.
  void unbindExternalFunction(String funcName) {
    _ifAsyncWeCant("unbind an external a function");
    _storyAssert(
      _externals.containsKey(funcName),
      "Function '$funcName' has not been bound.",
    );
    _externals.remove(funcName);
  }

  /// Check that all EXTERNAL ink functions have a valid bound C# function.
  /// Note that this is automatically called on the first call to Continue().
  void validateExternalBindings() {
    final missingExternals = <String>{};

    _validateExternalBindings2(_mainContentContainer, missingExternals);
    _hasValidatedExternals = true;

    // No problem! Validation complete
    if (missingExternals.isEmpty) {
      _hasValidatedExternals = true;
    }
    // Error for all missing externals
    else {
      final message =
          "ERROR: Missing function binding for "
          "external${missingExternals.length > 1 ? 's' : ''}: "
          "'${missingExternals.join("', '")}' "
          "${allowExternalFunctionFallbacks ? ", and no fallback ink function "
                    "found." : " (ink fallbacks disabled)"}";

      error(message);
    }
  }

  /// When the named global variable changes it's value, the observer will be
  /// called to notify it of the change. Note that if the value changes multiple
  /// times within the ink, the observer will only be called once, at the end
  /// of the ink's evaluation. If, during the evaluation, it changes and then
  /// changes back again to its original value, it will still be called.
  /// Note that the observer will also be fired if the value of the variable
  /// is changed externally to the ink, by directly setting a value in
  /// story.variablesState.
  ///
  /// [variableName] The name of the global variable to observe.
  /// [observer] A delegate function to call when the variable changes.
  void observeVariable(String variableName, VariableObserver observer) {
    _ifAsyncWeCant("observe a new variable");

    if (!state.variablesState.globalVariableExistsWithName(variableName)) {
      throw Exception(
        "Cannot observe variable '$variableName' because it wasn't declared "
        "in the ink story.",
      );
    }

    if (_variableObservers.containsKey(variableName)) {
      _variableObservers[variableName]!.add(observer);
    } else {
      _variableObservers[variableName] = [observer];
    }
  }

  /// Convenience function to allow multiple variables to be observed with the
  /// same observer delegate function. See the singular ObserveVariable for
  /// details.
  /// The observer will get one call for every variable that has changed.
  ///
  /// [variableNames] The set of variables to observe.
  /// [observer] The delegate function to call when any of the named variables
  /// change.
  void observeVariables(List<String> variableNames, VariableObserver observer) {
    for (var varName in variableNames) {
      observeVariable(varName, observer);
    }
  }

  /// Removes the variable observer, to stop getting variable change
  /// notifications. If you pass a specific variable name, it will stop
  /// observing that particular one. If you pass null (or leave it blank, since
  /// it's optional), then the observer will be removed from all variables that
  /// it's subscribed to. If you pass in a specific variable name and null for
  /// the the observer, all observers for that variable will be removed.
  ///
  /// [observer] (Optional) The observer to stop observing.
  /// [specificVariableName] (Optional) Specific variable name to stop
  /// observing.
  void removeVariableObserver([
    VariableObserver? observer,
    String? specificVariableName,
  ]) {
    _ifAsyncWeCant("remove a variable observer");

    // Remove observer for this specific variable
    if (specificVariableName != null) {
      if (_variableObservers.containsKey(specificVariableName)) {
        if (observer != null) {
          _variableObservers[specificVariableName]!.remove(observer);
          if (_variableObservers[specificVariableName]!.isEmpty) {
            _variableObservers.remove(specificVariableName);
          }
        } else {
          _variableObservers.remove(specificVariableName);
        }
      }
    }
    // Remove observer for all variables
    else if (observer != null) {
      var keys = _variableObservers.keys.toList();
      for (var varName in keys) {
        _variableObservers[varName]!.remove(observer);
        if (_variableObservers[varName]!.isEmpty) {
          _variableObservers.remove(varName);
        }
      }
    }
  }

  /// Gets any tags associated with a particular knot or knot.stitch.
  /// These are defined as hash tags defined at the very top of a
  /// knot or stitch.
  ///
  /// [path] The path of the knot or stitch, in the form "knot" or
  /// "knot.stitch".
  List<String> tagsForContentAtPath(String path) {
    return _tagsAtStartOfFlowContainerWithPathString(path);
  }

  /// Useful when debugging a (very short) story, to visualise the state of the
  /// story. Add this call as a watch and open the extended text. A left-arrow
  /// mark will denote the current point of the story.
  /// It's only recommended that this is used on very short debug stories,
  /// since it can end up generate a large quantity of text otherwise.
  String buildStringOfHierarchy() {
    var sb = StringBuffer();

    mainContentContainer.buildStringOfHierarchy(
      sb,
      0,
      state.currentPointer.resolve(),
    );

    return sb.toString();
  }

  /// Like [buildStringOfHierarchy], but rooted at an arbitrary
  /// [container] rather than the whole story. Useful for debugging a
  /// specific knot or stitch.
  String buildStringOfContainer(RuntimeContainer container) {
    var sb = StringBuffer();

    container.buildStringOfHierarchy(sb, 0, state.currentPointer.resolve());

    return sb.toString();
  }

  /// Raises a runtime error from inside an external function or other
  /// callback. The thrown [RuntimeStoryException] is caught by the
  /// engine, added to [currentErrors], and aborts the current flow.
  /// Set [useEndLineNumber] when the error logically belongs at the
  /// end of the originating source span rather than its start.
  void error(String message, {bool useEndLineNumber = false}) {
    var e = RuntimeStoryException(message);
    e.useEndLineNumber = useEndLineNumber;
    throw e;
  }

  /// Records a non-fatal warning against the current story state.
  /// Surfaces via [currentWarnings] and [hasWarning].
  void warning(String message) {
    _addError(message, isWarning: true);
  }

  //----------------------------
  // PRIVATE METHODS

  void _toJson(RuntimeSimpleJsonWriter writer) {
    writer.writeObjectStart();

    writer.writePropertyInt("inkVersion", inkVersionCurrent);

    // Main container content
    writer.writeProperty(
      "root",
      (w) => RuntimeJson.writeRuntimeContainer(w, _mainContentContainer),
    );

    // List definitions
    if (_listDefinitions != null) {
      writer.writePropertyStart("listDefs");
      writer.writeObjectStart();

      for (var def in _listDefinitions!.lists) {
        writer.writePropertyStart(def.name);
        writer.writeObjectStart();

        for (var itemToVal in def.items.entries) {
          var item = itemToVal.key;
          var val = itemToVal.value;
          writer.writePropertyInt(item.itemName!, val);
        }

        writer.writeObjectEnd();
        writer.writePropertyEnd();
      }

      writer.writeObjectEnd();
      writer.writePropertyEnd();
    }

    writer.writeObjectEnd();
  }

  void _continueInternal([double millisecsLimitAsync = 0]) {
    if (_profiler != null) {
      _profiler!.preContinue();
    }

    var isAsyncTimeLimited = millisecsLimitAsync > 0;

    _recursiveContinueCount++;

    // Doing either:
    //  - full run through non-async (so not active and don't want to be)
    //  - Starting async run-through
    if (!_asyncContinueActive) {
      _asyncContinueActive = isAsyncTimeLimited;

      if (!canContinue) {
        throw Exception(
          "Can't continue - should check canContinue before calling Continue",
        );
      }

      _state.didSafeExit = false;
      _state.resetOutput();

      // It's possible for ink to call game to call ink to call game etc
      // In this case, we only want to batch observe variable changes
      // for the outermost call.
      if (_recursiveContinueCount == 1) {
        _state.variablesState.startVariableObservation();
      }
    }
    // Async was previously active, but now we want to finish synchronously
    else if (_asyncContinueActive && !isAsyncTimeLimited) {
      _asyncContinueActive = false;
    }

    // Start timing
    var durationStopwatch = Stopwatch();
    durationStopwatch.start();

    bool outputStreamEndsInNewline = false;
    _sawLookaheadUnsafeFunctionAfterNewline = false;
    do {
      try {
        outputStreamEndsInNewline = _continueSingleStep();
      } on RuntimeStoryException catch (e) {
        _addError(e.message, useEndLineNumber: e.useEndLineNumber);
        break;
      }

      if (outputStreamEndsInNewline) {
        break;
      }

      // Run out of async time?
      if (_asyncContinueActive &&
          durationStopwatch.elapsedMilliseconds > millisecsLimitAsync) {
        break;
      }
    } while (canContinue);

    durationStopwatch.stop();

    Map<String, RuntimeObject>? changedVariablesToObserve;

    // 4 outcomes:
    //  - got newline (so finished this line of text)
    //  - can't continue (e.g. choices or ending)
    //  - ran out of time during evaluation
    //  - error
    //
    // Successfully finished evaluation in time (or in error)
    if (outputStreamEndsInNewline || !canContinue) {
      // Need to rewind, due to evaluating further than we should?
      if (_stateSnapshotAtLastNewline != null) {
        _restoreStateSnapshot();
      }

      // Finished a section of content / reached a choice point?
      if (!canContinue) {
        if (state.callStack.canPopThread) {
          _addError(
            "Thread available to pop, threads should always be flat by the "
            "end of evaluation?",
          );
        }

        if (state.generatedChoices.isEmpty &&
            !state.didSafeExit &&
            _temporaryEvaluationContainer == null) {
          if (state.callStack.canPopType(RuntimePushPopType.tunnel)) {
            _addError(
              "unexpectedly reached end of content. Do you need a '->->' to "
              "return from a tunnel?",
            );
          } else if (state.callStack.canPopType(RuntimePushPopType.function)) {
            _addError(
              "unexpectedly reached end of content. Do you need a '~ return'?",
            );
          } else if (!state.callStack.canPop) {
            _addError(
              "ran out of content. Do you need a '-> DONE' or '-> END'?",
            );
          } else {
            _addError(
              "unexpectedly reached end of content for unknown reason. "
              "Please debug compiler!",
            );
          }
        }
      }

      state.didSafeExit = false;
      _sawLookaheadUnsafeFunctionAfterNewline = false;

      if (_recursiveContinueCount == 1) {
        changedVariablesToObserve = _state.variablesState
            .completeVariableObservation();
      }

      _asyncContinueActive = false;
      if (onDidContinue != null) onDidContinue!();
    }

    _recursiveContinueCount--;

    if (_profiler != null) {
      _profiler!.postContinue();
    }

    // Report any errors that occured during evaluation.
    // This may either have been StoryExceptions that were thrown
    // and caught during evaluation, or directly added with AddError.
    if (state.hasError || state.hasWarning) {
      if (onError != null) {
        if (state.hasError) {
          for (var err in state.currentErrors ?? <String>[]) {
            onError!(err, InkErrorType.error);
          }
        }
        if (state.hasWarning) {
          for (var err in state.currentWarnings ?? <String>[]) {
            onError!(err, InkErrorType.warning);
          }
        }
        resetErrors();
      }
      // Throw an exception since there's no error handler
      else {
        var sb = StringBuffer();
        sb.write("Ink had ");
        if (state.hasError) {
          sb.write(state.currentErrors?.length);
          sb.write(state.currentErrors?.length == 1 ? " error" : " errors");
          if (state.hasWarning) sb.write(" and ");
        }
        if (state.hasWarning) {
          sb.write(state.currentWarnings?.length);
          sb.write(
            state.currentWarnings?.length == 1 ? " warning" : " warnings",
          );
        }
        sb.write(
          ". It is strongly suggested that you assign an error handler to "
          "story.onError. The first issue was: ",
        );
        sb.write(
          state.hasError ? state.currentErrors![0] : state.currentWarnings?[0],
        );

        // If you get this exception, please assign an error handler to your
        // story.
        // If you're using Unity, you can do something like this when you create
        // your story:
        //
        // var story = new Ink.Runtime.Story(jsonTxt);
        // story.onError = (errorMessage, errorType) => {
        //     if( errorType == ErrorType.Warning )
        //         Debug.LogWarning(errorMessage);
        //     else
        //         Debug.LogError(errorMessage);
        // };
        //
        //
        throw RuntimeStoryException(sb.toString());
      }
    }

    // Send out variable observation events at the last second, since it might
    // trigger new ink to be run
    if (changedVariablesToObserve != null &&
        changedVariablesToObserve.isNotEmpty) {
      _state.variablesState.notifyObservers(changedVariablesToObserve);
    }
  }

  bool _continueSingleStep() {
    if (_profiler != null) {
      _profiler!.preStep();
    }

    // Run main step function (walks through content)
    _step();

    if (_profiler != null) {
      _profiler!.postStep();
    }

    // Run out of content and we have a default invisible choice that we can
    // follow?
    if (!canContinue && !state.callStack.elementIsEvaluateFromGame) {
      _tryFollowDefaultInvisibleChoice();
    }

    if (_profiler != null) {
      _profiler!.preSnapshot();
    }

    // Don't save/rewind during string evaluation, which is e.g. used for
    // choices
    if (!state.inStringEvaluation) {
      // We previously found a newline, but were we just double checking that
      // it wouldn't immediately be removed by glue?
      if (_stateSnapshotAtLastNewline != null) {
        // Has proper text or a tag been added? Then we know that the newline
        // that was previously added is definitely the end of the line.
        var change = calculateNewlineOutputStateChange(
          _stateSnapshotAtLastNewline!.currentText,
          state.currentText,
          _stateSnapshotAtLastNewline!.currentTags.length,
          state.currentTags.length,
        );

        // The last time we saw a newline, it was definitely the end of the
        // line, so we want to rewind to that point.
        if (change == OutputStateChange.extendedBeyondNewline ||
            _sawLookaheadUnsafeFunctionAfterNewline) {
          _restoreStateSnapshot();

          // Hit a newline for sure, we're done
          return true;
        }
        // Newline that previously existed is no longer valid - e.g.
        // glue was encounted that caused it to be removed.
        else if (change == OutputStateChange.newlineRemoved) {
          _discardSnapshot();
        }
      }

      // Current content ends in a newline - approaching end of our evaluation
      if (state.outputStreamEndsInNewline) {
        // If we can continue evaluation for a bit:
        // Create a snapshot in case we need to rewind.
        // We're going to continue stepping in case we see glue or some
        // non-text content such as choices.
        if (canContinue) {
          // Don't bother to record the state beyond the current newline.
          // e.g.:
          // Hello world\n            // record state at the end of here
          // ~ complexCalculation()   // don't actually need this unless it
          // generates text
          if (_stateSnapshotAtLastNewline == null) {
            _stateSnapshot();
          }
        }
        // Can't continue, so we're about to exit - make sure we
        // don't have an old state hanging around.
        else {
          _discardSnapshot();
        }
      }
    }

    if (_profiler != null) {
      _profiler!.postSnapshot();
    }

    // outputStreamEndsInNewline = false
    return false;
  }

  /// Maximum snapshot stack:
  ///  - stateSnapshotDuringSave -- not retained, but returned to game code
  ///  - _stateSnapshotAtLastNewline (has older patch)
  ///  - _state (current, being patched)
  void _stateSnapshot() {
    _stateSnapshotAtLastNewline = _state;
    _state = _state.copyAndStartPatching(false);
  }

  void _restoreStateSnapshot() {
    // Patched state had temporarily hijacked our
    // VariablesState and set its own callstack on it,
    // so we need to restore that.
    // If we're in the middle of saving, we may also
    // need to give the VariablesState the old patch.
    _stateSnapshotAtLastNewline!.restoreAfterPatch();

    _state = _stateSnapshotAtLastNewline!;
    _stateSnapshotAtLastNewline = null;

    // If save completed while the above snapshot was
    // active, we need to apply any changes made since
    // the save was started but before the snapshot was made.
    if (!_asyncSaving) {
      _state.applyAnyPatch();
    }
  }

  void _discardSnapshot() {
    // Normally we want to integrate the patch
    // into the main global/counts dictionaries.
    // However, if we're in the middle of async
    // saving, we simply stay in a "patching" state,
    // albeit with the newer cloned patch.
    if (!_asyncSaving) {
      _state.applyAnyPatch();
    }

    // No longer need the snapshot.
    _stateSnapshotAtLastNewline = null;
  }

  void _step() {
    bool shouldAddToStream = true;

    // Get current content
    var pointer = state.currentPointer.copy();
    if (pointer.isNull) {
      return;
    }

    // Step directly to the first element of content in a container
    // (if necessary)
    RuntimeContainer? containerToEnter = castOrNull<RuntimeContainer>(
      pointer.resolve(),
    );
    while (containerToEnter != null) {
      // Mark container as being entered
      _visitContainer(containerToEnter, true);

      // No content? the most we can do is step past it
      if (containerToEnter.content.isEmpty) {
        break;
      }

      pointer = RuntimePointer.startOf(containerToEnter);
      containerToEnter = castOrNull<RuntimeContainer>(pointer.resolve());
    }
    state.currentPointer = pointer.copy();

    if (_profiler != null) {
      _profiler!.step(state.callStack);
    }

    // Is the current content object:
    //  - Normal content
    //  - Or a logic/flow statement - if so, do it
    // Stop flow if we hit a stack pop when we're unable to pop
    // (e.g. return/done statement in knot
    // that was diverted to rather than called as a function)
    var currentContentObj = pointer.resolve();
    bool isLogicOrFlowControl = _performLogicAndFlowControl(currentContentObj);

    // Has flow been forced to end by flow control above?
    if (state.currentPointer.isNull) {
      return;
    }

    if (isLogicOrFlowControl) {
      shouldAddToStream = false;
    }

    // Choice with condition?
    var choicePoint = castOrNull<RuntimeChoicePoint>(currentContentObj);
    if (choicePoint != null) {
      var choice = _processChoice(choicePoint);
      if (choice != null) {
        state.generatedChoices.add(choice);
      }

      currentContentObj = null;
      shouldAddToStream = false;
    }

    // If the container has no content, then it will be
    // the "content" itself, but we skip over it.
    if (currentContentObj is RuntimeContainer) {
      shouldAddToStream = false;
    }

    // Content to add to evaluation stack or the output stream
    if (shouldAddToStream) {
      // If we're pushing a variable pointer onto the evaluation stack, ensure
      // that it's specific to our current (possibly temporary) context index.
      // And make a copy of the pointer so that we're not editing the original
      // runtime object.
      var varPointer = castOrNull<RuntimeVariablePointerValue>(
        currentContentObj,
      );
      if (varPointer != null && varPointer.contextIndex == -1) {
        // Create new object so we're not overwriting the story's own data
        var contextIdx = state.callStack.contextForVariableNamed(
          varPointer.variableName,
        );
        currentContentObj = RuntimeVariablePointerValue(
          varPointer.variableName,
          contextIdx,
        );
      }

      // Expression evaluation content
      if (state.inExpressionEvaluation) {
        state.pushEvaluationStack(currentContentObj);
      }
      // Output stream content (i.e. not expression evaluation)
      else {
        state.pushToOutputStream(currentContentObj);
      }
    }

    // Increment the content pointer, following diverts if necessary
    _nextContent();

    // Starting a thread should be done after the increment to the content
    // pointer, so that when returning from the thread, it returns to the
    // content after this instruction.
    var controlCmd = castOrNull<RuntimeControlCommand>(currentContentObj);
    if (controlCmd != null &&
        controlCmd.commandType == RuntimeControlCommandType.startThread) {
      state.callStack.pushThread();
    }
  }

  // Mark a container as having been visited
  void _visitContainer(RuntimeContainer container, bool atStart) {
    if (!container.countingAtStartOnly || atStart) {
      if (container.visitsShouldBeCounted) {
        state.incrementVisitCountForContainer(container);
      }

      if (container.turnIndexShouldBeCounted) {
        state.recordTurnIndexVisitToContainer(container);
      }
    }
  }

  void _visitChangedContainersDueToDivert() {
    var previousPointer = state.previousPointer.copy();
    var pointer = state.currentPointer.copy();

    // Unless we're pointing *directly* at a piece of content, we don't do
    // counting here. Otherwise, the main stepping function will do the
    // counting.
    if (pointer.isNull || pointer.index == -1) {
      return;
    }

    // First, find the previously open set of containers
    _prevContainers.clear();
    if (!previousPointer.isNull) {
      RuntimeContainer? prevAncestor =
          castOrNull<RuntimeContainer>(previousPointer.resolve()) ??
          previousPointer.container;
      while (prevAncestor != null) {
        _prevContainers.add(prevAncestor);
        prevAncestor = castOrNull<RuntimeContainer>(prevAncestor.parent);
      }
    }

    // If the new object is a container itself, it will be visited
    // automatically at the next actual
    // content step. However, we need to walk up the new ancestry to see if
    // there are more new containers
    RuntimeObject? currentChildOfContainer = pointer.resolve();

    // Invalid pointer? May happen if attemptingto
    if (currentChildOfContainer == null) return;

    RuntimeContainer? currentContainerAncestor = castOrNull<RuntimeContainer>(
      currentChildOfContainer.parent,
    );

    bool allChildrenEnteredAtStart = true;
    while (currentContainerAncestor != null &&
        (!_prevContainers.contains(currentContainerAncestor) ||
            currentContainerAncestor.countingAtStartOnly)) {
      // Check whether this ancestor container is being entered at the start,
      // by checking whether the child object is the first.
      bool enteringAtStart =
          currentContainerAncestor.content.isNotEmpty &&
          currentChildOfContainer == currentContainerAncestor.content[0] &&
          allChildrenEnteredAtStart;

      // Don't count it as entering at start if we're entering random
      // somewhere within a container B that happens to be nested at index 0 of
      // container A. It only counts if we're diverting directly to the first
      // leaf node.
      if (!enteringAtStart) {
        allChildrenEnteredAtStart = false;
      }

      // Mark a visit to this container
      _visitContainer(currentContainerAncestor, enteringAtStart);

      currentChildOfContainer = currentContainerAncestor;
      currentContainerAncestor = castOrNull<RuntimeContainer>(
        currentContainerAncestor.parent,
      );
    }
  }

  String _popChoiceStringAndTags(List<String> tags) {
    var choiceOnlyStrVal = state.popEvaluationStack() as RuntimeStringValue;

    while (state.evaluationStack.isNotEmpty &&
        state.peekEvaluationStack() is RuntimeTag) {
      var tag = state.popEvaluationStack() as RuntimeTag;
      tags.add(tag.text); // add to end, will be reversed later
    }

    return choiceOnlyStrVal.value;
  }

  RuntimeChoice? _processChoice(RuntimeChoicePoint choicePoint) {
    bool showChoice = true;

    // Don't create choice if choice point doesn't pass conditional
    if (choicePoint.hasCondition) {
      var conditionValue = state.popEvaluationStack();
      if (!_isTruthy(conditionValue)) {
        showChoice = false;
      }
    }

    String startText = "";
    String choiceOnlyText = "";
    List<String> tags = <String>[];

    if (choicePoint.hasChoiceOnlyContent) {
      choiceOnlyText = _popChoiceStringAndTags(tags);
    }

    if (choicePoint.hasStartContent) {
      startText = _popChoiceStringAndTags(tags);
    }

    // Don't create choice if player has already read this content
    if (choicePoint.onceOnly) {
      var visitCount = state.visitCountForContainer(choicePoint.choiceTarget);
      if (visitCount > 0) {
        showChoice = false;
      }
    }

    // We go through the full process of creating the choice above so
    // that we consume the content for it, since otherwise it'll
    // be shown on the output stream.
    if (!showChoice) {
      return null;
    }

    var choice = RuntimeChoice();
    choice.targetPath = choicePoint.pathOnChoice;
    choice.sourcePath = choicePoint.path.toString();
    choice.isInvisibleDefault = choicePoint.isInvisibleDefault;
    choice.tags = tags.isEmpty ? null : tags.reversed.toList();

    // We need to capture the state of the callstack at the point where
    // the choice was generated, since after the generation of this choice
    // we may go on to pop out from a tunnel (possible if the choice was
    // wrapped in a conditional), or we may pop out from a thread,
    // at which point that thread is discarded.
    // Fork clones the thread, gives it a new ID, but without affecting
    // the thread stack itself.
    choice.threadAtGeneration = state.callStack.forkThread();

    // Set final text for the choice
    choice.text = (startText + choiceOnlyText).trim();

    return choice;
  }

  // Does the expression result represented by this object evaluate to true?
  // e.g. is it a Number that's not equal to 1?
  bool _isTruthy(RuntimeObject obj) {
    bool truthy = false;
    if (obj is RuntimeValue) {
      if (obj is RuntimeDivertTargetValue) {
        error(
          "Shouldn't use a divert target (to ${obj.targetPath}) as a "
          "conditional value. Did you intend a function call 'likeThis()' or a "
          "read count check 'likeThis'? (no arrows)",
        );
        return false;
      }

      return obj.isTruthy;
    }
    return truthy;
  }

  /// Checks whether contentObj is a control or flow object rather than a piece
  /// of content, and performs the required command if necessary.
  ///
  /// Returns true if object was logic or flow control, false if it's normal
  /// content.
  bool _performLogicAndFlowControl(RuntimeObject? contentObj) {
    if (contentObj == null) {
      return false;
    }

    // Divert
    if (contentObj is RuntimeDivert) {
      RuntimeDivert currentDivert = contentObj;

      if (currentDivert.isConditional) {
        var conditionValue = state.popEvaluationStack();

        // False conditional? Cancel divert
        if (!_isTruthy(conditionValue)) {
          return true;
        }
      }

      if (currentDivert.hasVariableTarget) {
        var varName = currentDivert.variableDivertName;
        var varContents = state.variablesState.getVariableWithName(varName);

        if (varContents == null) {
          error(
            "Tried to divert using a target from a variable that could not "
            "be found ($varName)",
          );
        } else if (varContents is! RuntimeDivertTargetValue) {
          var intContent = castOrNull<RuntimeIntValue>(varContents);
          String errorMessage =
              "Tried to divert to a target from a variable, but the variable "
              "($varName) didn't contain a divert target, it ";

          if (intContent != null && intContent.value == 0) {
            errorMessage += "was empty/null (the value 0).";
          } else {
            errorMessage += "contained '$varContents'.";
          }

          error(errorMessage);
        }

        var target = varContents as RuntimeDivertTargetValue;
        state.divertedPointer = pointerAtPath(target.targetPath);
      } else if (currentDivert.isExternal) {
        callExternalFunction(
          currentDivert.targetPathString,
          currentDivert.externalArgs,
        );
        return true;
      } else {
        state.divertedPointer = currentDivert.targetPointer.copy();
      }

      if (currentDivert.pushesToStack) {
        state.callStack.push(
          currentDivert.stackPushType,
          outputStreamLengthWithPushed: state.outputStream.length,
        );
      }

      if (state.divertedPointer.isNull && !currentDivert.isExternal) {
        // Human readable name available - runtime divert is part of a
        // hard-written divert that to missing content
        if (currentDivert.debugMetadata?.sourceName != null) {
          error(
            "Divert target doesn't exist: "
            "${currentDivert.debugMetadata!.sourceName}",
          );
        } else {
          error("Divert resolution failed: $currentDivert");
        }
      }

      return true;
    }
    // Start/end an expression evaluation? Or print out the result?
    else if (contentObj is RuntimeControlCommand) {
      var evalCommand = contentObj;

      switch (evalCommand.commandType) {
        case RuntimeControlCommandType.evalStart:
          _storyAssert(
            state.inExpressionEvaluation == false,
            "Already in expression evaluation?",
          );
          state.inExpressionEvaluation = true;
          break;

        case RuntimeControlCommandType.evalEnd:
          _storyAssert(
            state.inExpressionEvaluation == true,
            "Not in expression evaluation mode",
          );
          state.inExpressionEvaluation = false;
          break;

        case RuntimeControlCommandType.evalOutput:
          // If the expression turned out to be empty, there may not be
          // anything on the stack
          if (state.evaluationStack.isNotEmpty) {
            var output = state.popEvaluationStack();

            // Functions may evaluate to RuntimeVoid, in which case we skip
            // output
            if (output is! RuntimeVoid) {
              // INK-TODO: Should we really always blanket convert to string?
              // It would be okay to have numbers in the output stream the
              // only problem is when exporting text for viewing, it skips over
              // numbers etc.
              var text = RuntimeStringValue(output.toString());
              state.pushToOutputStream(text);
            }
          }
          break;

        case RuntimeControlCommandType.noOp:
          break;

        case RuntimeControlCommandType.duplicate:
          state.pushEvaluationStack(state.peekEvaluationStack());
          break;

        case RuntimeControlCommandType.popEvaluatedValue:
          state.popEvaluationStack();
          break;

        case RuntimeControlCommandType.popFunction:
        case RuntimeControlCommandType.popTunnel:
          var popType =
              evalCommand.commandType == RuntimeControlCommandType.popFunction
              ? RuntimePushPopType.function
              : RuntimePushPopType.tunnel;

          // Tunnel onwards is allowed to specify an optional override
          // divert to go to immediately after returning: ->-> target
          RuntimeDivertTargetValue? overrideTunnelReturnTarget;
          if (popType == RuntimePushPopType.tunnel) {
            var popped = state.popEvaluationStack();
            if (popped is RuntimeDivertTargetValue) {
              overrideTunnelReturnTarget = popped;
            } else {
              overrideTunnelReturnTarget = null;
              _storyAssert(
                popped is RuntimeVoid,
                "Expected void if ->-> doesn't override target",
              );
            }
          }

          if (state.tryExitFunctionEvaluationFromGame()) {
            break;
          } else if (state.callStack.currentElement.type != popType ||
              !state.callStack.canPop) {
            var names = <RuntimePushPopType, String>{
              RuntimePushPopType.function:
                  "function return statement (~ return)",
              RuntimePushPopType.tunnel: "tunnel onwards statement (->->)",
            };

            String expected = names[state.callStack.currentElement.type]!;
            if (!state.callStack.canPop) {
              expected = "end of flow (-> END or choice)";
            }

            var errorMsg = "Found ${names[popType]}, when expected $expected";
            error(errorMsg);
          } else {
            state.popCallstack();

            // Does tunnel onwards override by diverting to a new ->-> target?
            if (overrideTunnelReturnTarget != null) {
              state.divertedPointer = pointerAtPath(
                overrideTunnelReturnTarget.targetPath,
              );
            }
          }
          break;

        case RuntimeControlCommandType.beginString:
          state.pushToOutputStream(evalCommand);
          _storyAssert(
            state.inExpressionEvaluation == true,
            "Expected to be in an expression when evaluating a string",
          );
          state.inExpressionEvaluation = false;
          break;

        // Leave it to story.currentText and story.currentTags to sort out the
        // text from the tags This is mostly because we can't always rely on
        // the existence of EndTag, and we don't want to try and flatten
        // dynamic tags to strings every time \n is pushed to output
        case RuntimeControlCommandType.beginTag:
          state.pushToOutputStream(evalCommand);
          break;

        case RuntimeControlCommandType.endTag:
          // EndTag has 2 modes:
          //  - When in string evaluation (for choices)
          //  - Normal
          //
          // The only way you could have an EndTag in the middle of
          // string evaluation is if we're currently generating text for a
          // choice, such as:
          //
          //   + choice # tag
          //
          // In the above case, the ink will be run twice:
          //  - First, to generate the choice text. String evaluation
          //    will be on, and the final string will be pushed to the
          //    evaluation stack, ready to be popped to make a Choice
          //    object.
          //  - Second, when ink generates text after choosing the choice.
          //    On this ocassion, it's not in string evaluation mode.
          //
          // On the writing side, we disallow manually putting tags within
          // strings like this:
          //
          //   {"hello # world"}
          //
          // So we know that the tag must be being generated as part of
          // choice content. Therefore, when the tag has been generated,
          // we push it onto the evaluation stack in the exact same way
          // as the string for the choice content.
          if (state.inStringEvaluation) {
            var contentStackForTag = <RuntimeObject>[];
            int outputCountConsumed = 0;

            for (int i = state.outputStream.length - 1; i >= 0; --i) {
              var obj = state.outputStream[i];
              outputCountConsumed++;

              if (obj is RuntimeControlCommand) {
                var command = obj;
                if (command.commandType == RuntimeControlCommandType.beginTag) {
                  break;
                } else {
                  error(
                    "Unexpected ControlCommand while extracting tag from choice",
                  );
                  break;
                }
              }

              if (obj is RuntimeStringValue) {
                contentStackForTag.add(obj);
              }
            }

            // Consume the content that was produced for this string
            state.popFromOutputStream(outputCountConsumed);

            var sb = StringBuffer();
            for (var strVal in contentStackForTag.reversed) {
              sb.write((strVal as RuntimeStringValue).value);
            }

            var choiceTag = RuntimeTag(
              state.cleanOutputWhitespace(sb.toString()),
            );

            // Pushing to the evaluation stack means it gets picked up
            // when a Choice is generated from the next Choice Point.
            state.pushEvaluationStack(choiceTag);
          } else {
            // Otherwise! Simply push EndTag, so that in the output stream we
            // have a structure of: [BeginTag, "the tag content", EndTag]
            state.pushToOutputStream(evalCommand);
          }
          break;

        // Dynamic strings and tags are built in the same way
        case RuntimeControlCommandType.endString:
          // Since we're iterating backward through the content,
          // build a stack so that when we build the string,
          // it's in the right order
          var contentStackForString = <RuntimeObject>[];
          var contentToRetain = <RuntimeObject>[];

          int outputCountConsumed = 0;
          for (var i = state.outputStream.length - 1; i >= 0; --i) {
            var obj = state.outputStream[i];

            outputCountConsumed++;

            // Check if obj is a RuntimeControlCommand
            var command = castOrNull<RuntimeControlCommand>(obj);
            if (command != null &&
                command.commandType == RuntimeControlCommandType.beginString) {
              break;
            }
            if (obj is RuntimeTag) {
              contentToRetain.add(obj);
            }
            if (obj is RuntimeStringValue) {
              contentStackForString.add(obj);
            }
          }

          // Consume the content that was produced for this string
          state.popFromOutputStream(outputCountConsumed);

          // Rescue the tags that we want actually to keep on the output stack
          // rather than consume as part of the string we're building.
          // At the time of writing, this only applies to Tag objects generated
          // by choices, which are pushed to the stack during string generation.
          for (var rescuedTag in contentToRetain) {
            state.pushToOutputStream(rescuedTag);
          }

          // Build string out of the content we collected
          var sb = StringBuffer();
          // The C# version uses a Stack for contentStackForString, but we've
          // been adding to the end of a List, so we need to reverse it before
          // writing it to the StringBuffer.
          for (var c in contentStackForString.reversed) {
            sb.write(c.toString());
          }

          // Return to expression evaluation (from content mode)
          state.inExpressionEvaluation = true;
          state.pushEvaluationStack(RuntimeStringValue(sb.toString()));
          break;

        case RuntimeControlCommandType.choiceCount:
          var choiceCount = state.generatedChoices.length;
          state.pushEvaluationStack(RuntimeIntValue(choiceCount));
          break;

        case RuntimeControlCommandType.turns:
          state.pushEvaluationStack(
            RuntimeIntValue(state.currentTurnIndex + 1),
          );
          break;

        case RuntimeControlCommandType.turnsSince:
        case RuntimeControlCommandType.readCount:
          var target = state.popEvaluationStack();
          if (target is! RuntimeDivertTargetValue) {
            String extraNote = "";
            if (target is RuntimeIntValue) {
              extraNote =
                  ". Did you accidentally pass a read count ('knot_name') "
                  "instead of a target ('-> knot_name')?";
            }
            error(
              "TURNS_SINCE expected a divert target (knot, stitch, label "
              "name), but saw $target$extraNote",
            );
            break;
          }

          var divertTarget = target;
          var container = castOrNull<RuntimeContainer>(
            contentAtPath(divertTarget.targetPath).correctObj,
          );

          int eitherCount;
          if (container != null) {
            if (evalCommand.commandType ==
                RuntimeControlCommandType.turnsSince) {
              eitherCount = state.turnsSinceForContainer(container);
            } else {
              eitherCount = state.visitCountForContainer(container);
            }
          } else {
            if (evalCommand.commandType ==
                RuntimeControlCommandType.turnsSince) {
              eitherCount = -1; // turn count, default to never/unknown
            } else {
              eitherCount =
                  0; // visit count, assume 0 to default to allowing entry
            }

            warning(
              "Failed to find container for ${evalCommand.toString()} lookup "
              "at ${divertTarget.targetPath.toString()}",
            );
          }

          state.pushEvaluationStack(RuntimeIntValue(eitherCount));
          break;

        case RuntimeControlCommandType.random:
          {
            var maxObj = state.popEvaluationStack();
            var minObj = state.popEvaluationStack();

            RuntimeIntValue? maxInt, minInt;

            if (minObj is RuntimeIntValue) {
              minInt = minObj;
            } else {
              error("Invalid value for minimum parameter of RANDOM(min, max)");
            }

            if (maxObj is RuntimeIntValue) {
              maxInt = maxObj;
            } else {
              error("Invalid value for maximum parameter of RANDOM(min, max)");
            }

            // +1 because it's inclusive of min and max, for e.g. RANDOM(1,6)
            // for a dice roll.
            int randomRange;
            try {
              randomRange = maxInt!.value - minInt!.value + 1;
            } catch (e) {
              randomRange = 0x7fffffff; // int.MaxValue equivalent
              error(
                "RANDOM was called with a range that exceeds the size that "
                "ink numbers can use.",
              );
            }
            if (randomRange <= 0) {
              error(
                "RANDOM was called with minimum as ${minInt!.value} and "
                "maximum as ${maxInt!.value}. The maximum must be larger",
              );
            }

            var resultSeed = state.storySeed + state.previousRandom;
            var random = Random(resultSeed);

            var nextRandom = random.nextInt(0x7fffffff);
            var chosenValue = (nextRandom % randomRange) + minInt!.value;
            state.pushEvaluationStack(RuntimeIntValue(chosenValue));

            // Next random number (rather than keeping the Random object around)
            state.previousRandom = nextRandom;
            break;
          }

        case RuntimeControlCommandType.seedRandom:
          var seedObj = state.popEvaluationStack();
          RuntimeIntValue? seed = seedObj is RuntimeIntValue ? seedObj : null;
          if (seed == null) {
            error("Invalid value passed to SEED_RANDOM");
          }

          // Story seed affects both RANDOM and shuffle behaviour
          state.storySeed = seed!.value;
          state.previousRandom = 0;

          // SEED_RANDOM returns nothing.
          state.pushEvaluationStack(RuntimeVoid());
          break;

        case RuntimeControlCommandType.visitIndex:
          var count =
              state.visitCountForContainer(state.currentPointer.container) -
              1; // index not count
          state.pushEvaluationStack(RuntimeIntValue(count));
          break;

        case RuntimeControlCommandType.sequenceShuffleIndex:
          var shuffleIndex = _nextSequenceShuffleIndex();
          state.pushEvaluationStack(RuntimeIntValue(shuffleIndex));
          break;

        case RuntimeControlCommandType.startThread:
          // Handled in main step function
          break;

        case RuntimeControlCommandType.done:
          // We may exist in the context of the initial
          // act of creating the thread, or in the context of
          // evaluating the content.
          if (state.callStack.canPopThread) {
            state.callStack.popThread();
          }
          // In normal flow - allow safe exit without warning
          else {
            state.didSafeExit = true;

            // Stop flow in current thread
            state.currentPointer = RuntimePointer.nullPointer;
          }
          break;

        // Force flow to end completely
        case RuntimeControlCommandType.end:
          state.forceEnd();
          break;

        case RuntimeControlCommandType.listFromInt:
          var intValRaw = state.popEvaluationStack();
          RuntimeIntValue? intVal = intValRaw is RuntimeIntValue
              ? intValRaw
              : null;
          var listNameValRaw = state.popEvaluationStack();
          RuntimeStringValue? listNameVal = listNameValRaw is RuntimeStringValue
              ? listNameValRaw
              : null;

          if (intVal == null) {
            throw RuntimeStoryException(
              "Passed non-integer when creating a list element from a "
              "numerical value.",
            );
          }

          RuntimeListValue? generatedListValue;

          RuntimeListDefinition? foundListDef;
          if (listDefinitions != null && listNameVal != null) {
            foundListDef = listDefinitions!.tryListGetDefinition(
              listNameVal.value,
            );
          }

          if (foundListDef != null) {
            final foundItem = foundListDef.tryGetItemWithValue(intVal.value);
            if (foundItem != null) {
              generatedListValue = RuntimeListValue.fromInkListItem(
                foundItem,
                intVal.value,
              );
            }
          } else {
            throw RuntimeStoryException(
              "Failed to find LIST called ${listNameVal!.value}",
            );
          }

          generatedListValue ??= RuntimeListValue();

          state.pushEvaluationStack(generatedListValue);
          break;

        case RuntimeControlCommandType.listRange:
          {
            var maxRaw = state.popEvaluationStack();
            var max = maxRaw is RuntimeValue ? maxRaw : null;
            var minRaw = state.popEvaluationStack();
            var min = minRaw is RuntimeValue ? minRaw : null;
            var targetListRaw = state.popEvaluationStack();
            var targetList = targetListRaw is RuntimeListValue
                ? targetListRaw
                : null;

            if (targetList == null || min == null || max == null) {
              throw RuntimeStoryException(
                "Expected list, minimum and maximum for LIST_RANGE",
              );
            }

            var result = targetList.value.listWithSubRange(
              min.valueObject,
              max.valueObject,
            );
            state.pushEvaluationStack(RuntimeListValue.fromInkList(result));
            break;
          }

        case RuntimeControlCommandType.listRandom:
          {
            var listValRaw = state.popEvaluationStack();
            var listVal = listValRaw is RuntimeListValue ? listValRaw : null;
            if (listVal == null) {
              throw RuntimeStoryException("Expected list for LIST_RANDOM");
            }

            var list = listVal.value;
            RuntimeInkList? newList;

            // List was empty: return empty list
            if (list.isEmpty) {
              newList = RuntimeInkList();
            }
            // Non-empty source list
            else {
              // Generate a random index for the element to take
              final resultSeed = state.storySeed + state.previousRandom;
              final random = Random(resultSeed);

              final nextRandom = random.nextInt(list.length);
              final listItemIndex = nextRandom % list.length;

              // Get the random element
              final randomItem = list.entries.elementAt(listItemIndex);

              // Origin list is simply the origin of the one element
              if (randomItem.key.originName == null) {
                throw RuntimeStoryException(
                  "randomItem.key.originName is null",
                );
              }

              newList = RuntimeInkList.emptyFromSingleOrigin(
                randomItem.key.originName!,
                this,
              );
              newList[randomItem.key] = randomItem.value;

              state.previousRandom = nextRandom;
            }

            state.pushEvaluationStack(RuntimeListValue.fromInkList(newList));
            break;
          }

        default:
          error("unhandled ControlCommand: $evalCommand");
          break;
      }

      return true;
    }
    // Variable assignment
    else if (contentObj is RuntimeVariableAssignment) {
      var varAss = contentObj;
      var assignedVal = state.popEvaluationStack();

      // When in temporary evaluation, don't create new variables purely within
      // the temporary context, but attempt to create them globally
      //var prioritiseHigherInCallStack = _temporaryEvaluationContainer != null;

      state.variablesState.assign(varAss, assignedVal);

      return true;
    }
    // Variable reference
    else if (contentObj is RuntimeVariableReference) {
      var varRef = contentObj;
      RuntimeObject? foundValue;

      // Explicit read count value
      if (varRef.pathForCount != null) {
        var container = varRef.containerForCount;
        int count = state.visitCountForContainer(container);
        foundValue = RuntimeIntValue(count);
      }
      // Normal variable reference
      else {
        foundValue = state.variablesState.getVariableWithName(varRef.name);

        if (foundValue == null) {
          warning(
            "Variable not found: '${varRef.name}'. Using default value of 0 "
            "(false). This can happen with temporary variables if the "
            "declaration hasn't yet been hit. Globals are always given a "
            "default value on load if a value doesn't exist in the save state.",
          );
          foundValue = RuntimeIntValue(0);
        }
      }

      state.pushEvaluationStack(foundValue);
      return true;
    }
    // Native function call
    else if (contentObj is RuntimeNativeFunctionCall) {
      var func = contentObj;
      var funcParams = state.popEvaluationStackWithObjectCount(
        func.numberOfParameters,
      );
      // If a stringValueResolver is registered, run each string
      // operand through it so downstream ops which inspect the
      // value's bytes (substring tests, equality, concat) see the
      // resolved form rather than the placeholder.
      if (stringValueResolver != null) {
        for (var i = 0; i < funcParams.length; i++) {
          final p = funcParams[i];
          if (p is RuntimeStringValue) {
            final resolved = stringValueResolver!(p.value);
            if (!identical(resolved, p.value) && resolved != p.value) {
              funcParams[i] = RuntimeStringValue(resolved);
            }
          }
        }
      }
      var result = func.call(funcParams);
      state.pushEvaluationStack(result);
      return true;
    }

    // No control content, must be ordinary content
    return false;
  }

  void _ifAsyncWeCant(String activityStr) {
    if (_asyncContinueActive) {
      throw Exception(
        "Can't $activityStr. Story is in the middle of a ContinueAsync(). "
        "Make more ContinueAsync() calls or a single Continue() call "
        "beforehand.",
      );
    }
  }

  void _validateExternalBindings2(
    RuntimeContainer c,
    Set<String> missingExternals,
  ) {
    for (var innerContent in c.content) {
      var container = castOrNull<RuntimeContainer>(innerContent);
      if (container == null || !container.hasValidName) {
        _validateExternalBindings3(innerContent, missingExternals);
      }
    }
    for (var innerKeyValue in c.namedContent.entries) {
      _validateExternalBindings3(
        innerKeyValue.value as RuntimeObject,
        missingExternals,
      );
    }
  }

  void _validateExternalBindings3(
    RuntimeObject? o,
    Set<String> missingExternals,
  ) {
    var container = castOrNull<RuntimeContainer>(o);
    if (container != null) {
      _validateExternalBindings2(container, missingExternals);
      return;
    }

    var divert = castOrNull<RuntimeDivert>(o);
    if (divert != null && divert.isExternal) {
      var name = divert.targetPathString;

      if (!_externals.containsKey(name)) {
        if (allowExternalFunctionFallbacks) {
          bool fallbackFound = _mainContentContainer.namedContent.containsKey(
            name,
          );
          if (!fallbackFound) {
            missingExternals.add(name!);
          }
        } else {
          missingExternals.add(name!);
        }
      }
    }
  }

  void _variableStateDidChangeEvent(
    String variableName,
    RuntimeObject newValueObj,
  ) {
    final List<VariableObserver>? observers = _variableObservers[variableName];

    if (observers != null) {
      if (newValueObj is! RuntimeAbstractValue) {
        throw Exception(
          "Tried to get the value of a variable that isn't a standard type",
        );
      }
      final val = newValueObj;

      for (var observer in observers) {
        observer(variableName, val.valueObject);
      }
    }
  }

  List<String> _tagsAtStartOfFlowContainerWithPathString(String pathString) {
    var path = RuntimePath.fromComponentsString(pathString);

    // Expected to be global story, knot or stitch
    var flowContainer = contentAtPath(path).container;
    while (true) {
      var firstContent = flowContainer?.content[0];
      if (firstContent is RuntimeContainer) {
        flowContainer = firstContent;
      } else {
        break;
      }
    }

    // Any initial tag objects count as the "main tags" associated with that
    // story/knot/stitch
    bool inTag = false;
    List<String>? tags;
    for (var c in flowContainer?.content ?? []) {
      var command = castOrNull<RuntimeControlCommand>(c);
      if (command != null) {
        if (command.commandType == RuntimeControlCommandType.beginTag) {
          inTag = true;
        } else if (command.commandType == RuntimeControlCommandType.endTag) {
          inTag = false;
        }
      } else if (inTag) {
        var str = castOrNull<RuntimeStringValue>(c);
        if (str != null) {
          tags ??= <String>[];
          tags.add(str.value);
        } else {
          error(
            "Tag contained non-text content. Only plain text is allowed when "
            "using globalTags or TagsAtContentPath. If you want to evaluate "
            "dynamic content, you need to use story.Continue().",
          );
        }
      } else {
        // Any other content - we're done
        // We only recognise initial text-only tags
        break;
      }
    }

    return tags ?? [];
  }

  void _nextContent() {
    // Setting previousContentObject is critical for
    // VisitChangedContainersDueToDivert
    state.previousPointer = state.currentPointer.copy();

    // Divert step?
    if (!state.divertedPointer.isNull) {
      state.currentPointer = state.divertedPointer.copy();
      state.divertedPointer = RuntimePointer.nullPointer;

      // Internally uses state.previousContentObject and
      // state.currentContentObject
      _visitChangedContainersDueToDivert();

      // Diverted location has valid content?
      if (!state.currentPointer.isNull) {
        return;
      }

      // Otherwise, if diverted location doesn't have valid content,
      // drop down and attempt to increment.
      // This can happen if the diverted path is intentionally jumping
      // to the end of a container - e.g. a Conditional that's re-joining
    }

    bool successfulPointerIncrement = _incrementContentPointer();

    // Ran out of content? Try to auto-exit from a function,
    // or finish evaluating the content of a thread
    if (!successfulPointerIncrement) {
      bool didPop = false;

      if (state.callStack.canPopType(RuntimePushPopType.function)) {
        // Pop from the call stack
        state.popCallstack(RuntimePushPopType.function);

        // This pop was due to dropping off the end of a function that didn't
        // return anything, so in this case, we make sure that the evaluator
        // has something to chomp on if it needs it
        if (state.inExpressionEvaluation) {
          state.pushEvaluationStack(RuntimeVoid());
        }

        didPop = true;
      } else if (state.callStack.canPopThread) {
        state.callStack.popThread();
        didPop = true;
      } else {
        state.tryExitFunctionEvaluationFromGame();
      }

      // Step past the point where we last called out
      if (didPop && !state.currentPointer.isNull) {
        _nextContent();
      }
    }
  }

  bool _incrementContentPointer() {
    bool successfulIncrement = true;

    var pointer = state.callStack.currentElement.currentPointer.copy();
    pointer.index++;

    // Each time we step off the end, we fall out to the next container, all the
    // while we're in indexed rather than named content
    while (pointer.index >= pointer.container!.content.length) {
      successfulIncrement = false;

      var nextAncestor = castOrNull<RuntimeContainer>(
        pointer.container!.parent,
      );
      if (nextAncestor == null) {
        break;
      }

      var indexInAncestor = nextAncestor.content.indexOf(pointer.container!);
      if (indexInAncestor == -1) {
        break;
      }

      pointer = RuntimePointer(nextAncestor, indexInAncestor);

      // Increment to next content in outer container
      pointer.index++;

      successfulIncrement = true;
    }

    if (!successfulIncrement) pointer = RuntimePointer.nullPointer;

    state.callStack.currentElement.currentPointer = pointer.copy();

    return successfulIncrement;
  }

  bool _tryFollowDefaultInvisibleChoice() {
    var allChoices = _state.currentChoices;

    // Is a default invisible choice the ONLY choice?
    var invisibleChoices = allChoices
        .where((c) => c.isInvisibleDefault)
        .toList();
    if (invisibleChoices.isEmpty ||
        allChoices.length > invisibleChoices.length) {
      return false;
    }

    var choice = invisibleChoices[0];

    // Invisible choice may have been generated on a different thread,
    // in which case we need to restore it before we continue
    state.callStack.currentThread = choice.threadAtGeneration!;

    // If there's a chance that this state will be rolled back to before
    // the invisible choice then make sure that the choice thread is
    // left intact, and it isn't re-entered in an old state.
    if (_stateSnapshotAtLastNewline != null) {
      state.callStack.currentThread = state.callStack.forkThread();
    }

    choosePath(choice.targetPath!, incrementingTurnIndex: false);

    return true;
  }

  // Note that this is O(n), since it re-evaluates the shuffle indices
  // from a consistent seed each time.
  // INK-TODO: Is this the best algorithm it can be?
  int _nextSequenceShuffleIndex() {
    var numElementsIntVal = state.popEvaluationStack() as RuntimeIntValue;

    var seqContainer = state.currentPointer.container!;

    int numElements = numElementsIntVal.value;

    var seqCountVal = state.popEvaluationStack() as RuntimeIntValue;
    var seqCount = seqCountVal.value;
    var loopIndex = seqCount ~/ numElements; // Integer division in Dart
    var iterationIndex = seqCount % numElements;

    // Generate the same shuffle based on:
    //  - The hash of this container, to make sure it's consistent
    //    each time the runtime returns to the sequence
    //  - How many times the runtime has looped around this full shuffle
    var seqPathStr = seqContainer.path.toString();
    int sequenceHash = 0;
    for (var c in seqPathStr.codeUnits) {
      sequenceHash += c;
    }
    var randomSeed = sequenceHash + loopIndex + state.storySeed;
    var random = Random(randomSeed);

    var unpickedIndices = <int>[];
    for (int i = 0; i < numElements; ++i) {
      unpickedIndices.add(i);
    }

    for (int i = 0; i <= iterationIndex; ++i) {
      var chosen = random.nextInt(unpickedIndices.length);
      var chosenIndex = unpickedIndices[chosen];
      unpickedIndices.removeAt(chosen);

      if (i == iterationIndex) {
        return chosenIndex;
      }
    }

    throw Exception("Should never reach here");
  }

  void _addError(
    String message, {
    bool isWarning = false,
    bool useEndLineNumber = false,
  }) {
    var dm = currentDebugMetadata;

    var errorTypeStr = isWarning ? "WARNING" : "ERROR";

    if (dm != null) {
      int lineNum = useEndLineNumber ? dm.endLineNumber : dm.startLineNumber;
      message =
          "RUNTIME $errorTypeStr: '${dm.fileName}' line $lineNum: $message";
    } else if (!state.currentPointer.isNull) {
      message =
          "RUNTIME $errorTypeStr: (${state.currentPointer.path}): $message";
    } else {
      message = "RUNTIME $errorTypeStr: $message";
    }

    state.addError(message, isWarning);

    // In a broken state don't need to know about any other errors.
    if (!isWarning) {
      state.forceEnd();
    }
  }

  void _storyAssert(bool condition, [String? message]) {
    if (!condition) {
      message ??= "Story assert";

      throw Exception("$message $currentDebugMetadata");
    }
  }
}

// ============ASSOCIATED DEFINITIONS============

// Assumption: prevText is the snapshot where we saw a newline, and we're
// checking whether we're really done with that line. Therefore prevText will
// definitely end in a newline.
//
// We take tags into account too, so that a tag following a content line:
//   Content
//   # tag
// ... doesn't cause the tag to be wrongly associated with the content above.
enum OutputStateChange { noChange, extendedBeyondNewline, newlineRemoved }

class ExternalFunctionDef {
  ExternalFunction function;
  bool lookaheadSafe;

  ExternalFunctionDef(this.function, this.lookaheadSafe);
}

/// General purpose delegate definition for bound EXTERNAL function definitions
/// from ink. Note that this version isn't necessary if you have a function
/// with three arguments or less - see the overloads of BindExternalFunction.
typedef ExternalFunction = dynamic Function(List<dynamic> args);

/// Delegate definition for variable observation - see ObserveVariable.
typedef VariableObserver = void Function(String variableName, dynamic newValue);
