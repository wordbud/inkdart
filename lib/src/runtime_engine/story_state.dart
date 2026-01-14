import 'dart:math';

import 'json_serialisation.dart';
import 'pointer.dart';
import 'push_pop.dart';
import 'simple_json.dart';
import 'story.dart';
import 'flow.dart';
import 'call_stack.dart';
import 'tag.dart';
import 'variables_state.dart';
import 'object.dart';
import 'choice.dart';
import 'container.dart';
import 'path.dart';
import 'state_patch.dart';
import 'value.dart';
import 'control_command.dart';
import 'glue.dart';
import 'list_definition.dart';
import 'ink_list.dart';
import 'void.dart';
import '../misc_helpers.dart';

// REMEMBER! REMEMBER! REMEMBER!
// When adding state, update the Copy method, and serialisation.
// REMEMBER! REMEMBER! REMEMBER!

/// All story state information is included in the StoryState class,
/// including global variables, read counts, the pointer to the current
/// point in the story, the call stack (for tunnels, functions, etc),
/// and a few other smaller bits and pieces. You can save the current
/// state using the json serialisation functions ToJson and LoadJson.
class RuntimeStoryState {
  //----------------------------
  // CONSTANTS

  static const String kDefaultFlowName = "DEFAULT_FLOW";

  /// The current version of the state save file JSON-based format.
  //
  // Backward compatible changes since v8:
  // v10: dynamic tags
  // v9:  multi-flows
  static const int kInkSaveStateVersion = 10;
  static const int kMinCompatibleLoadVersion = 8;

  //----------------------------
  // INSTANCE VARIABLES

  /// Callback for when a state is loaded
  Function? onDidLoadState;

  // INK-TODO: Consider removing currentErrors / currentWarnings altogether
  // and relying on client error handler code immediately handling
  // StoryExceptions etc
  // Or is there a specific reason we need to collect potentially multiple
  // errors before throwing/exiting?
  List<String>? currentErrors;
  List<String>? currentWarnings;
  late RuntimeVariablesState variablesState;

  List<RuntimeObject> _evaluationStack = [];
  RuntimePointer divertedPointer;
  int currentTurnIndex = 0;
  int storySeed = 0;
  int previousRandom = 0;
  bool didSafeExit = false;
  final RuntimeStory story;

  String _currentText = '';

  List<String> _currentTags = [];

  List<String> _aliveFlowNames;

  Map<String, int> _visitCounts;
  Map<String, int> _turnIndices;
  bool _outputStreamTextDirty = true;
  bool _outputStreamTagsDirty = true;

  RuntimeStatePatch? _patch;

  RuntimeFlow _currentFlow;
  Map<String, RuntimeFlow>? _namedFlows;

  bool _aliveFlowNamesDirty = true;

  //----------------------------
  // GETTERS & SETTERS

  int get callstackDepth => callStack.depth;

  List<RuntimeObject> get outputStream => _currentFlow.outputStream;

  List<RuntimeChoice> get currentChoices {
    // If we can continue generating text content rather than choices,
    // then we reflect the choice list as being empty, since choices
    // should always come at the end.
    if (canContinue) return <RuntimeChoice>[];
    return _currentFlow.currentChoices;
  }

  List<RuntimeChoice> get generatedChoices {
    return _currentFlow.currentChoices;
  }

  RuntimeCallStack get callStack => _currentFlow.callStack;

  List<RuntimeObject> get evaluationStack => _evaluationStack;

  /// String representation of the location where the story currently is.
  String? get currentPathString {
    var pointer = currentPointer;
    if (pointer.isNull) {
      return null;
    } else {
      final path = pointer.path;
      if (path == null) {
        return null;
      }
      return path.toString();
    }
  }

  /// Get the previous state of currentPathString, which can be helpful
  /// for finding out where the story was before it ended (when the path
  /// string becomes null)
  String? get previousPathString {
    var pointer = previousPointer;
    if (pointer.isNull) {
      return null;
    } else {
      return pointer.path.toString();
    }
  }

  RuntimePointer get currentPointer =>
      callStack.currentElement.currentPointer.copy();
  set currentPointer(RuntimePointer value) =>
      callStack.currentElement.currentPointer = value.copy();

  RuntimePointer get previousPointer =>
      callStack.currentThread.previousPointer.copy();
  set previousPointer(RuntimePointer value) =>
      callStack.currentThread.previousPointer = value.copy();

  bool get canContinue => !currentPointer.isNull && !hasError;

  bool get hasError => currentErrors != null && currentErrors!.isNotEmpty;

  bool get hasWarning => currentWarnings != null && currentWarnings!.isNotEmpty;

  String get currentText {
    if (_outputStreamTextDirty) {
      var sb = StringBuffer();

      bool inTag = false;
      for (var outputObj in outputStream) {
        var textContent = castOrNull<RuntimeStringValue>(outputObj);
        if (!inTag && textContent != null) {
          sb.write(textContent.value);
        } else {
          var controlCommand = castOrNull<RuntimeControlCommand>(outputObj);
          if (controlCommand != null) {
            if (controlCommand.commandType ==
                RuntimeControlCommandType.beginTag) {
              inTag = true;
            } else if (controlCommand.commandType ==
                RuntimeControlCommandType.endTag) {
              inTag = false;
            }
          }
        }
      }

      _currentText = cleanOutputWhitespace(sb.toString());

      _outputStreamTextDirty = false;
    }

    return _currentText;
  }

