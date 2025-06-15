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

/// A Story is the core class that represents a complete Ink narrative, and
/// manages the evaluation and state of it.
class Story extends RuntimeObject {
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

        /// The list of Choice objects available at the current point in
        /// the Story. This list will be populated as the Story is stepped
        /// through with the Continue() method. Once canContinue becomes
        /// false, this list will be populated, and is usually
        /// (but not always) on the final Continue() step.
        List<Choice> get currentChoices {
            // Don't include invisible choices for external usage.
            var choices = <Choice>[];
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
			ifAsyncWeCant("call currentText since it's a work in progress");
			return state.currentText;
		}

        /// Gets a list of tags as defined with '#' in source that were seen
        /// during the latest Continue() call.
        List<String> get currentTags {
            ifAsyncWeCant("call currentTags since it's a work in progress");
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
        VariablesState get variablesState => state.variablesState;

        ListDefinitionsOrigin? get listDefinitions => _listDefinitions;


        /// The entire current state of the story including (but not limited to):
        ///
        ///  * Global variables
        ///  * Temporary variables
        ///  * Read/visit and turn counts
        ///  * The callstack and evaluation stacks
        ///  * The current threads
        ///
        StoryState get state => _state;


        /// Error handler for all runtime errors in ink - i.e. problems
        /// with the source ink itself that are only discovered when playing
        /// the story.
        /// It's strongly recommended that you assign an error handler to your
        /// story instance to avoid getting exceptions for ink errors.
        ErrorHandler? onError;

        /// Callback for when ContinueInternal is complete
        void Function()? onDidContinue;

        /// Callback for when a choice is about to be executed
        void Function(Choice)? onMakeChoice;

        /// Callback for when a function is about to be evaluated
        void Function(String, List<Object>)? onEvaluateFunction;

        /// Callback for when a function has been evaluated
        /// This is necessary because evaluating a function can cause continuing
        void Function(String, List<Object>, String, Object)? onCompleteEvaluateFunction;

        /// Callback for when a path string is chosen
        void Function(String, List<Object>)? onChoosePathString;


        /// Start recording ink profiling information during calls to Continue on Story.
        /// Return a Profiler instance that you can request a report from when you're finished.
        Profiler startProfiling() {
            ifAsyncWeCant("start profiling");
            _profiler = Profiler();
            return _profiler!;
        }


        /// Stop recording ink profiling information during calls to Continue on Story.
        /// To generate a report from the profiler, call
		void endProfiling() {
			_profiler = null;
		}

        // Warning: When creating a Story using this constructor, you need to
        // call ResetState on it before use. Intended for compiler use only.
        // For normal use, use the constructor that takes a json string.
        Story(RuntimeContainer contentContainer, {List<ListDefinition>? lists}) {
            _mainContentContainer = contentContainer;

            if (lists != null) {
                _listDefinitions = ListDefinitionsOrigin(lists);
            }

            _externals = <String, ExternalFunctionDef>{};
        }


        /// Construct a Story object using a JSON string compiled through inklecate.
        Story.fromJson(String jsonString) {
            Map<String, dynamic> rootObject = json.decode(jsonString);

            dynamic versionObj = rootObject['inkVersion'];
            if (versionObj == null) {
                throw StoryException('ink version number not found. Are you sure it\'s a valid .ink.json file?');
            }

            int formatFromFile = versionObj as int;
            if (formatFromFile > inkVersionCurrent) {
                throw StoryException('Version of ink used to build story was newer than the current version of the engine');
            } else if (formatFromFile < inkVersionMinimumCompatible) {
                throw StoryException('Version of ink used to build story is too old to be loaded by this version of the engine');
            } else if (formatFromFile != inkVersionCurrent) {
                print('WARNING: Version of ink used to build story doesn\'t match current version of engine. Non-critical, but recommend synchronising.');
            }

            var rootToken = rootObject['root'];
            if (rootToken == null) {
                throw StoryException('Root node for ink not found. Are you sure it\'s a valid .ink.json file?');
            }

            if (rootObject.containsKey('listDefs')) {
                _listDefinitions = RuntimeJson.jTokenToListDefinitions(rootObject['listDefs']);
            }

            _mainContentContainer = RuntimeJson.jTokenToRuntimeObject(rootToken) as RuntimeContainer;

            resetState();
        }


        /// The Story itself in JSON representation.
        String toJson() {
            //return ToJsonOld();
            var writer = SimpleJsonWriter();
            _toJson(writer);
            return writer.toString();
        }


        /// The Story itself in JSON representation.
        void toJsonFromStream(Stream<List<int>> stream) {
            var writer = SimpleJsonWriter.fromStream(stream);
            _toJson(writer);
        }

        void _toJson(SimpleJsonWriter writer) {
            writer.writeObjectStart();

            writer.writePropertyInt("inkVersion", inkVersionCurrent);

            // Main container content
            writer.writeProperty("root", (w) => RuntimeJson.writeRuntimeContainer(w, _mainContentContainer));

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


        /// Reset the Story back to its initial state as it was when it was
        /// first constructed.
        void resetState() {
            // SourceC#TODO: Could make this possible
            ifAsyncWeCant("ResetState");

            _state = StoryState(this);
            _state.variablesState.variableChangedEvent = variableStateDidChangeEvent;

            resetGlobals();
        }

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
            ifAsyncWeCant("ResetCallstack");
            _state.forceEnd();
        }

        void resetGlobals() {
            if (_mainContentContainer.namedContent.containsKey("global decl")) {
                var originalPointer = state.currentPointer;

                choosePath(Path.fromComponentsString("global decl"), incrementingTurnIndex: false);

                // Continue, but without validating external bindings,
                // since we may be doing this reset at initialisation time.
                _continueInternal();

                state.currentPointer = originalPointer;
            }

            state.variablesState.snapshotDefaultGlobals();
        }

        void switchFlow(String flowName) {
            ifAsyncWeCant("switch flow");
            if (_asyncSaving) throw Exception("Story is already in background saving mode, can't switch flow to $flowName");

            state.switchFlowInternal(flowName);
        }

        void removeFlow(String flowName) {
            state.removeFlowInternal(flowName);
        }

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



        /// Check whether more content is available if you were to call [continue()] - i.e.
        /// are we mid story rather than at a choice point or at the end.
        /// `true` if it's possible to call [continue()].
        bool get canContinue {
            return state.canContinue;
        }


        /// If ContinueAsync was called (with milliseconds limit > 0) then this property
        /// will return false if the ink evaluation isn't yet finished, and you need to call
        /// it again in order for the Continue to fully complete.
        bool get asyncContinueComplete => !_asyncContinueActive;


        /// An "asnychronous" version of Continue that only partially evaluates the ink,
        /// with a budget of a certain time limit. It will exit ink evaluation early if
        /// the evaluation isn't complete within the time limit, with the
        /// asyncContinueComplete property being false.
        /// This is useful if ink evaluation takes a long time, and you want to distribute
        /// it over multiple game frames for smoother animation.
        /// If you pass a limit of zero, then it will fully evaluate the ink in the same
        /// way as calling Continue (and in fact, this exactly what Continue does internally).
        void continueAsync(double millisecsLimitAsync) {
            if (!_hasValidatedExternals) {
                validateExternalBindings();
            }

            _continueInternal(millisecsLimitAsync);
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
                    throw Exception("Can't continue - should check canContinue before calling Continue");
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
                } on StoryException catch (e) {
                    addError(e.message, useEndLineNumber: e.useEndLineNumber);
                    break;
                }

                if (outputStreamEndsInNewline) {
                    break;
                }

                // Run out of async time?
                if (_asyncContinueActive && durationStopwatch.elapsedMilliseconds > millisecsLimitAsync) {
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
                        addError("Thread available to pop, threads should always be flat by the end of evaluation?");
                    }

                    if (state.generatedChoices.isEmpty && !state.didSafeExit && _temporaryEvaluationContainer == null) {
                        if (state.callStack.canPopType(PushPopType.tunnel)) {
                            addError("unexpectedly reached end of content. Do you need a '->->' to return from a tunnel?");
                        } else if (state.callStack.canPopType(PushPopType.function)) {
                            addError("unexpectedly reached end of content. Do you need a '~ return'?");
                        } else if (!state.callStack.canPop) {
                            addError("ran out of content. Do you need a '-> DONE' or '-> END'?");
                        } else {
                            addError("unexpectedly reached end of content for unknown reason. Please debug compiler!");
                        }
                    }
                }

                state.didSafeExit = false;
                _sawLookaheadUnsafeFunctionAfterNewline = false;