  List<String> get currentTags {
    if (_outputStreamTagsDirty) {
      _currentTags = <String>[];

      bool inTag = false;
      var sb = StringBuffer();

      for (var outputObj in outputStream) {
        var controlCommand = castOrNull<RuntimeControlCommand>(outputObj);

        if (controlCommand != null) {
          if (controlCommand.commandType ==
              RuntimeControlCommandType.beginTag) {
            if (inTag && sb.isNotEmpty) {
              var txt = cleanOutputWhitespace(sb.toString());
              _currentTags.add(txt);
              sb.clear();
            }
            inTag = true;
          } else if (controlCommand.commandType ==
              RuntimeControlCommandType.endTag) {
            if (sb.isNotEmpty) {
              var txt = cleanOutputWhitespace(sb.toString());
              _currentTags.add(txt);
              sb.clear();
            }
            inTag = false;
          }
        } else if (inTag) {
          var strVal = castOrNull<RuntimeStringValue>(outputObj);
          if (strVal != null) {
            sb.write(strVal.value);
          }
        } else {
          var tag = castOrNull<RuntimeTag>(outputObj);
          if (tag != null && tag.text.isNotEmpty) {
            _currentTags.add(
              tag.text,
            ); // tag.text has whitespace already cleaned
          }
        }
      }

      if (sb.isNotEmpty) {
        var txt = cleanOutputWhitespace(sb.toString());
        _currentTags.add(txt);
        sb.clear();
      }

      _outputStreamTagsDirty = false;
    }

    return _currentTags;
  }

  String get currentFlowName {
    return _currentFlow.name;
  }

  bool get currentFlowIsDefaultFlow {
    return _currentFlow.name == kDefaultFlowName;
  }

  List<String> get aliveFlowNames {
    if (_aliveFlowNamesDirty) {
      _aliveFlowNames = <String>[];

      if (_namedFlows != null) {
        for (String flowName in _namedFlows!.keys) {
          if (flowName != kDefaultFlowName) {
            _aliveFlowNames.add(flowName);
          }
        }
      }

      _aliveFlowNamesDirty = false;
    }

    return _aliveFlowNames;
  }

  bool get inExpressionEvaluation =>
      callStack.currentElement.inExpressionEvaluation;
  set inExpressionEvaluation(bool value) =>
      callStack.currentElement.inExpressionEvaluation = value;

  bool get outputStreamEndsInNewline {
    if (outputStream.isNotEmpty) {
      for (int i = outputStream.length - 1; i >= 0; i--) {
        var obj = outputStream[i];
        if (obj is RuntimeControlCommand) {
          // e.g. BeginString
          break;
        }
        var text = castOrNull<RuntimeStringValue>(outputStream[i]);
        if (text != null) {
          if (text.isNewline) {
            return true;
          } else if (text.isNonWhitespace) {
            break;
          }
        }
      }
    }
    return false;
  }

  bool get outputStreamContainsContent {
    for (var content in outputStream) {
      if (content is RuntimeStringValue) {
        return true;
      }
    }
    return false;
  }

  bool get inStringEvaluation {
    for (int i = outputStream.length - 1; i >= 0; i--) {
      var cmd = castOrNull<RuntimeControlCommand>(outputStream[i]);
      if (cmd != null &&
          cmd.commandType == RuntimeControlCommandType.beginString) {
        return true;
      }
    }
    return false;
  }

  //----------------------------
  // CONSTRUCTORS

  RuntimeStoryState(this.story)
    : _aliveFlowNames = <String>[],
      _currentFlow = RuntimeFlow(kDefaultFlowName, story),
      _visitCounts = <String, int>{},
      _turnIndices = <String, int>{},
      divertedPointer = RuntimePointer.nullPointer {
    outputStreamDirty();
    _aliveFlowNamesDirty = true;

    variablesState = RuntimeVariablesState(callStack, story.listDefinitions);

    _evaluationStack = <RuntimeObject>[];

    currentTurnIndex = -1;

    // Seed the shuffle random numbers
    int timeSeed = DateTime.now().millisecondsSinceEpoch;
    storySeed = Random(timeSeed).nextInt(100);
    previousRandom = 0;

    goToStart();
  }

  //----------------------------
  // PUBLIC METHODS

  /// Exports the current state to json format, in order to save the game.
  /// Returns the save state in json format.
  String toJson() {
    final writer = RuntimeSimpleJsonWriter();
    writeJson(writer);
    return writer.toString();
  }

  /// Exports the current state to json format, in order to save the game.
  /// For this overload you can pass in a custom stream, such as a FileStream.
  void toJsonFromStream(Stream<List<int>> stream) {
    final writer = RuntimeSimpleJsonWriter.fromStream(stream);
    writeJson(writer);
  }

  /// Loads a previously saved state in JSON format.
  /// [json] The JSON string to load.
  void loadJson(String json) {
    final jObject = RuntimeSimpleJson.textToDictionary(json);
    loadJsonObj(jObject);
    onDidLoadState?.call();
  }

  /// Gets the visit/read count of a particular Container at the given path.
  /// For a knot or stitch, that path string will be in the form:
  ///
  ///     knot
  ///     knot.stitch
  ///
  /// Returns the number of times the specific knot or stitch has
  /// been enountered by the ink engine.
  /// [pathString] The dot-separated path string of
  /// the specific knot or stitch.
  int visitCountAtPathString(String pathString) {
    if (_patch != null) {
      var container = story
          .contentAtPath(RuntimePath.fromComponentsString(pathString))
          .container;
      if (container == null) {
        throw Exception("Content at path not found: $pathString");
      }

      if (_patch!.tryGetVisitCount(container) != null) {
        return _patch!.tryGetVisitCount(container)!;
      }
    }

    if (_visitCounts.containsKey(pathString)) {
      return _visitCounts[pathString]!;
    }

    return 0;
  }

  int visitCountForContainer(RuntimeContainer? container) {
    if (container == null) {
      throw Exception("visitCountForContainer: container is null");
    }

    if (!container.visitsShouldBeCounted) {
      story.error(
        "Read count for target (${container.name} - "
        "on ${container.debugMetadata}) unknown.",
      );
      return 0;
    }

    if (_patch != null) {
      final count = _patch!.tryGetVisitCount(container);
      if (count != null) {
        return count;
      }
    }

    final containerPathStr = container.path.toString();
    return _visitCounts[containerPathStr] ?? 0;
  }

  void incrementVisitCountForContainer(RuntimeContainer container) {
    if (_patch != null) {
      var currCount = visitCountForContainer(container);
      currCount++;
      _patch!.setVisitCount(container, currCount);
      return;
    }

    var containerPathStr = container.path.toString();
    var count = _visitCounts[containerPathStr] ?? 0;
    count++;
    _visitCounts[containerPathStr] = count;
  }

  void recordTurnIndexVisitToContainer(RuntimeContainer container) {
    if (_patch != null) {
      _patch!.setTurnIndex(container, currentTurnIndex);
      return;
    }

    final containerPathStr = container.path.toString();
    _turnIndices[containerPathStr] = currentTurnIndex;
  }

  int turnsSinceForContainer(RuntimeContainer container) {
    if (!container.turnIndexShouldBeCounted) {
      story.error(
        "TURNS_SINCE() for target (${container.name} - "
        "on ${container.debugMetadata}) unknown.",
      );
    }

    if (_patch != null) {
      final index = _patch!.tryGetTurnIndex(container);
      if (index != null) {
        return currentTurnIndex - index;
      }
    }

    final containerPathStr = container.path.toString();
    final index = _turnIndices[containerPathStr];
    if (index != null) {
      return currentTurnIndex - index;
    }

    return -1;
  }

  // Cleans inline whitespace in the following way:
  //  - Removes all whitespace from the start and end of line (including just
  //    before a \n)
  //  - Turns all consecutive space and tab runs into single spaces (HTML style)
  String cleanOutputWhitespace(String str) {
    var sb = StringBuffer();

    int currentWhitespaceStart = -1;
    int startOfLine = 0;

    for (int i = 0; i < str.length; i++) {
      var c = str[i];

      bool isInlineWhitespace = c == ' ' || c == '\t';

      if (isInlineWhitespace && currentWhitespaceStart == -1) {
        currentWhitespaceStart = i;
      }

      if (!isInlineWhitespace) {
        if (c != '\n' &&
            currentWhitespaceStart > 0 &&
            currentWhitespaceStart != startOfLine) {
          sb.write(' ');
        }
        currentWhitespaceStart = -1;
      }

      if (c == '\n') {
        startOfLine = i + 1;
      }

      if (!isInlineWhitespace) {
        sb.write(c);
      }
    }

    return sb.toString();
  }

  void goToStart() {
    callStack.currentElement.currentPointer = RuntimePointer.startOf(
      story.mainContentContainer,
    );
  }