                if (_recursiveContinueCount == 1) {
                    changedVariablesToObserve = _state.variablesState.completeVariableObservation();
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
                            onError!(err, ErrorType.error);
                        }
                    }
                    if (state.hasWarning) {
                        for (var err in state.currentWarnings ?? <String>[]) {
                            onError!(err, ErrorType.warning);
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
                        sb.write(state.currentWarnings?.length == 1 ? " warning" : " warnings");
                    }
                    sb.write(". It is strongly suggested that you assign an error handler to story.onError. The first issue was: ");
                    sb.write(state.hasError ? state.currentErrors![0] : state.currentWarnings?[0]);

                    // If you get this exception, please assign an error handler to your story.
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
                    throw StoryException(sb.toString());
                }
            }

            // Send out variable observation events at the last second, since it might trigger new ink to be run
            if (changedVariablesToObserve != null && changedVariablesToObserve.isNotEmpty) {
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

            // Run out of content and we have a default invisible choice that we can follow?
            if (!canContinue && !state.callStack.elementIsEvaluateFromGame) {
                tryFollowDefaultInvisibleChoice();
            }

            if (_profiler != null) {
                _profiler!.preSnapshot();
            }

            // Don't save/rewind during string evaluation, which is e.g. used for choices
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
                        state.currentTags.length
                    );

                    // The last time we saw a newline, it was definitely the end of the line, so we
                    // want to rewind to that point.
                    if (change == OutputStateChange.extendedBeyondNewline || _sawLookaheadUnsafeFunctionAfterNewline) {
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
                        // ~ complexCalculation()   // don't actually need this unless it generates text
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




        OutputStateChange calculateNewlineOutputStateChange(String prevText, String currText, int prevTagCount, int currTagCount) {
            // Simple case: nothing's changed, and we still have a newline
            // at the end of the current content
            var newlineStillExists = currText.length >= prevText.length && prevText.isNotEmpty && currText[prevText.length - 1] == '\n';
            if (prevTagCount == currTagCount && prevText.length == currText.length
                && newlineStillExists) {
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

            // There's new text but it's just spaces and tabs, so there's still the potential
            // for glue to kill the newline.
            return OutputStateChange.noChange;
        }



        /// Continue the story until the next choice point or until it runs out of content.
        /// This is as opposed to the Continue() method which only evaluates one line of
        /// output at a time.
        ///
        /// The resulting text evaluated by the ink engine, concatenated together.
        String continueMaximally() {
            ifAsyncWeCant("ContinueMaximally");

            var sb = StringBuffer();

            while (canContinue) {
                sb.write(continue_());
            }

            return sb.toString();
        }

        SearchResult contentAtPath(Path path) {
            return _mainContentContainer.contentAtPath(path);
        }

        RuntimeContainer? knotContainerWithName(String name) {
            INamedContent? namedContainer = _mainContentContainer.namedContent[name];
            if (namedContainer != null) {
                return namedContainer as RuntimeContainer;
            }
            return null;
        }

        Pointer pointerAtPath(Path path) {
            if (path.length == 0) {
                return Pointer.nullPointer;
            }

            var p = Pointer.nullPointer;

            int pathLengthToUse = path.length;

            SearchResult result;
            if (path.lastComponent?.isIndex ?? false) {
                pathLengthToUse = path.length - 1;
                result = _mainContentContainer.contentAtPath(path, partialPathLength: pathLengthToUse);
                p.container = result.container;
                p.index = path.lastComponent?.index ?? -1;
            } else {
                result = _mainContentContainer.contentAtPath(path);
                p.container = result.container;
                p.index = -1;
            }

            if (result.obj == null || (result.obj == _mainContentContainer && pathLengthToUse > 0)) {
                error("Failed to find content at path '$path', and no approximation of it was possible.");
            } else if (result.approximate) {
                warning("Failed to find content at path '$path', so it was approximated to: '${result.obj?.path}'.");
            }

            return p;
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


        /// Advanced usage!
        /// If you have a large story, and saving state to JSON takes too long for your
        /// framerate, you can temporarily freeze a copy of the state for saving on
        /// a separate thread. Internally, the engine maintains a "diff patch".
        /// When you've finished saving your state, call BackgroundSaveComplete()
        /// and that diff patch will be applied, allowing the story to continue
        /// in its usual mode.
        ///
        /// Returns the state for background thread save.
        StoryState copyStateForBackgroundThreadSave() {
            ifAsyncWeCant("start saving on a background thread");
            if (_asyncSaving) throw Exception("Story is already in background saving mode, can't call copyStateForBackgroundThreadSave again!");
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
            // a glue-lookahead when there's a state stored in _stateSnapshotAtLastNewline.
            // This state will have its own patch that is newer than the save patch.
            // We hold off on the final apply until the glue-lookahead is finished.
            // In that case, the apply is always done, it's just that it may
            // apply the looked-ahead changes OR it may simply apply the changes
            // made during the save process to the old _stateSnapshotAtLastNewline state.
            if (_stateSnapshotAtLastNewline == null) {
                _state.applyAnyPatch();
            }

            _asyncSaving = false;
        }



        void _step() {
            bool shouldAddToStream = true;

            // Get current content
            var pointer = state.currentPointer;
            if (pointer.isNull) {
                return;
            }

            // Step directly to the first element of content in a container (if necessary)
            RuntimeContainer? containerToEnter = pointer.resolve() as RuntimeContainer?;
            while (containerToEnter != null) {
                // Mark container as being entered
                _visitContainer(containerToEnter, true);

                // No content? the most we can do is step past it
                if (containerToEnter.content.isEmpty) {
                    break;
                }

                pointer = Pointer.startOf(containerToEnter);
                containerToEnter = pointer.resolve() as RuntimeContainer?;
            }
            state.currentPointer = pointer;

            if (_profiler != null) {
                _profiler!.step(state.callStack);
            }

            // Is the current content object:
            //  - Normal content
            //  - Or a logic/flow statement - if so, do it
            // Stop flow if we hit a stack pop when we're unable to pop (e.g. return/done statement in knot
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
            var choicePoint = currentContentObj as ChoicePoint?;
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
                // If we're pushing a variable pointer onto the evaluation stack, ensure that it's specific
                // to our current (possibly temporary) context index. And make a copy of the pointer
                // so that we're not editing the original runtime object.
                var varPointer = currentContentObj as VariablePointerValue?;
                if (varPointer != null && varPointer.contextIndex == -1) {
                    // Create new object so we're not overwriting the story's own data
                    var contextIdx = state.callStack.contextForVariableNamed(varPointer.variableName);
                    currentContentObj = VariablePointerValue(varPointer.variableName, contextIdx);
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

            // Starting a thread should be done after the increment to the content pointer,
            // so that when returning from the thread, it returns to the content after this instruction.
            var controlCmd = currentContentObj as ControlCommand?;
            if (controlCmd != null && controlCmd.commandType == ControlCommandType.startThread) {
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

        final List<RuntimeContainer> _prevContainers = <RuntimeContainer>[];

        void _visitChangedContainersDueToDivert() {
            var previousPointer = state.previousPointer;
            var pointer = state.currentPointer;

            // Unless we're pointing *directly* at a piece of content, we don't do
            // counting here. Otherwise, the main stepping function will do the counting.
            if (pointer.isNull || pointer.index == -1) {
                return;
            }

            // First, find the previously open set of containers
            _prevContainers.clear();
            if (!previousPointer.isNull) {
                RuntimeContainer? prevAncestor = previousPointer.resolve() as RuntimeContainer? ?? previousPointer.container;
                while (prevAncestor != null) {
                    _prevContainers.add(prevAncestor);
                    prevAncestor = prevAncestor.parent as RuntimeContainer?;
                }
            }

            // If the new object is a container itself, it will be visited automatically at the next actual
            // content step. However, we need to walk up the new ancestry to see if there are more new containers
            RuntimeObject? currentChildOfContainer = pointer.resolve();

            // Invalid pointer? May happen if attemptingto
            if (currentChildOfContainer == null) return;

            RuntimeContainer? currentContainerAncestor = currentChildOfContainer.parent as RuntimeContainer?;

            bool allChildrenEnteredAtStart = true;
            while (currentContainerAncestor != null && (!_prevContainers.contains(currentContainerAncestor) || currentContainerAncestor.countingAtStartOnly)) {
                // Check whether this ancestor container is being entered at the start,
                // by checking whether the child object is the first.
                bool enteringAtStart = currentContainerAncestor.content.isNotEmpty
                    && currentChildOfContainer == currentContainerAncestor.content[0]
                    && allChildrenEnteredAtStart;

                // Don't count it as entering at start if we're entering random somewhere within
                // a container B that happens to be nested at index 0 of container A. It only counts
                // if we're diverting directly to the first leaf node.
                if (!enteringAtStart) {
                    allChildrenEnteredAtStart = false;
                }

                // Mark a visit to this container
                _visitContainer(currentContainerAncestor, enteringAtStart);

                currentChildOfContainer = currentContainerAncestor;
                currentContainerAncestor = currentContainerAncestor.parent as RuntimeContainer?;
            }
        }

        String _popChoiceStringAndTags(List<String>? tags) {
            var choiceOnlyStrVal = state.popEvaluationStack() as StringValue;

            while (state.evaluationStack.isNotEmpty && state.peekEvaluationStack() is Tag) {
                tags ??= <String>[];
                var tag = state.popEvaluationStack() as Tag;
                tags.insert(0, tag.text); // popped in reverse order
            }

            return choiceOnlyStrVal.value;
        }

        Choice? _processChoice(ChoicePoint choicePoint) {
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
            List<String>? tags;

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

            var choice = Choice();
            choice.targetPath = choicePoint.pathOnChoice;
            choice.sourcePath = choicePoint.path.toString();
            choice.isInvisibleDefault = choicePoint.isInvisibleDefault;
            choice.tags = tags;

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
            if (obj is Value) {
                if (obj is DivertTargetValue) {
                    error("Shouldn't use a divert target (to ${obj.targetPath}) as a conditional value. Did you intend a function call 'likeThis()' or a read count check 'likeThis'? (no arrows)");
                    return false;
                }

                return obj.isTruthy;
            }
            return truthy;
        }


        /// Checks whether contentObj is a control or flow object rather than a piece of content,
        /// and performs the required command if necessary.
        ///
        /// Returns true if object was logic or flow control, false if it's normal content.
        bool _performLogicAndFlowControl(RuntimeObject? contentObj) {
            if (contentObj == null) {
                return false;
            }

            // Divert
            if (contentObj is Divert) {
                Divert currentDivert = contentObj;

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
                        error("Tried to divert using a target from a variable that could not be found ($varName)");
                    } else if (varContents is! DivertTargetValue) {
                        var intContent = varContents as IntValue?;
                        String errorMessage = "Tried to divert to a target from a variable, but the variable ($varName) didn't contain a divert target, it ";

                        if (intContent != null && intContent.value == 0) {
                            errorMessage += "was empty/null (the value 0).";
                        } else {
                            errorMessage += "contained '$varContents'.";
                        }

                        error(errorMessage);
                    }

                    var target = varContents as DivertTargetValue;
                    state.divertedPointer = pointerAtPath(target.targetPath);
                } else if (currentDivert.isExternal) {
                    callExternalFunction(currentDivert.targetPathString, currentDivert.externalArgs);
                    return true;
                } else {
                    state.divertedPointer = currentDivert.targetPointer;
                }

                if (currentDivert.pushesToStack) {
                    state.callStack.push(
                        currentDivert.stackPushType,
                        outputStreamLengthWithPushed: state.outputStream.length
                    );
                }

                if (state.divertedPointer.isNull && !currentDivert.isExternal) {
                    // Human readable name available - runtime divert is part of a hard-written divert that to missing content
                    if (currentDivert != null && currentDivert.debugMetadata.sourceName != null) {
                        error("Divert target doesn't exist: ${currentDivert.debugMetadata.sourceName}");
                    } else {
                        error("Divert resolution failed: $currentDivert");
                    }
                }

                return true;
            }

            // Start/end an expression evaluation? Or print out the result?
            else if (contentObj is ControlCommand) {
                var evalCommand = contentObj as ControlCommand;

                switch (evalCommand.commandType) {
                    case ControlCommandType.evalStart:
                        storyAssert(state.inExpressionEvaluation == false, "Already in expression evaluation?");
                        state.inExpressionEvaluation = true;
                        break;

                    case ControlCommandType.evalEnd:
                        storyAssert(state.inExpressionEvaluation == true, "Not in expression evaluation mode");
                        state.inExpressionEvaluation = false;
                        break;

                    case ControlCommandType.evalOutput:
                        // If the expression turned out to be empty, there may not be anything on the stack
                        if (state.evaluationStack.length > 0) {
                            var output = state.popEvaluationStack();

                            // Functions may evaluate to RuntimeVoid, in which case we skip output
                            if (!(output is RuntimeVoid)) {
                                // TODO: Should we really always blanket convert to string?
                                // It would be okay to have numbers in the output stream the
                                // only problem is when exporting text for viewing, it skips over numbers etc.
                                var text = StringValue(output.toString());
                                state.pushToOutputStream(text);
                            }
                        }
                        break;

                    case ControlCommandType.noOp:
                        break;

                    case ControlCommandType.duplicate:
                        state.pushEvaluationStack(state.peekEvaluationStack());
                        break;

                    case ControlCommandType.popEvaluatedValue:
                        state.popEvaluationStack();
                        break;

                    case ControlCommandType.popFunction:
                    case ControlCommandType.popTunnel:
                        var popType = evalCommand.commandType == ControlCommandType.popFunction
                            ? PushPopType.function
                            : PushPopType.tunnel;

                        // Tunnel onwards is allowed to specify an optional override
                        // divert to go to immediately after returning: ->-> target
                        DivertTargetValue? overrideTunnelReturnTarget;
                        if (popType == PushPopType.tunnel) {
                            var popped = state.popEvaluationStack();
                            overrideTunnelReturnTarget = popped as DivertTargetValue;
                            if (overrideTunnelReturnTarget == null) {
                                storyAssert(popped is RuntimeVoid, "Expected void if ->-> doesn't override target");
                            }
                        }

                        if (state.tryExitFunctionEvaluationFromGame()) {
                            break;
                        } else if (state.callStack.currentElement.type != popType || !state.callStack.canPop) {
                            var names = <PushPopType, String>{
                                PushPopType.function: "function return statement (~ return)",
                                PushPopType.tunnel: "tunnel onwards statement (->->)"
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
                                state.divertedPointer = pointerAtPath(overrideTunnelReturnTarget.targetPath);
                            }
                        }
                        break;

                    case ControlCommandType.beginString:
                        state.pushToOutputStream(evalCommand);
                        storyAssert(state.inExpressionEvaluation == true, "Expected to be in an expression when evaluating a string");
                        state.inExpressionEvaluation = false;
                        break;

                    case ControlCommandType.beginTag:
                        state.pushToOutputStream(evalCommand);
                        break;

                    case ControlCommandType.endTag:
                        // EndTag has 2 modes:
                        //  - When in string evaluation (for choices)
                        //  - Normal
                        if (state.inStringEvaluation) {
                            var contentStackForTag = <RuntimeObject>[];
                            int outputCountConsumed = 0;

                            for (int i = state.outputStream.length - 1; i >= 0; --i) {
                                var obj = state.outputStream[i];
                                outputCountConsumed++;

                                var command = obj as ControlCommand;
                                if (command != null) {
                                    if (command.commandType == ControlCommandType.beginTag) {
                                        break;
                                    } else {
                                        error("Unexpected ControlCommand while extracting tag from choice");
                                        break;
                                    }
                                }

                                if (obj is StringValue) {
                                    contentStackForTag.add(obj);
                                }
                            }

                            // Consume the content that was produced for this string
                            state.popFromOutputStream(outputCountConsumed);

                            var sb = StringBuffer();
                            for (var strVal in contentStackForTag) {
                                sb.write((strVal as StringValue).value);
                            }

                            var choiceTag = Tag(state.cleanOutputWhitespace(sb.toString()));

                            // Pushing to the evaluation stack means it gets picked up
                            // when a Choice is generated from the next Choice Point.
                            state.pushEvaluationStack(choiceTag);
                        } else {
                            state.pushToOutputStream(evalCommand);
                        }
                        break;

                    case ControlCommandType.endString:
                        // Since we're iterating backward through the content,
                        // build a stack so that when we build the string,
                        // it's in the right order
                        var contentStackForString = <RuntimeObject>[];
                        var contentToRetain = <RuntimeObject>[];

                        int outputCountConsumed = 0;
                        for (int i = state.outputStream.length - 1; i >= 0; --i) {
                            var obj = state.outputStream[i];
                            outputCountConsumed++;

                            var command = obj as ControlCommand;
                            if (command != null && command.commandType == ControlCommandType.beginString) {
                                break;
                            }

                            if (obj is Tag) {
                                contentToRetain.add(obj);
                            }

                            if (obj is StringValue) {
                                contentStackForString.add(obj);
                            }
                        }

                        // Consume the content that was produced for this string
                        state.popFromOutputStream(outputCountConsumed);

                        // Rescue the tags that we want actually to keep on the output stack
                        // rather than consume as part of the string we're building.
                        for (var rescuedTag in contentToRetain) {
                            state.pushToOutputStream(rescuedTag);
                        }

                        // Build string out of the content we collected
                        var sb = StringBuffer();
                        for (var c in contentStackForString) {
                            sb.write(c.toString());
                        }

                        // Return to expression evaluation (from content mode)
                        state.inExpressionEvaluation = true;
                        state.pushEvaluationStack(StringValue(sb.toString()));
                        break;

                    case ControlCommandType.choiceCount:
                        var choiceCount = state.generatedChoices.length;
                        state.pushEvaluationStack(IntValue(choiceCount));
                        break;

                    case ControlCommandType.turns:
                        state.pushEvaluationStack(IntValue(state.currentTurnIndex + 1));
                        break;

                    case ControlCommandType.turnsSince:
                    case ControlCommandType.readCount:
                case ControlCommandType.duplicate:
                    state.pushEvaluationStack(state.peekEvaluationStack());
                    break;

                case ControlCommandType.popEvaluatedValue:
                    state.popEvaluationStack();
                    break;

                case ControlCommandType.popFunction:
                case ControlCommandType.popTunnel:
                    var popType = evalCommand.commandType == ControlCommandType.popFunction
                        ? PushPopType.function
                        : PushPopType.tunnel;

                    // Tunnel onwards is allowed to specify an optional override
                    // divert to go to immediately after returning: ->-> target
                    DivertTargetValue? overrideTunnelReturnTarget;
                    if (popType == PushPopType.tunnel) {
                        var popped = state.popEvaluationStack();
                        overrideTunnelReturnTarget = popped as DivertTargetValue;
                        if (overrideTunnelReturnTarget == null) {
                            storyAssert(popped is RuntimeVoid, "Expected void if ->-> doesn't override target");
                        }
                    }

                    if (state.tryExitFunctionEvaluationFromGame()) {
                        break;
                    } else if (state.callStack.currentElement.type != popType || !state.callStack.canPop) {
                        var names = <PushPopType, String>{
                            PushPopType.function: "function return statement (~ return)",
                            PushPopType.tunnel: "tunnel onwards statement (->->)"
                        };

                        var expected = names[state.callStack.currentElement.type];
                        if (!state.callStack.canPop) {
                            expected = "end of flow (-> END or choice)";
                        }

                        var errorMsg = "Found ${names[popType]}, when expected $expected";
                        error(errorMsg);
                    } else {
                        state.popCallstack();

                        // Does tunnel onwards override by diverting to a new ->-> target?
                        if (overrideTunnelReturnTarget != null) {
                            state.divertedPointer = pointerAtPath(overrideTunnelReturnTarget.targetPath);
                        }
                    }
                    break;

                case ControlCommandType.beginString:
                    state.pushToOutputStream(evalCommand);

                    storyAssert(state.inExpressionEvaluation == true, "Expected to be in an expression when evaluating a string");
                    state.inExpressionEvaluation = false;
                    break;

                // Leave it to story.currentText and story.currentTags to sort out the text from the tags
                // This is mostly because we can't always rely on the existence of EndTag, and we don't want
                // to try and flatten dynamic tags to strings every time \n is pushed to output
                case ControlCommandType.beginTag:
                    state.pushToOutputStream(evalCommand);
                    break;

                case ControlCommandType.endTag: {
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

                            var command = obj as ControlCommand?;
                            if (command != null) {
                                if (command.commandType == ControlCommandType.beginTag) {
                                    break;
                                } else {
                                    error("Unexpected ControlCommand while extracting tag from choice");
                                    break;
                                }
                            }

                            if (obj is StringValue) {
                                contentStackForTag.add(obj);
                            }
                        }

                        // Consume the content that was produced for this string
                        state.popFromOutputStream(outputCountConsumed);

                        var sb = StringBuffer();
                        for (var strVal in contentStackForTag) {
                            sb.write((strVal as StringValue).value);
                        }

                        var choiceTag = Tag(state.cleanOutputWhitespace(sb.toString()));

                        // Pushing to the evaluation stack means it gets picked up
                        // when a Choice is generated from the next Choice Point.
                        state.pushEvaluationStack(choiceTag);
                    }
                    // Otherwise! Simply push EndTag, so that in the output stream we
                    // have a structure of: [BeginTag, "the tag content", EndTag]
                    else {
                        state.pushToOutputStream(evalCommand);
                    }
                    break;
                }


                // Dynamic strings and tags are built in the same way
                case ControlCommandType.endString: {
                    // Since we're iterating backward through the content,
                    // build a stack so that when we build the string,
                    // it's in the right order
                    var contentStackForString = <RuntimeObject>[];
                    var contentToRetain = <RuntimeObject>[];

                    int outputCountConsumed = 0;
                    for (int i = state.outputStream.length - 1; i >= 0; --i) {
                        var obj = state.outputStream[i];

                        outputCountConsumed++;

                        var command = obj as ControlCommand?;
                        if (command != null && command.commandType == ControlCommandType.beginString) {
                            break;
                        }

                        if (obj is Tag) {
                            contentToRetain.add(obj);
                        }

                        if (obj is StringValue) {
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
                    for (var c in contentStackForString) {
                        sb.write(c.toString());
                    }

                    // Return to expression evaluation (from content mode)
                    state.inExpressionEvaluation = true;
                    state.pushEvaluationStack(StringValue(sb.toString()));
                    break;
                }

                case ControlCommandType.choiceCount:
                    var choiceCount = state.generatedChoices.length;
                    state.pushEvaluationStack(IntValue(choiceCount));
                    break;

                case ControlCommandType.turns:
                    state.pushEvaluationStack(IntValue(state.currentTurnIndex + 1));
                    break;

                case ControlCommandType.turnsSince:
                case ControlCommandType.readCount:
                    var target = state.popEvaluationStack();
                    if (!(target is DivertTargetValue)) {
                        String extraNote = "";
                        if (target is IntValue) {
                            extraNote = ". Did you accidentally pass a read count ('knot_name') instead of a target ('-> knot_name')?";
                        }
                        error("TURNS_SINCE expected a divert target (knot, stitch, label name), but saw $target$extraNote");
                        break;
                    }

                    var divertTarget = target as DivertTargetValue;
                    var container = contentAtPath(divertTarget.targetPath).correctObj as RuntimeContainer;

                    int eitherCount;
                    if (container != null) {
                        if (evalCommand.commandType == ControlCommandType.turnsSince) {
                            eitherCount = state.turnsSinceForContainer(container);
                        } else {
                            eitherCount = state.visitCountForContainer(container);
                        }
                    } else {
                        if (evalCommand.commandType == ControlCommandType.turnsSince) {
                            eitherCount = -1; // turn count, default to never/unknown
                        } else {
                            eitherCount = 0; // visit count, assume 0 to default to allowing entry
                        }

                        warning("Failed to find container for ${evalCommand.toString()} lookup at ${divertTarget.targetPath.toString()}");
                    }

                    state.pushEvaluationStack(IntValue(eitherCount));
                    break;

                case ControlCommandType.random: {
                    var maxInt = state.popEvaluationStack() as IntValue;
                    var minInt = state.popEvaluationStack() as IntValue;

                    if (minInt == null) {
                        error("Invalid value for minimum parameter of RANDOM(min, max)");
                    }

                    if (maxInt == null) {
                        error("Invalid value for maximum parameter of RANDOM(min, max)");
                    }

                    // +1 because it's inclusive of min and max, for e.g. RANDOM(1,6) for a dice roll.
                    int randomRange;
                    try {
                        randomRange = maxInt.value - minInt.value + 1;
                    } catch (e) {
                        randomRange = 0x7fffffff; // int.MaxValue equivalent
                        error("RANDOM was called with a range that exceeds the size that ink numbers can use.");
                    }
                    if (randomRange <= 0) {
                        error("RANDOM was called with minimum as ${minInt.value} and maximum as ${maxInt.value}. The maximum must be larger");
                    }

                    var resultSeed = state.storySeed + state.previousRandom;
                    var random = Random(resultSeed);

                    var nextRandom = random.nextInt(0x7fffffff);
                    var chosenValue = (nextRandom % randomRange) + minInt.value;
                    state.pushEvaluationStack(IntValue(chosenValue));

                    // Next random number (rather than keeping the Random object around)
                    state.previousRandom = nextRandom;
                    break;
                }

                case ControlCommandType.seedRandom:
                    var seed = state.popEvaluationStack() as IntValue;
                    if (seed == null) {
                        error("Invalid value passed to SEED_RANDOM");
                    }

                    // Story seed affects both RANDOM and shuffle behaviour
                    state.storySeed = seed.value;
                    state.previousRandom = 0;

                    // SEED_RANDOM returns nothing.
                    state.pushEvaluationStack(RuntimeVoid());
                    break;

                case ControlCommandType.visitIndex:
                    var count = state.visitCountForContainer(state.currentPointer.container) - 1; // index not count
                    state.pushEvaluationStack(IntValue(count));
                    break;

                case ControlCommandType.sequenceShuffleIndex:
                    var shuffleIndex = nextSequenceShuffleIndex();
                    state.pushEvaluationStack(IntValue(shuffleIndex));
                    break;

                case ControlCommandType.startThread:
                    // Handled in main step function
                    break;

                case ControlCommandType.done:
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
                        state.currentPointer = Pointer.null;
                    }
                    break;

                // Force flow to end completely
                case ControlCommandType.end:
                    state.forceEnd();
                    break;

                case ControlCommandType.listFromInt:
                    var intVal = state.popEvaluationStack() as IntValue;
                    var listNameVal = state.popEvaluationStack() as StringValue;

                    if (intVal == null) {
                        throw StoryException("Passed non-integer when creating a list element from a numerical value.");
                    }

                    ListValue? generatedListValue;

                    ListDefinition? foundListDef;
                    if (listDefinitions.tryListGetDefinition(listNameVal.value, foundListDef)) {
                        InkListItem? foundItem;
                        if (foundListDef.tryGetItemWithValue(intVal.value, foundItem)) {
                            generatedListValue = ListValue(foundItem, intVal.value);
                        }
                    } else {
                        throw StoryException("Failed to find LIST called ${listNameVal.value}");
                    }

                    if (generatedListValue == null) {
                        generatedListValue = ListValue();
                    }

                    state.pushEvaluationStack(generatedListValue);
                    break;

                case ControlCommandType.listRange: {
                    var max = state.popEvaluationStack() as Value;
                    var min = state.popEvaluationStack() as Value;
                    var targetList = state.popEvaluationStack() as ListValue;

                    if (targetList == null || min == null || max == null) {
                        throw StoryException("Expected list, minimum and maximum for LIST_RANGE");
                    }

                    var result = targetList.value.listWithSubRange(min.valueObject, max.valueObject);
                    state.pushEvaluationStack(ListValue(result));
                    break;
                }

                case ControlCommandType.listRandom: {
                    var listVal = state.popEvaluationStack() as ListValue;
                    if (listVal == null) {
                        throw StoryException("Expected list for LIST_RANDOM");
                    }

                    var list = listVal.value;
                    InkList? newList;

                    // List was empty: return empty list
                    if (list.count == 0) {
                        newList = InkList();
                    }
                    // Non-empty source list
                    else {
                        // Generate a random index for the element to take
                        var resultSeed = state.storySeed + state.previousRandom;
                        var random = Random(resultSeed);

                        var nextRandom = random.next();
                        var listItemIndex = nextRandom % list.count;

                        // Iterate through to get the random element
                        var listEnumerator = list.getEnumerator();
                        for (var i = 0; i <= listItemIndex; i++) {
                            listEnumerator.moveNext();
                        }
                        var randomItem = listEnumerator.current;

                        // Origin list is simply the origin of the one element
                        newList = InkList(randomItem.key.originName, this);
                        newList.add(randomItem.key, randomItem.value);

                        state.previousRandom = nextRandom;
                    }

                    state.pushEvaluationStack(ListValue(newList));
                    break;
                }

                default:
                    error("unhandled ControlCommand: $evalCommand");
                    break;
                }

                return true;
            }

            // Variable assignment
            else if (contentObj is VariableAssignment) {
                var varAss = contentObj as VariableAssignment;
                var assignedVal = state.popEvaluationStack();

                // When in temporary evaluation, don't create new variables purely within
                // the temporary context, but attempt to create them globally
                //var prioritiseHigherInCallStack = _temporaryEvaluationContainer != null;

                state.variablesState.assign(varAss, assignedVal);

                return true;
            }

            // Variable reference
            else if (contentObj is VariableReference) {
                var varRef = contentObj as VariableReference;
                RuntimeObject? foundValue;

                // Explicit read count value
                if (varRef.pathForCount != null) {
                    var container = varRef.containerForCount;
                    int count = state.visitCountForContainer(container);
                    foundValue = IntValue(count);
                }
                // Normal variable reference
                else {
                    foundValue = state.variablesState.getVariableWithName(varRef.name);

                    if (foundValue == null) {
                        warning("Variable not found: '${varRef.name}'. Using default value of 0 (false). This can happen with temporary variables if the declaration hasn't yet been hit. Globals are always given a default value on load if a value doesn't exist in the save state.");
                        foundValue = IntValue(0);
                    }
                }

                state.pushEvaluationStack(foundValue);
                return true;
            }

            // Native function call
            else if (contentObj is NativeFunctionCall) {
                var func = contentObj as NativeFunctionCall;
                var funcParams = state.popEvaluationStack(func.numberOfParameters);
                var result = func.call(funcParams);
                state.pushEvaluationStack(result);
                return true;
            }

            // No control content, must be ordinary content
            return false;
        }


        /// Change the current position of the story to the given path. From here you can
        /// call Continue() to evaluate the next line.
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
        /// discarded. This is different from the behaviour of ChooseChoiceIndex, which
        /// will always keep the callstack, since the choices are known to come from the
        /// correct state, and known their source thread.
        ///
        /// You have the option of passing false to the resetCallstack parameter if you
        /// don't want this behaviour, and will leave any active threads, tunnels or
        /// function calls in-tact.
        ///
        /// This is potentially dangerous! If you're in the middle of a tunnel,
        /// it'll redirect only the inner-most tunnel, meaning that when you tunnel-return
        /// using '->->', it'll return to where you were before. This may be what you
        /// want though. However, if you're in the middle of a function, ChoosePathString
        /// will throw an exception.
        ///
        /// [path] A dot-separted path string, as specified above.
        /// [resetCallstack] Whether to reset the callstack first (see summary description).
        /// [arguments] Optional set of arguments to pass, if path is to a knot that takes them.
        void choosePathString(String path, {bool resetCallstack = true, List<RuntimeObject>? arguments}) {
            ifAsyncWeCant("call choosePathString right now");
            if (onChoosePathString != null) onChoosePathString(path, arguments);
            if (resetCallstack) {
                resetCallstack();
            } else {
                // ChoosePathString is potentially dangerous since you can call it when the stack is
                // pretty much in any state. Let's catch one of the worst offenders.
                if (state.callStack.currentElement.type == PushPopType.function) {
                    String funcDetail = "";
                    var container = state.callStack.currentElement.currentPointer.container;
                    if (container != null) {
                        funcDetail = "(${container.path.toString()}) ";
                    }
                    throw Exception("Story was running a function $funcDetail when you called choosePathString($path) - this is almost certainly not what you want! Full stack trace: \n${state.callStack.callStackTrace}");
                }
            }

            state.passArgumentsToEvaluationStack(arguments);
            choosePath(Path.fromComponentsString(path));
        }

        void ifAsyncWeCant(String activityStr) {
            if (_asyncContinueActive) {
                throw Exception("Can't $activityStr. Story is in the middle of a ContinueAsync(). Make more ContinueAsync() calls or a single Continue() call beforehand.");
            }
        }

        void choosePath(Path p, {bool incrementingTurnIndex = true}) {
            state.setChosenPath(p, incrementingTurnIndex);

            // Take a note of newly visited containers for read counts etc
            _visitChangedContainersDueToDivert();
        }


        /// Chooses the Choice from the currentChoices list with the given
        /// index. Internally, this sets the current content path to that
        /// pointed to by the Choice, ready to continue story evaluation.
        void chooseChoiceIndex(int choiceIdx) {
            var choices = currentChoices;
            storyAssert(choiceIdx >= 0 && choiceIdx < choices.length, "choice out of range");

            // Replace callstack with the one from the thread at the choosing point,
            // so that we can jump into the right place in the flow.
            // This is important in case the flow was forked by a new thread, which
            // can create multiple leading edges for the story, each of
            // which has its own context.
            var choiceToChoose = choices[choiceIdx];
            onMakeChoice?.call(choiceToChoose);
            state.callStack.currentThread = choiceToChoose.threadAtGeneration;

            choosePath(choiceToChoose.targetPath);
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


        /// Evaluates a function defined in ink.
        ///
        /// Returns the return value as returned from the ink function with `~ return myValue`, or null if nothing is returned.
        ///
        /// [functionName] The name of the function as declared in ink.
        /// [arguments] The arguments that the ink function takes, if any. Note that we don't (can't) do any validation on the number of arguments right now, so make sure you get it right!
        dynamic evaluateFunction(String functionName, [List<dynamic>? arguments]) {
            String? _;
            return evaluateFunctionWithTextOutput(functionName, _, arguments);
        }


        /// Evaluates a function defined in ink, and gathers the possibly multi-line text as generated by the function.
        /// This text output is any text written as normal content within the function, as opposed to the return value, as returned with `~ return`.
        ///
        /// Returns the return value as returned from the ink function with `~ return myValue`, or null if nothing is returned.
        ///
        /// [functionName] The name of the function as declared in ink.
        /// [textOutput] The text content produced by the function via normal ink, if any.
        /// [arguments] The arguments that the ink function takes, if any. Note that we don't (can't) do any validation on the number of arguments right now, so make sure you get it right!
        dynamic evaluateFunctionWithTextOutput(String functionName, String? textOutput, [List<dynamic>? arguments]) {
            onEvaluateFunction?.call(functionName, arguments);
            ifAsyncWeCant("evaluate a function");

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
            textOutput = stringOutput.toString();

            // Restore the output stream in case this was called
            // during main story evaluation.
            state.resetOutput(outputStreamBefore);

            // Finish evaluation, and see whether anything was produced
            var result = state.completeFunctionEvaluationFromGame();
            onCompleteEvaluateFunction?.call(functionName, arguments, textOutput, result);
            return result;
        }

        // Evaluate a "hot compiled" piece of ink content, as used by the REPL-like
        // CommandLinePlayer.
        RuntimeObject evaluateExpression(RuntimeContainer exprContainer) {
            int startCallStackHeight = state.callStack.elements.length;

            state.callStack.push(PushPopType.tunnel);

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


        /// An ink file can provide a fallback functions for when when an EXTERNAL has been left
        /// unbound by the client, and the fallback function will be called instead. Useful when
        /// testing a story in playmode, when it's not possible to write a client-side C# external
        /// function, but you don't want it to fail to run.
        bool allowExternalFunctionFallbacks = false;


        /// Try to get a reference to an external function. This was originally exposed for the
        /// Ink-Unity integration plugin so that the inspector can list them.
        bool tryGetExternalFunction(String functionName, ExternalFunction? externalFunction) {
            ExternalFunctionDef? externalFunctionDef;
            if (_externals.tryGetValue(functionName, externalFunctionDef)) {
                externalFunction = externalFunctionDef.function;
                return true;
            } else {
                externalFunction = null;
                return false;
            }
        }


        void callExternalFunction(String funcName, int numberOfArguments) {
            ExternalFunctionDef? funcDef;
            RuntimeContainer? fallbackFunctionContainer;

            var foundExternal = _externals.tryGetValue(funcName, funcDef);

            if (foundExternal && !funcDef!.lookaheadSafe && state.inStringEvaluation) {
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
                // _stateSnapshotAtLastNewline having a value, leaving the evaluation stack
                // without a return value on it. When the if-statement tried to pop a value,
                // the evaluation stack would be empty, and there would be an exception.
                //
                // The snapshot rewinding code is only designed to work when outside of
                // string generation code (there's a check for that in the snapshot rewinding code),
                // hence these things are incompatible, you can't have unsafe functions that
                // cause snapshot rewinding in the middle of string generation.
                //
                error("External function $funcName could not be called because 1) it wasn't marked as lookaheadSafe when BindExternalFunction was called and 2) the story is in the middle of string generation, either because choice text is being generated, or because you have ink like \"hello {func()}\". You can work around this by generating the result of your function into a temporary variable before the string or choice gets generated: ~ temp x = $funcName()");
                return;
            }

            // Should this function break glue? Abort run if we've already seen a newline.
            // Set a bool to tell it to restore the snapshot at the end of this instruction.
            if (foundExternal && !funcDef!.lookaheadSafe && _stateSnapshotAtLastNewline != null) {
                _sawLookaheadUnsafeFunctionAfterNewline = true;
                return;
            }

            // Try to use fallback function?
            if (!foundExternal) {
                if (allowExternalFunctionFallbacks) {
                    fallbackFunctionContainer = knotContainerWithName(funcName);
                    storyAssert(fallbackFunctionContainer != null, "Trying to call EXTERNAL function '$funcName' which has not been bound, and fallback ink function could not be found.");

                    // Divert direct into fallback function and we're done
                    state.callStack.push(
                        PushPopType.function,
                        outputStreamLengthWithPushed: state.outputStream.length
                    );
                    state.divertedPointer = Pointer.startOf(fallbackFunctionContainer);
                    return;
                } else {
                    storyAssert(false, "Trying to call EXTERNAL function '$funcName' which has not been bound (and ink fallbacks disabled).");
                }
            }

            // Pop arguments
            var arguments = <dynamic>[];
            for (var i = 0; i < numberOfArguments; ++i) {
                var poppedObj = state.popEvaluationStack() as Value;
                var valueObj = poppedObj.valueObject;
                arguments.add(valueObj);
            }

            // Reverse arguments from the order they were popped,
            // so they're the right way round again.
            arguments.reversed;

            // Run the function!
            var funcResult = funcDef!.function(arguments.toList());

            // Convert return value (if any) to the a type that the ink engine can use
            RuntimeObject? returnObj;
            if (funcResult != null) {
                returnObj = AbstractValue.create(funcResult);
                storyAssert(returnObj != null, "Could not create ink value from returned object of type ${funcResult.runtimeType}");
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
        /// to be performed in game code when this function is called.</param>
        void bindExternalFunctionGeneral(String funcName, ExternalFunction func, {bool lookaheadSafe = true}) {
            ifAsyncWeCant("bind an external function");
            storyAssert(!_externals.containsKey(funcName), "Function '$funcName' has already been bound.");
            _externals[funcName] = ExternalFunctionDef(
                function: func,
                lookaheadSafe: lookaheadSafe
            );
        }

        dynamic tryCoerce<T>(dynamic value) {
            if (value == null) {
                return null;
            }

            if (value is T) {
                return value;
            }

            if (value is double && T == int) {
                int intVal = (value as double).round();
                return intVal;
            }

            if (value is int && T == double) {
                double doubleVal = (value as int).toDouble();
                return doubleVal;
            }

            if (value is int && T == bool) {
                int intVal = value as int;
                return intVal != 0;
            }

            if (value is bool && T == int) {
                bool boolVal = value as bool;
                return boolVal ? 1 : 0;
            }

            if (T == String) {
                return value.toString();
            }

            storyAssert(false, "Failed to cast ${value.runtimeType} to $T");

            return null;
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
        void bindExternalFunction(String funcName, dynamic Function() func, {bool lookaheadSafe = false}) {
            storyAssert(func != null, "Can't bind a null function");

            bindExternalFunctionGeneral(funcName, (List<RuntimeObject> args) {
                storyAssert(args.length == 0, "External function expected no arguments");
                return func();
            }, lookaheadSafe);
        }


        /// Bind a C# Action to an ink EXTERNAL function declaration.
        ///
        /// [funcName] EXTERNAL ink function name to bind to.
        /// [act] The C# action to bind.
        /// [lookaheadSafe] The ink engine often evaluates further
        /// than you might expect beyond the current line just in case it sees
        /// glue that will cause the two lines to become one. In this case it's
        /// possible that a function can appear to be called twice instead of
        /// just once, and earlier than you expect. If it's safe for your
        /// function to be called in this way (since the result and side effect
        /// of the function will not change), then you can pass 'true'.
        /// Usually, you want to pass 'false', especially if you want some action
        /// to be performed in game code when this function is called.
        void bindExternalFunction(String funcName, void Function() act, {bool lookaheadSafe = false}) {
            storyAssert(act != null, "Can't bind a null function");

            bindExternalFunctionGeneral(funcName, (List<RuntimeObject> args) {
                storyAssert(args.length == 0, "External function expected no arguments");
                act();
                return null;
            }, lookaheadSafe);
        }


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
        void bindExternalFunction<T>(String funcName, T Function(T) func, {bool lookaheadSafe = false}) {
            storyAssert(func != null, "Can't bind a null function");

            bindExternalFunctionGeneral(funcName, (List<RuntimeObject> args) {
                storyAssert(args.length == 1, "External function expected one argument");
                return func(tryCoerce<T>(args[0]));
            }, lookaheadSafe);
        }


        /// Bind a C# action to an ink EXTERNAL function declaration.
        ///
        /// [funcName] EXTERNAL ink function name to bind to.
        /// [act] The C# action to bind.
        /// <param name="lookaheadSafe">The ink engine often evaluates further
        /// than you might expect beyond the current line just in case it sees
        /// glue that will cause the two lines to become one. In this case it's
        /// possible that a function can appear to be called twice instead of
        /// just once, and earlier than you expect. If it's safe for your
        /// function to be called in this way (since the result and side effect
        /// of the function will not change), then you can pass 'true'.
        /// Usually, you want to pass 'false', especially if you want some action
        /// to be performed in game code when this function is called.
        void bindExternalFunction<T>(String funcName, void Function(T) act, {bool lookaheadSafe = false}) {
            storyAssert(act != null, "Can't bind a null function");

            bindExternalFunctionGeneral(funcName, (List<RuntimeObject> args) {
                storyAssert(args.length == 1, "External function expected one argument");
                act(tryCoerce<T>(args[0]));
                return null;
            }, lookaheadSafe);
        }



        /// Bind a C# function to an ink EXTERNAL function declaration.
        ///
        /// [funcName] EXTERNAL ink function name to bind to.
        /// [func] The C# function to bind.
        /// <param name="lookaheadSafe">The ink engine often evaluates further
        /// than you might expect beyond the current line just in case it sees
        /// glue that will cause the two lines to become one. In this case it's
        /// possible that a function can appear to be called twice instead of
        /// just once, and earlier than you expect. If it's safe for your
        /// function to be called in this way (since the result and side effect
        /// of the function will not change), then you can pass 'true'.
        /// Usually, you want to pass 'false', especially if you want some action
        /// to be performed in game code when this function is called.
        void bindExternalFunction<T1, T2>(String funcName, T1 Function(T1, T2) func, {bool lookaheadSafe = false}) {
            storyAssert(func != null, "Can't bind a null function");

            bindExternalFunctionGeneral(funcName, (List<RuntimeObject> args) {
                storyAssert(args.length == 2, "External function expected two arguments");
                return func(
                    tryCoerce<T1>(args[0]),
                    tryCoerce<T2>(args[1])
                );
            }, lookaheadSafe);
        }


        /// Bind a C# action to an ink EXTERNAL function declaration.
        ///
        /// [funcName] EXTERNAL ink function name to bind to.
        /// [act] The C# action to bind.
        /// [lookaheadSafe] The ink engine often evaluates further
        /// than you might expect beyond the current line just in case it sees
        /// glue that will cause the two lines to become one. In this case it's
        /// possible that a function can appear to be called twice instead of
        /// just once, and earlier than you expect. If it's safe for your
        /// function to be called in this way (since the result and side effect
        /// of the function will not change), then you can pass 'true'.
        /// Usually, you want to pass 'false', especially if you want some action
        /// to be performed in game code when this function is called.
        void bindExternalFunction<T1, T2>(String funcName, void Function(T1, T2) act, {bool lookaheadSafe = false}) {
            storyAssert(act != null, "Can't bind a null function");

            bindExternalFunctionGeneral(funcName, (List<RuntimeObject> args) {
                storyAssert(args.length == 2, "External function expected two arguments");
                act(
                    tryCoerce<T1>(args[0]),
                    tryCoerce<T2>(args[1])
                );
                return null;
            }, lookaheadSafe);
        }


        /// Bind a C# function to an ink EXTERNAL function declaration.
        ///
        /// [funcName] EXTERNAL ink function name to bind to.
        /// [func] The C# function to bind.
        /// <param name="lookaheadSafe">The ink engine often evaluates further
        /// than you might expect beyond the current line just in case it sees
        /// glue that will cause the two lines to become one. In this case it's
        /// possible that a function can appear to be called twice instead of
        /// just once, and earlier than you expect. If it's safe for your
        /// function to be called in this way (since the result and side effect
        /// of the function will not change), then you can pass 'true'.
        /// Usually, you want to pass 'false', especially if you want some action
        /// to be performed in game code when this function is called.
        void bindExternalFunction<T1, T2, T3>(String funcName, RuntimeObject Function(T1, T2, T3) func, {bool lookaheadSafe = false}) {
            storyAssert(func != null, "Can't bind a null function");

            bindExternalFunctionGeneral(funcName, (List<RuntimeObject> args) {
                storyAssert(args.length == 3, "External function expected three arguments");
                return func(
                    tryCoerce<T1>(args[0]),
                    tryCoerce<T2>(args[1]),
                    tryCoerce<T3>(args[2])
                );
            }, lookaheadSafe);
        }


        /// Bind a C# action to an ink EXTERNAL function declaration.
        ///
        /// [funcName] EXTERNAL ink function name to bind to.
        /// [act] The C# action to bind.
        /// <param name="lookaheadSafe">The ink engine often evaluates further
        /// than you might expect beyond the current line just in case it sees
        /// glue that will cause the two lines to become one. In this case it's
        /// possible that a function can appear to be called twice instead of
        /// just once, and earlier than you expect. If it's safe for your
        /// function to be called in this way (since the result and side effect
        /// of the function will not change), then you can pass 'true'.
        /// Usually, you want to pass 'false', especially if you want some action
        /// to be performed in game code when this function is called.
        void bindExternalFunction<T1, T2, T3>(String funcName, void Function(T1, T2, T3) act, {bool lookaheadSafe = false}) {
            storyAssert(act != null, "Can't bind a null function");

            bindExternalFunctionGeneral(funcName, (List<RuntimeObject> args) {
                storyAssert(args.length == 3, "External function expected three arguments");
                act(
                    tryCoerce<T1>(args[0]),
                    tryCoerce<T2>(args[1]),
                    tryCoerce<T3>(args[2])
                );
                return null;
            }, lookaheadSafe);
        }


        /// Bind a C# function to an ink EXTERNAL function declaration.
        ///
        /// [funcName] EXTERNAL ink function name to bind to.
        /// [func] The C# function to bind.
        /// <param name="lookaheadSafe">The ink engine often evaluates further
        /// than you might expect beyond the current line just in case it sees
        /// glue that will cause the two lines to become one. In this case it's
        /// possible that a function can appear to be called twice instead of
        /// just once, and earlier than you expect. If it's safe for your
        /// function to be called in this way (since the result and side effect
        /// of the function will not change), then you can pass 'true'.
        /// Usually, you want to pass 'false', especially if you want some action
        /// to be performed in game code when this function is called.
        void bindExternalFunction<T1, T2, T3, T4>(String funcName, RuntimeObject Function(T1, T2, T3, T4) func, {bool lookaheadSafe = false}) {
            storyAssert(func != null, "Can't bind a null function");

            bindExternalFunctionGeneral(funcName, (List<RuntimeObject> args) {
                storyAssert(args.length == 4, "External function expected four arguments");
                return func(
                    tryCoerce<T1>(args[0]),
                    tryCoerce<T2>(args[1]),
                    tryCoerce<T3>(args[2]),
                    tryCoerce<T4>(args[3])
                );
            }, lookaheadSafe);
        }


        /// Bind a C# action to an ink EXTERNAL function declaration.
        ///
        /// [funcName] EXTERNAL ink function name to bind to.
        /// [act] The C# action to bind.
        /// [lookaheadSafe] The ink engine often evaluates further
        /// than you might expect beyond the current line just in case it sees
        /// glue that will cause the two lines to become one. In this case it's
        /// possible that a function can appear to be called twice instead of
        /// just once, and earlier than you expect. If it's safe for your
        /// function to be called in this way (since the result and side effect
        /// of the function will not change), then you can pass 'true'.
        /// Usually, you want to pass 'false', especially if you want some action
        /// to be performed in game code when this function is called.
        void bindExternalFunction<T1, T2, T3, T4>(String funcName, void Function(T1, T2, T3, T4) act, {bool lookaheadSafe = false}) {
            storyAssert(act != null, "Can't bind a null function");

            bindExternalFunctionGeneral(funcName, (List<RuntimeObject> args) {
                storyAssert(args.length == 4, "External function expected four arguments");
                act(
                    tryCoerce<T1>(args[0]),
                    tryCoerce<T2>(args[1]),
                    tryCoerce<T3>(args[2]),
                    tryCoerce<T4>(args[3])
                );
                return null;
            }, lookaheadSafe);
        }


        /// Remove a binding for a named EXTERNAL ink function.
        void unbindExternalFunction(String funcName) {
            ifAsyncWeCant("unbind an external a function");
            storyAssert(_externals.containsKey(funcName), "Function '$funcName' has not been bound.");
            _externals.remove(funcName);
        }


        /// Check that all EXTERNAL ink functions have a valid bound C# function.
        /// Note that this is automatically called on the first call to Continue().
        void validateExternalBindings() {
            final missingExternals = <String>{};

            validateExternalBindings(_mainContentContainer, missingExternals);
            _hasValidatedExternals = true;

            // No problem! Validation complete
            if (missingExternals.isEmpty) {
                _hasValidatedExternals = true;
            }
            // Error for all missing externals
            else {
                final message = "ERROR: Missing function binding for external${missingExternals.length > 1 ? 's' : ''}: '${missingExternals.join("', '")}' ${allowExternalFunctionFallbacks ? ", and no fallback ink function found." : " (ink fallbacks disabled)"}";

                error(message);
            }
        }

		void validateExternalBindings(RuntimeContainer c, Set<String> missingExternals) {
            for (var innerContent in c.content) {
                var container = innerContent as RuntimeContainer?;
                if (container == null || !container.hasValidName) {
                    validateExternalBindings(innerContent, missingExternals);
                }
            }
            for (var innerKeyValue in c.namedContent.entries) {
                validateExternalBindings(innerKeyValue.value as RuntimeObject, missingExternals);
            }
        }

		void validateExternalBindings(RuntimeObject o, Set<String> missingExternals) {
            var container = o as RuntimeContainer?;
            if (container != null) {
                validateExternalBindings(container, missingExternals);
                return;
            }

            var divert = o as Divert?;
            if (divert != null && divert.isExternal) {
                var name = divert.targetPathString;

                if (!_externals.containsKey(name)) {
                    if (allowExternalFunctionFallbacks) {
                        bool fallbackFound = _mainContentContainer.namedContent.containsKey(name);
                        if (!fallbackFound) {
                            missingExternals.add(name);
                        }
                    } else {
                        missingExternals.add(name);
                    }
                }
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
            ifAsyncWeCant("observe a new variable");

            if (_variableObservers == null) {
                _variableObservers = <String, VariableObserver>{};
            }

            if (!state.variablesState.globalVariableExistsWithName(variableName)) {
                throw Exception("Cannot observe variable '$variableName' because it wasn't declared in the ink story.");
            }

            if (_variableObservers.containsKey(variableName)) {
                _variableObservers[variableName] = observer;
            } else {
                _variableObservers[variableName] = observer;
            }
        }


        /// Convenience function to allow multiple variables to be observed with the same
        /// observer delegate function. See the singular ObserveVariable for details.
        /// The observer will get one call for every variable that has changed.
        ///
        /// [variableNames] The set of variables to observe.
        /// [observer] The delegate function to call when any of the named variables change.
        void observeVariables(List<String> variableNames, VariableObserver observer) {
            for (var varName in variableNames) {
                observeVariable(varName, observer);
            }
        }


        /// Removes the variable observer, to stop getting variable change notifications.
        /// If you pass a specific variable name, it will stop observing that particular one. If you
        /// pass null (or leave it blank, since it's optional), then the observer will be removed
        /// from all variables that it's subscribed to. If you pass in a specific variable name and
        /// null for the the observer, all observers for that variable will be removed.
        ///
        /// [observer] (Optional) The observer to stop observing.
        /// [specificVariableName] (Optional) Specific variable name to stop observing.
        void removeVariableObserver([VariableObserver? observer, String? specificVariableName]) {
            ifAsyncWeCant("remove a variable observer");

            if (_variableObservers == null) {
                return;
            }

            // Remove observer for this specific variable
            if (specificVariableName != null) {
                if (_variableObservers.containsKey(specificVariableName)) {
                    if (observer != null) {
                        _variableObservers[specificVariableName] = observer;
                        if (_variableObservers[specificVariableName] == null) {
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
                    _variableObservers[varName] = observer;
                    if (_variableObservers[varName] == null) {
                        _variableObservers.remove(varName);
                    }
                }
            }
        }

        void variableStateDidChangeEvent(String variableName, RuntimeObject newValueObj) {
            if (_variableObservers == null) {
                return;
            }

            VariableObserver? observers;
            if (_variableObservers.containsKey(variableName)) {
                observers = _variableObservers[variableName];
                if (!(newValueObj is Value)) {
                    throw Exception("Tried to get the value of a variable that isn't a standard type");
                }
                var val = newValueObj as Value;

                observers?.call(variableName, val.valueObject);
            }
        }


        /// Get any global tags associated with the story. These are defined as
        /// hash tags defined at the very top of the story.
        List<String> get globalTags {
            return tagsAtStartOfFlowContainerWithPathString("");
        }


        /// Gets any tags associated with a particular knot or knot.stitch.
        /// These are defined as hash tags defined at the very top of a
        /// knot or stitch.
        ///
        /// [path] The path of the knot or stitch, in the form "knot" or "knot.stitch".
        List<String> tagsForContentAtPath(String path) {
            return tagsAtStartOfFlowContainerWithPathString(path);
        }

        List<String> tagsAtStartOfFlowContainerWithPathString(String pathString) {
            var path = Path.fromComponentsString(pathString);

            // Expected to be global story, knot or stitch
            var flowContainer = contentAtPath(path).container;
            while (true) {
                var firstContent = flowContainer.content[0];
                if (firstContent is RuntimeContainer) {
                    flowContainer = firstContent as RuntimeContainer;
                } else {
                    break;
                }
            }

            // Any initial tag objects count as the "main tags" associated with that story/knot/stitch
            bool inTag = false;
            List<String>? tags;
            for (var c in flowContainer.content) {
                var command = c as ControlCommand?;
                if (command != null) {
                    if (command.commandType == ControlCommandType.beginTag) {
                        inTag = true;
                    } else if (command.commandType == ControlCommandType.endTag) {
                        inTag = false;
                    }
                } else if (inTag) {
                    var str = c as StringValue?;
                    if (str != null) {
                        tags ??= <String>[];
                        tags.add(str.value);
                    } else {
                        error("Tag contained non-text content. Only plain text is allowed when using globalTags or TagsAtContentPath. If you want to evaluate dynamic content, you need to use story.Continue().");
                    }
                } else {
                    // Any other content - we're done
                    // We only recognise initial text-only tags
                    break;
                }
            }

            return tags ?? [];
        }


        /// Useful when debugging a (very short) story, to visualise the state of the
        /// story. Add this call as a watch and open the extended text. A left-arrow mark
        /// will denote the current point of the story.
        /// It's only recommended that this is used on very short debug stories, since
        /// it can end up generate a large quantity of text otherwise.
        String buildStringOfHierarchy() {
            var sb = StringBuffer();

            mainContentContainer.buildStringOfHierarchy(sb, 0, state.currentPointer.resolve());

            return sb.toString();
        }

        String buildStringOfContainer(RuntimeContainer container) {
            var sb = StringBuffer();

            container.buildStringOfHierarchy(sb, 0, state.currentPointer.resolve());

            return sb.toString();
        }

		void _nextContent() {
            // Setting previousContentObject is critical for VisitChangedContainersDueToDivert
            state.previousPointer = state.currentPointer;

            // Divert step?
            if (!state.divertedPointer.isNull) {
                state.currentPointer = state.divertedPointer;
                state.divertedPointer = Pointer.null;

                // Internally uses state.previousContentObject and state.currentContentObject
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

                if (state.callStack.canPop(PushPopType.function)) {
                    // Pop from the call stack
                    state.popCallstack(PushPopType.function);

                    // This pop was due to dropping off the end of a function that didn't return anything,
                    // so in this case, we make sure that the evaluator has something to chomp on if it needs it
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

        bool incrementContentPointer() {
            bool successfulIncrement = true;

            var pointer = state.callStack.currentElement.currentPointer;
            pointer.index++;

            // Each time we step off the end, we fall out to the next container, all the
            // while we're in indexed rather than named content
            while (pointer.index >= pointer.container!.content.length) {
                successfulIncrement = false;

                var nextAncestor = pointer.container!.parent as RuntimeContainer?;
                if (nextAncestor == null) {
                    break;
                }

                var indexInAncestor = nextAncestor.content.indexOf(pointer.container!);
                if (indexInAncestor == -1) {
                    break;
                }

                pointer = Pointer(nextAncestor, indexInAncestor);

                // Increment to next content in outer container
                pointer.index++;

                successfulIncrement = true;
            }

            if (!successfulIncrement) pointer = Pointer.null;

            state.callStack.currentElement.currentPointer = pointer;

            return successfulIncrement;
        }

        bool tryFollowDefaultInvisibleChoice() {
            var allChoices = _state.currentChoices;

            // Is a default invisible choice the ONLY choice?
            var invisibleChoices = allChoices.where((c) => c.isInvisibleDefault).toList();
            if (invisibleChoices.isEmpty || allChoices.length > invisibleChoices.length) {
                return false;
            }

            var choice = invisibleChoices[0];

            // Invisible choice may have been generated on a different thread,
            // in which case we need to restore it before we continue
            state.callStack.currentThread = choice.threadAtGeneration;

            // If there's a chance that this state will be rolled back to before
            // the invisible choice then make sure that the choice thread is
            // left intact, and it isn't re-entered in an old state.
            if (_stateSnapshotAtLastNewline != null) {
                state.callStack.currentThread = state.callStack.forkThread();
            }

            choosePath(choice.targetPath, incrementingTurnIndex: false);

            return true;
        }


        // Note that this is O(n), since it re-evaluates the shuffle indices
        // from a consistent seed each time.
        // TODO: Is this the best algorithm it can be?
        int nextSequenceShuffleIndex() {
            var numElementsIntVal = state.popEvaluationStack() as IntValue;
            if (numElementsIntVal == null) {
                error("expected number of elements in sequence for shuffle index");
                return 0;
            }

            var seqContainer = state.currentPointer.container;

            int numElements = numElementsIntVal.value;

            var seqCountVal = state.popEvaluationStack() as IntValue;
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

        // Throw an exception that gets caught and causes AddError to be called,
        // then exits the flow.
        void error(String message, {bool useEndLineNumber = false}) {
            var e = StoryException(message);
            e.useEndLineNumber = useEndLineNumber;
            throw e;
        }

        void warning(String message) {
            addError(message, isWarning: true);
        }

        void addError(String message, {bool isWarning = false, bool useEndLineNumber = false}) {
            var dm = currentDebugMetadata;

            var errorTypeStr = isWarning ? "WARNING" : "ERROR";

            if (dm != null) {
                int lineNum = useEndLineNumber ? dm.endLineNumber : dm.startLineNumber;
                message = "RUNTIME $errorTypeStr: '${dm.fileName}' line $lineNum: $message";
            } else if (!state.currentPointer.isNull) {
                message = "RUNTIME $errorTypeStr: (${state.currentPointer.path}): $message";
            } else {
                message = "RUNTIME $errorTypeStr: $message";
            }

            state.addError(message, isWarning);

            // In a broken state don't need to know about any other errors.
            if (!isWarning) {
                state.forceEnd();
            }
        }

        void storyAssert(bool condition, [String? message, List<RuntimeObject>? formatParams]) {
            if (!condition) {
                if (message == null) {
                    message = "Story assert";
                }
                if (formatParams != null && formatParams.isNotEmpty) {
                    message = message.format(formatParams);
                }

                throw Exception("$message $currentDebugMetadata");
            }
        }

        DebugMetadata? get currentDebugMetadata {
            DebugMetadata? dm;

            // Try to get from the current path first
            var pointer = state.currentPointer;
            if (!pointer.isNull) {
                dm = pointer.resolve().debugMetadata;
                if (dm != null) {
                    return dm;
                }
            }

            // Move up callstack if possible
            for (int i = state.callStack.elements.length - 1; i >= 0; --i) {
                pointer = state.callStack.elements[i].currentPointer;
                if (!pointer.isNull && pointer.resolve() != null) {
                    dm = pointer.resolve().debugMetadata;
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

        int get currentLineNumber {
            var dm = currentDebugMetadata;
            if (dm != null) {
                return dm.startLineNumber;
            }
            return 0;
        }

        RuntimeContainer get mainContentContainer {
            if (_temporaryEvaluationContainer != null) {
                return _temporaryEvaluationContainer;
            } else {
                return _mainContentContainer;
            }
        }

        RuntimeContainer _mainContentContainer;
        ListDefinitionsOrigin? _listDefinitions;

        Map<String, ExternalFunctionDef> _externals = {};
        Map<String, VariableObserver> _variableObservers = {};
        bool _hasValidatedExternals = false;

        RuntimeContainer? _temporaryEvaluationContainer;

        StoryState _state;

        bool _asyncContinueActive = false;
        StoryState? _stateSnapshotAtLastNewline;
        bool _sawLookaheadUnsafeFunctionAfterNewline = false;

        int _recursiveContinueCount = 0;

        bool _asyncSaving = false;

        Profiler? _profiler;
	}

// ============ASSOCIATED DEFINITIONS============

        // Assumption: prevText is the snapshot where we saw a newline, and we're checking whether we're really done
        //             with that line. Therefore prevText will definitely end in a newline.
        //
        // We take tags into account too, so that a tag following a content line:
        //   Content
        //   # tag
        // ... doesn't cause the tag to be wrongly associated with the content above.
        enum OutputStateChange
        {
        	noChange,
        	extendedBeyondNewline,
        	newlineRemoved
        }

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
        typedef VariableObserver = void Function(String variableName, RuntimeObject newValue);