  // Warning: Any Runtime.Object content referenced within the StoryState will
  // be re-referenced rather than cloned. This is generally okay though since
  // Runtime.Objects are treated as immutable after they've been set up.
  // (e.g. we don't edit a Runtime.StringValue after it's been created an
  // added.)
  // I wonder if there's a sensible way to enforce that..??
  RuntimeStoryState copyAndStartPatching(bool forBackgroundSave) {
    var copy = RuntimeStoryState(story);

    copy._patch = RuntimeStatePatch(_patch);

    // Hijack the new default flow to become a copy of our current one
    // If the patch is applied, then this new flow will replace the old one in
    // _namedFlows
    copy._currentFlow.name = _currentFlow.name;
    copy._currentFlow.callStack = RuntimeCallStack.copy(_currentFlow.callStack);
    copy._currentFlow.outputStream.addAll(_currentFlow.outputStream);
    copy.outputStreamDirty();

    // When background saving we need to make copies of choices since they each
    // have a snapshot of the thread at the time of generation since the game
    // could progress significantly and threads modified during the save
    // process.
    // However, when doing internal saving and restoring of snapshots this isn't
    // an issue, and we can simply ref-copy the choices with their existing
    // threads.
    if (forBackgroundSave) {
      for (var choice in _currentFlow.currentChoices) {
        copy._currentFlow.currentChoices.add(choice.clone());
      }
    } else {
      copy._currentFlow.currentChoices.addAll(_currentFlow.currentChoices);
    }

    // The copy of the state has its own copy of the named flows dictionary,
    // except with the current flow replaced with the copy above
    // (Assuming we're in multi-flow mode at all. If we're not then
    // the above copy is simply the default flow copy and we're done)
    if (_namedFlows != null) {
      copy._namedFlows = <String, RuntimeFlow>{};
      for (var namedFlow in _namedFlows!.entries) {
        copy._namedFlows![namedFlow.key] = namedFlow.value;
      }
      copy._namedFlows![_currentFlow.name] = copy._currentFlow;
      copy._aliveFlowNamesDirty = true;
    }

    if (hasError) {
      copy.currentErrors = <String>[];
      copy.currentErrors?.addAll(currentErrors ?? []);
    }
    if (hasWarning) {
      copy.currentWarnings = <String>[];
      copy.currentWarnings?.addAll(currentWarnings ?? []);
    }

    // ref copy - exactly the same variables state!
    // we're expecting not to read it only while in patch mode
    // (though the callstack will be modified)
    copy.variablesState = variablesState;
    copy.variablesState.callStack = copy.callStack;
    copy.variablesState.patch = copy._patch;

    copy.evaluationStack.addAll(evaluationStack);

    if (!divertedPointer.isNull) {
      copy.divertedPointer = divertedPointer.copy();
    }

    copy.previousPointer = previousPointer.copy();

    // visit counts and turn indicies will be read only, not modified
    // while in patch mode
    copy._visitCounts = _visitCounts;
    copy._turnIndices = _turnIndices;

    copy.currentTurnIndex = currentTurnIndex;
    copy.storySeed = storySeed;
    copy.previousRandom = previousRandom;

    copy.didSafeExit = didSafeExit;

    return copy;
  }

  void restoreAfterPatch() {
    // VariablesState was being borrowed by the patched
    // state, so restore it with our own callstack.
    // _patch will be null normally, but if you're in the
    // middle of a save, it may contain a _patch for save purpsoes.
    variablesState.callStack = callStack;
    variablesState.patch = _patch; // usually null
  }

  void applyAnyPatch() {
    if (_patch == null) return;

    variablesState.applyPatch();

    for (var pathToCount in _patch!.visitCounts.entries) {
      applyCountChanges(pathToCount.key, pathToCount.value, true);
    }

    for (var pathToIndex in _patch!.turnIndices.entries) {
      applyCountChanges(pathToIndex.key, pathToIndex.value, false);
    }

    _patch = null;
  }

  void applyCountChanges(
    RuntimeContainer container,
    int newCount,
    bool isVisit,
  ) {
    var counts = isVisit ? _visitCounts : _turnIndices;
    counts[container.path.toString()] = newCount;
  }

  void writeJson(RuntimeSimpleJsonWriter writer) {
    writer.writeObjectStart();

    // Flows
    writer.writePropertyStart("flows");
    writer.writeObjectStart();

    // Multi-flow
    if (_namedFlows != null) {
      for (var namedFlow in _namedFlows!.entries) {
        writer.writeProperty(namedFlow.key, namedFlow.value.writeJson);
      }
    }
    // Single flow
    else {
      writer.writeProperty(_currentFlow.name, _currentFlow.writeJson);
    }

    writer.writeObjectEnd();
    writer.writePropertyEnd(); // end of flows

    writer.writePropertyString("currentFlowName", _currentFlow.name);

    writer.writeProperty("variablesState", (w) => variablesState.writeJson(w));

    writer.writeProperty(
      "evalStack",
      (w) => RuntimeJson.writeListRuntimeObjs(w, evaluationStack),
    );

    if (divertedPointer.isNull == false) {
      writer.writePropertyString(
        "currentDivertTarget",
        divertedPointer.path!.componentsString,
      );
    }

    writer.writeProperty(
      "visitCounts",
      (w) => RuntimeJson.writeIntDictionary(w, _visitCounts),
    );
    writer.writeProperty(
      "turnIndices",
      (w) => RuntimeJson.writeIntDictionary(w, _turnIndices),
    );

    writer.writePropertyInt("turnIdx", currentTurnIndex);
    writer.writePropertyInt("storySeed", storySeed);
    writer.writePropertyInt("previousRandom", previousRandom);

    writer.writePropertyInt("inkSaveVersion", kInkSaveStateVersion);

    // Not using this right now, but could do in future.
    writer.writePropertyInt("inkFormatVersion", RuntimeStory.inkVersionCurrent);

    writer.writeObjectEnd();
  }

  void loadJsonObj(Map<String, dynamic> jObject) {
    dynamic jSaveVersion = jObject["inkSaveVersion"];
    if (jSaveVersion == null) {
      throw Exception("ink save format incorrect, can't load.");
    } else if (jSaveVersion < kMinCompatibleLoadVersion) {
      throw Exception(
        "Ink save format isn't compatible with the current version "
        "(saw '$jSaveVersion', but minimum is $kMinCompatibleLoadVersion), "
        "so can't load.",
      );
    }

    // Flows: Always exists in latest format (even if there's just one default)
    // but this dictionary doesn't exist in prev format
    dynamic flowsObj = jObject["flows"];
    if (flowsObj != null) {
      var flowsObjDict = flowsObj as Map<String, dynamic>;

      // Single default flow
      if (flowsObjDict.length == 1) {
        _namedFlows = null;
      }
      // Multi-flow, need to create flows dict
      else if (_namedFlows == null) {
        _namedFlows = <String, RuntimeFlow>{};
      }
      // Multi-flow, already have a flows dict
      else {
        _namedFlows!.clear();
      }

      // Load up each flow (there may only be one)
      flowsObjDict.forEach((name, flowObj) {
        // Load up this flow using JSON data
        var flow = RuntimeFlow.fromJson(name, story, flowObj);

        if (flowsObjDict.length == 1) {
          _currentFlow = RuntimeFlow.fromJson(name, story, flowObj);
        } else {
          _namedFlows![name] = flow;
        }
      });

      if (_namedFlows != null && _namedFlows!.length > 1) {
        var currFlowName = jObject["currentFlowName"] as String;
        _currentFlow = _namedFlows![currFlowName]!;
      }
    }
    // Old format: individually load up callstack, output stream, choices in
    // current/default flow
    else {
      _namedFlows = null;
      _currentFlow.name = kDefaultFlowName;
      _currentFlow.callStack.setJsonToken(
        jObject["callstackThreads"] as Map<String, dynamic>,
        story,
      );
      _currentFlow.outputStream = RuntimeJson.jArrayToRuntimeObjList(
        jObject["outputStream"] as List<dynamic>,
      );
      _currentFlow.currentChoices =
          RuntimeJson.jArrayToRuntimeObjList<RuntimeChoice>(
            jObject["currentChoices"] as List<dynamic>,
          );

      dynamic jChoiceThreadsObj = jObject["choiceThreads"];
      _currentFlow.loadFlowChoiceThreads(
        jChoiceThreadsObj as Map<String, dynamic>,
        story,
      );
    }

    outputStreamDirty();
    _aliveFlowNamesDirty = true;

    variablesState.setJsonToken(
      jObject["variablesState"] as Map<String, dynamic>,
    );
    variablesState.callStack = _currentFlow.callStack;

    _evaluationStack = RuntimeJson.jArrayToRuntimeObjList(
      jObject["evalStack"] as List<dynamic>,
    );

    dynamic currentDivertTargetPath = jObject["currentDivertTarget"];
    if (currentDivertTargetPath != null) {
      var divertPath = RuntimePath.fromComponentsString(
        currentDivertTargetPath.toString(),
      );
      divertedPointer = story.pointerAtPath(divertPath);
    }

    _visitCounts = RuntimeJson.jObjectToIntDictionary(
      jObject["visitCounts"] as Map<String, dynamic>,
    );
    _turnIndices = RuntimeJson.jObjectToIntDictionary(
      jObject["turnIndices"] as Map<String, dynamic>,
    );

    currentTurnIndex = jObject["turnIdx"] as int;
    storySeed = jObject["storySeed"] as int;

    // Not optional, but bug in inkjs means it's actually missing in inkjs saves
    dynamic previousRandomObj = jObject["previousRandom"];
    if (previousRandomObj != null) {
      previousRandom = previousRandomObj as int;
    } else {
      previousRandom = 0;
    }
  }

  void resetErrors() {
    currentErrors = null;
    currentWarnings = null;
  }

  void resetOutput([List<RuntimeObject>? objs]) {
    outputStream.clear();
    if (objs != null) {
      outputStream.addAll(objs);
    }
    outputStreamDirty();
  }

  // Push to output stream, but split out newlines in text for consistency
  // in dealing with them later.
  void pushToOutputStream(RuntimeObject? obj) {
    var text = castOrNull<RuntimeStringValue>(obj);
    if (text != null) {
      var listText = trySplittingHeadTailWhitespace(text);
      if (listText != null) {
        for (var textObj in listText) {
          pushToOutputStreamIndividual(textObj);
        }
        outputStreamDirty();
        return;
      }
    }
    pushToOutputStreamIndividual(obj);
    outputStreamDirty();
  }

  void popFromOutputStream(int count) {
    outputStream.removeRange(outputStream.length - count, outputStream.length);
    outputStreamDirty();
  }

  // At both the start and the end of the string, split out the new lines
  // like so:
  //
  //  "   \n  \n     \n  the string \n is awesome \n     \n     "
  //      ^-----------^                           ^-------^
  //
  // Excess newlines are converted into single newlines, and spaces discarded.
  // Outside spaces are significant and retained. "Interior" newlines within
  // the main string are ignored, since this is for the purpose of gluing only.
  //
  //  - If no splitting is necessary, null is returned.
  //  - A newline on its own is returned in a list for consistency.
  List<RuntimeStringValue>? trySplittingHeadTailWhitespace(
    RuntimeStringValue single,
  ) {
    String str = single.value;

    int headFirstNewlineIdx = -1;
    int headLastNewlineIdx = -1;
    for (int i = 0; i < str.length; i++) {
      String c = str[i];
      if (c == '\n') {
        if (headFirstNewlineIdx == -1) {
          headFirstNewlineIdx = i;
        }
        headLastNewlineIdx = i;
      } else if (c == ' ' || c == '\t') {
        continue;
      } else {
        break;
      }
    }

    int tailLastNewlineIdx = -1;
    int tailFirstNewlineIdx = -1;
    for (int i = str.length - 1; i >= 0; i--) {
      String c = str[i];
      if (c == '\n') {
        if (tailLastNewlineIdx == -1) {
          tailLastNewlineIdx = i;
        }
        tailFirstNewlineIdx = i;
      } else if (c == ' ' || c == '\t') {
        continue;
      } else {
        break;
      }
    }

    // No splitting to be done?
    if (headFirstNewlineIdx == -1 && tailLastNewlineIdx == -1) {
      return null;
    }

    var listTexts = <RuntimeStringValue>[];
    int innerStrStart = 0;
    int innerStrEnd = str.length;

    if (headFirstNewlineIdx != -1) {
      if (headFirstNewlineIdx > 0) {
        var leadingSpaces = RuntimeStringValue(
          str.substring(0, headFirstNewlineIdx),
        );
        listTexts.add(leadingSpaces);
      }
      listTexts.add(RuntimeStringValue('\n'));
      innerStrStart = headLastNewlineIdx + 1;
    }

    if (tailLastNewlineIdx != -1) {
      innerStrEnd = tailFirstNewlineIdx;
    }

    if (innerStrEnd > innerStrStart) {
      var innerStrText = str.substring(innerStrStart, innerStrEnd);
      listTexts.add(RuntimeStringValue(innerStrText));
    }

    if (tailLastNewlineIdx != -1 && tailFirstNewlineIdx > headLastNewlineIdx) {
      listTexts.add(RuntimeStringValue('\n'));
      if (tailLastNewlineIdx < str.length - 1) {
        int numSpaces = (str.length - tailLastNewlineIdx) - 1;
        var trailingSpaces = RuntimeStringValue(
          str.substring(
            tailLastNewlineIdx + 1,
            tailLastNewlineIdx + 1 + numSpaces,
          ),
        );
        listTexts.add(trailingSpaces);
      }
    }

    return listTexts;
  }

  void pushToOutputStreamIndividual(RuntimeObject? obj) {
    var glue = castOrNull<RuntimeGlue>(obj);
    var text = castOrNull<RuntimeStringValue>(obj);

    bool includeInOutput = true;

    // New glue, so chomp away any whitespace from the end of the stream
    if (glue != null) {
      trimNewlinesFromOutputStream();
      includeInOutput = true;
    }
    // New text: do we really want to append it, if it's whitespace?
    // Two different reasons for whitespace to be thrown away:
    //   - Function start/end trimming
    //   - User defined glue: <>
    // We also need to know when to stop trimming, when there's non-whitespace.
    else if (text != null) {
      // Where does the current function call begin?
      var functionTrimIndex = -1;
      var currEl = callStack.currentElement;
      if (currEl.type == RuntimePushPopType.function) {
        functionTrimIndex = currEl.functionStartInOuputStream;
      }

      // Do 2 things:
      //  - Find latest glue
      //  - Check whether we're in the middle of string evaluation
      // If we're in string eval within the current function, we
      // don't want to trim back further than the length of the current string.
      int glueTrimIndex = -1;
      for (int i = outputStream.length - 1; i >= 0; i--) {
        var o = outputStream[i];
        var c = o is RuntimeControlCommand ? o : null;
        var g = o is RuntimeGlue ? o : null;

        // Find latest glue
        if (g != null) {
          glueTrimIndex = i;
          break;
        }
        // Don't function-trim past the start of a string evaluation section
        else if (c != null &&
            c.commandType == RuntimeControlCommandType.beginString) {
          if (i >= functionTrimIndex) {
            functionTrimIndex = -1;
          }
          break;
        }
      }

      // Where is the most agressive (earliest) trim point?
      var trimIndex = -1;
      if (glueTrimIndex != -1 && functionTrimIndex != -1) {
        trimIndex = min(functionTrimIndex, glueTrimIndex);
      } else if (glueTrimIndex != -1) {
        trimIndex = glueTrimIndex;
      } else {
        trimIndex = functionTrimIndex;
      }

      // So, are we trimming then?
      if (trimIndex != -1) {
        // While trimming, we want to throw all newlines away,
        // whether due to glue or the start of a function
        if (text.isNewline) {
          includeInOutput = false;
        }
        // Able to completely reset when normal text is pushed
        else if (text.isNonWhitespace) {
          if (glueTrimIndex > -1) {
            removeExistingGlue();
          }

          // Tell all functions in callstack that we have seen proper text,
          // so trimming whitespace at the start is done.
          if (functionTrimIndex > -1) {
            var callstackElements = callStack.elements;
            for (int i = callstackElements.length - 1; i >= 0; i--) {
              var el = callstackElements[i];
              if (el.type == RuntimePushPopType.function) {
                el.functionStartInOuputStream = -1;
              } else {
                break;
              }
            }
          }
        }
      }
      // De-duplicate newlines, and don't ever lead with a newline
      else if (text.isNewline) {
        if (outputStreamEndsInNewline || !outputStreamContainsContent) {
          includeInOutput = false;
        }
      }
    }

    if (includeInOutput) {
      if (obj == null) {
        throw Exception("obj is null");
      }
      outputStream.add(obj);
      outputStreamDirty();
    }
  }

  void trimNewlinesFromOutputStream() {
    int removeWhitespaceFrom = -1;

    // Work back from the end, and try to find the point where
    // we need to start removing content.
    //  - Simply work backwards to find the first newline in a string of
    // whitespace
    // e.g. This is the content   \n   \n\n
    //                            ^---------^ whitespace to remove
    //                        ^--- first while loop stops here
    int i = outputStream.length - 1;
    while (i >= 0) {
      var obj = outputStream[i];
      var cmd = castOrNull<RuntimeControlCommand>(obj);
      var txt = castOrNull<RuntimeStringValue>(obj);

      if (cmd != null || (txt != null && txt.isNonWhitespace)) {
        break;
      } else if (txt != null && txt.isNewline) {
        removeWhitespaceFrom = i;
      }
      i--;
    }

    // Remove the whitespace
    if (removeWhitespaceFrom >= 0) {
      i = removeWhitespaceFrom;
      while (i < outputStream.length) {
        var text = castOrNull<RuntimeStringValue>(outputStream[i]);
        if (text != null) {
          outputStream.removeAt(i);
        } else {
          i++;
        }
      }
    }

    outputStreamDirty();
  }

  // Only called when non-whitespace is appended
  void removeExistingGlue() {
    for (int i = outputStream.length - 1; i >= 0; i--) {
      var c = outputStream[i];
      if (c is RuntimeGlue) {
        outputStream.removeAt(i);
      } else if (c is RuntimeControlCommand) {
        // e.g. BeginString
        break;
      }
    }

    outputStreamDirty();
  }

  void pushEvaluationStack(RuntimeObject? obj) {
    // Include metadata about the origin List for list values when
    // they're used, so that lower level functions can make use
    // of the origin list to get related items, or make comparisons
    // with the integer values etc.
    var listValue = castOrNull<RuntimeListValue>(obj);
    if (listValue != null) {
      // Update origin when list is has something to indicate the list origin
      var rawList = listValue.value;
      rawList.origins ??= [];
      rawList.origins!.clear();

      for (var n in rawList.originNames) {
        RuntimeListDefinition? def = story.listDefinitions
            ?.tryListGetDefinition(n);
        if (!rawList.origins!.contains(def)) {
          rawList.origins!.add(def!);
        }
      }
    }

    if (obj == null) {
      throw Exception("pushEvaluationStack: obj is null");
    }

    evaluationStack.add(obj);
  }

  RuntimeObject popEvaluationStack() {
    var obj = evaluationStack[evaluationStack.length - 1];
    evaluationStack.removeAt(evaluationStack.length - 1);
    return obj;
  }

  RuntimeObject peekEvaluationStack() {
    return evaluationStack[evaluationStack.length - 1];
  }

  List<RuntimeObject> popEvaluationStackWithObjectCount(int numberOfObjects) {
    if (numberOfObjects > evaluationStack.length) {
      throw Exception('trying to pop too many objects');
    }

    var popped = evaluationStack.sublist(
      evaluationStack.length - numberOfObjects,
    );
    evaluationStack.removeRange(
      evaluationStack.length - numberOfObjects,
      evaluationStack.length,
    );
    return popped;
  }

  /// Ends the current ink flow, unwrapping the callstack but without
  /// affecting any variables. Useful if the ink is (say) in the middle
  /// a nested tunnel, and you want it to reset so that you can divert
  /// elsewhere using ChoosePathString(). Otherwise, after finishing
  /// the content you diverted to, it would continue where it left off.
  /// Calling this is equivalent to calling -> END in ink.
  void forceEnd() {
    callStack.reset();
    _currentFlow.currentChoices.clear();
    currentPointer = RuntimePointer.nullPointer;
    previousPointer = RuntimePointer.nullPointer;
    didSafeExit = true;
  }

  // Add the end of a function call, trim any whitespace from the end.
  // We always trim the start and end of the text that a function produces.
  // The start whitespace is discard as it is generated, and the end
  // whitespace is trimmed in one go here when we pop the function.
  void trimWhitespaceFromFunctionEnd() {
    assert(callStack.currentElement.type == RuntimePushPopType.function);

    var functionStartPoint =
        callStack.currentElement.functionStartInOuputStream;

    // If the start point has become -1, it means that some non-whitespace
    // text has been pushed, so it's safe to go as far back as we're able.
    if (functionStartPoint == -1) {
      functionStartPoint = 0;
    }

    // Trim whitespace from END of function call
    for (var i = outputStream.length - 1; i >= functionStartPoint; i--) {
      var obj = outputStream[i];
      var txt = castOrNull<RuntimeStringValue>(obj);
      var cmd = castOrNull<RuntimeControlCommand>(obj);
      if (txt == null) continue;
      if (cmd != null) break;

      if (txt.isNewline || txt.isInlineWhitespace) {
        outputStream.removeAt(i);
        outputStreamDirty();
      } else {
        break;
      }
    }
  }

  void popCallstack([RuntimePushPopType? popType]) {
    // Add the end of a function call, trim any whitespace from the end.
    if (callStack.currentElement.type == RuntimePushPopType.function) {
      trimWhitespaceFromFunctionEnd();
    }

    callStack.pop(popType);
  }

  // Don't make public since the method need to be wrapped in Story for visit
  // counting
  void setChosenPath(RuntimePath path, bool incrementingTurnIndex) {
    // Changing direction, assume we need to clear current set of choices
    _currentFlow.currentChoices.clear();

    var newPointer = story.pointerAtPath(path);
    if (!newPointer.isNull && newPointer.index == -1) {
      newPointer.index = 0;
    }

    currentPointer = newPointer;

    if (incrementingTurnIndex) {
      currentTurnIndex++;
    }
  }

  void startFunctionEvaluationFromGame(
    RuntimeContainer funcContainer,
    List<dynamic> arguments,
  ) {
    callStack.push(
      RuntimePushPopType.functionEvaluationFromGame,
      externalEvaluationStackHeight: evaluationStack.length,
    );
    callStack.currentElement.currentPointer = RuntimePointer.startOf(
      funcContainer,
    );

    passArgumentsToEvaluationStack(arguments);
  }

  void passArgumentsToEvaluationStack(List<dynamic>? arguments) {
    // Pass arguments onto the evaluation stack
    if (arguments != null) {
      for (var i = 0; i < arguments.length; i++) {
        if (!(arguments[i] is int ||
            arguments[i] is double ||
            arguments[i] is String ||
            arguments[i] is bool ||
            arguments[i] is RuntimeInkList)) {
          throw Exception(
            'ink arguments when calling EvaluateFunction / '
            'ChoosePathStringWithParameters must be int, float, string, bool '
            'or InkList. Argument was '
            '${arguments[i] == null ? "null" : arguments[i].runtimeType}',
          );
        }

        pushEvaluationStack(
          RuntimeAbstractValue.create(arguments[i]) as RuntimeObject,
        );
      }
    }
  }

  bool tryExitFunctionEvaluationFromGame() {
    if (callStack.currentElement.type ==
        RuntimePushPopType.functionEvaluationFromGame) {
      currentPointer = RuntimePointer.nullPointer;
      didSafeExit = true;
      return true;
    }

    return false;
  }

  dynamic completeFunctionEvaluationFromGame() {
    if (callStack.currentElement.type !=
        RuntimePushPopType.functionEvaluationFromGame) {
      throw Exception(
        'Expected external function evaluation to be complete. '
        'Stack trace: ${callStack.callStackTrace}',
      );
    }

    int originalEvaluationStackHeight =
        callStack.currentElement.evaluationStackHeightWhenPushed;

    // Do we have a returned value?
    // Potentially pop multiple values off the stack, in case we need
    // to clean up after ourselves (e.g. caller of EvaluateFunction may
    // have passed too many arguments, and we currently have no way to check
    // for that)
    RuntimeObject? returnedObj;
    while (evaluationStack.length > originalEvaluationStackHeight) {
      var poppedObj = popEvaluationStack();
      returnedObj ??= poppedObj;
    }

    // Finally, pop the external function evaluation
    popCallstack(RuntimePushPopType.functionEvaluationFromGame);

    // What did we get back?
    if (returnedObj != null) {
      if (returnedObj is RuntimeVoid) {
        return null;
      }

      // Some kind of value, if not void
      var returnVal = returnedObj as RuntimeValue;

      // DivertTargets get returned as the string of components
      // (rather than a Path, which isn't public)
      if (returnVal.valueType == RuntimeValueType.divertTarget) {
        return returnVal.valueObject.toString();
      }

      // Other types can just have their exact object type:
      // int, float, string. VariablePointers get returned as strings.
      return returnVal.valueObject;
    }

    return null;
  }

  void addError(String message, bool isWarning) {
    if (!isWarning) {
      currentErrors ??= <String>[];
      currentErrors!.add(message);
    } else {
      currentWarnings ??= <String>[];
      currentWarnings!.add(message);
    }
  }

  void outputStreamDirty() {
    _outputStreamTextDirty = true;
    _outputStreamTagsDirty = true;
  }

  void switchFlowInternal(String? flowName) {
    if (flowName == null) {
      throw Exception("Must pass a non-null string to Story.SwitchFlow");
    }

    if (_namedFlows == null) {
      _namedFlows = <String, RuntimeFlow>{};
      _namedFlows![kDefaultFlowName] = _currentFlow;
    }

    if (flowName == _currentFlow.name) {
      return;
    }

    RuntimeFlow? flow = _namedFlows![flowName];
    if (flow == null) {
      flow = RuntimeFlow(flowName, story);
      _namedFlows![flowName] = flow;
      _aliveFlowNamesDirty = true;
    }

    _currentFlow = flow;
    variablesState.callStack = _currentFlow.callStack;

    // Cause text to be regenerated from output stream if necessary
    outputStreamDirty();
  }

  void switchToDefaultFlowInternal() {
    if (_namedFlows == null) return;
    switchFlowInternal(kDefaultFlowName);
  }

  void removeFlowInternal(String? flowName) {
    if (flowName == null) {
      throw Exception("Must pass a non-null string to Story.DestroyFlow");
    }
    if (flowName == kDefaultFlowName) {
      throw Exception("Cannot destroy default flow");
    }

    // If we're currently in the flow that's being removed, switch back to
    // default
    if (_currentFlow.name == flowName) {
      switchToDefaultFlowInternal();
    }

    _namedFlows!.remove(flowName);
    _aliveFlowNamesDirty = true;
  }

  // REMEMBER! REMEMBER! REMEMBER!
  // When adding state, update the Copy method and serialisation
  // REMEMBER! REMEMBER! REMEMBER!
}
