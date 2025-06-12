import 'dart:collection';
import 'dart:math';
import 'dart:convert';

import 'package:inkdart/src/runtime_engine/story.dart';
import 'package:inkdart/src/runtime_engine/flow.dart';
import 'package:inkdart/src/runtime_engine/pointer.dart';
import 'package:inkdart/src/runtime_engine/call_stack.dart';
import 'package:inkdart/src/runtime_engine/variables_state.dart';
import 'package:inkdart/src/runtime_engine/object.dart';
import 'package:inkdart/src/runtime_engine/choice.dart';
import 'package:inkdart/src/runtime_engine/container.dart';
import 'package:inkdart/src/runtime_engine/path.dart';
import 'package:inkdart/src/runtime_engine/state_patch.dart';
import 'package:inkdart/src/runtime_engine/value.dart';
import 'package:inkdart/src/runtime_engine/control_command.dart';
import 'package:inkdart/src/runtime_engine/glue.dart';
import 'package:inkdart/src/runtime_engine/string_value.dart';
import 'package:inkdart/src/runtime_engine/list_value.dart';
import 'package:inkdart/src/runtime_engine/tag.dart';
import 'package:inkdart/src/runtime_engine/list_definition.dart';
import 'package:inkdart/src/runtime_engine/push_pop_type.dart';
import 'package:inkdart/src/runtime_engine/ink_list.dart';

/// All story state information is included in the StoryState class,
/// including global variables, read counts, the pointer to the current
/// point in the story, the call stack (for tunnels, functions, etc),
/// and a few other smaller bits and pieces. You can save the current
/// state using the json serialisation functions ToJson and LoadJson.
class StoryState {
  /// The current version of the state save file JSON-based format.
  ///
  /// Backward compatible changes since v8:
  /// v10: dynamic tags
  /// v9:  multi-flows
  static const int kInkSaveStateVersion = 10;
  static const int kMinCompatibleLoadVersion = 8;

  /// Callback for when a state is loaded
  Function? onDidLoadState;

  final Story story;
  late Flow _currentFlow;
  Map<String, Flow>? _namedFlows;
  static const String kDefaultFlowName = "DEFAULT_FLOW";
  bool _aliveFlowNamesDirty = true;

  List<RuntimeObject> get outputStream => _currentFlow.outputStream;

  List<Choice> get currentChoices {
    // If we can continue generating text content rather than choices,
    // then we reflect the choice list as being empty, since choices
    // should always come at the end.
    if (canContinue) return [];
    return _currentFlow.currentChoices;
  }

  List<Choice> get generatedChoices => _currentFlow.currentChoices;

  List<String>? currentErrors;
  List<String>? currentWarnings;
  late VariablesState variablesState;
  CallStack get callStack => _currentFlow.callStack;

  List<RuntimeObject> evaluationStack = [];
  Pointer divertedPointer = Pointer.nullPointer;

  int currentTurnIndex = -1;
  int storySeed = 0;
  int previousRandom = 0;
  bool didSafeExit = false;

  Map<String, int> _visitCounts = {};
  Map<String, int> _turnIndices = {};
  bool _outputStreamTextDirty = true;
  bool _outputStreamTagsDirty = true;

  StatePatch? _patch;

  bool get canContinue => !currentPointer.isNull && !hasError;

  bool get hasError => currentErrors != null && currentErrors!.isNotEmpty;

  bool get hasWarning => currentWarnings != null && currentWarnings!.isNotEmpty;

  String? get currentPathString {
    var pointer = currentPointer;
    if (pointer.isNull) return null;
    return pointer.path.toString();
  }

  String? get previousPathString {
    var pointer = previousPointer;
    if (pointer.isNull) return null;
    return pointer.path.toString();
  }

  Pointer get currentPointer => callStack.currentElement.currentPointer;
  set currentPointer(Pointer value) {
    callStack.currentElement.currentPointer = value;
  }

  Pointer get previousPointer => callStack.currentThread.previousPointer;
  set previousPointer(Pointer value) {
    callStack.currentThread.previousPointer = value;
  }

  StoryState(this.story) {
    _currentFlow = Flow(kDefaultFlowName, story);
    outputStreamDirty();
    _aliveFlowNamesDirty = true;

    variablesState = VariablesState(story);

    currentTurnIndex = -1;

    // Seed the shuffle random numbers
    final timeSeed = DateTime.now().millisecondsSinceEpoch;
    storySeed = Random(timeSeed).nextInt(100);
    previousRandom = 0;

    goToStart();
  }

  void goToStart() {
    callStack.currentElement.currentPointer = Pointer.startOf(
      story.mainContentContainer,
    );
  }

  void outputStreamDirty() {
    _outputStreamTextDirty = true;
    _outputStreamTagsDirty = true;
  }

  String toJson() {
    final writer = StringBuffer();
    writeJson(writer);
    return writer.toString();
  }

  void writeJson(StringBuffer writer) {
    writer.write('{');

    // Flows
    writer.write('"flows":{');

    // Multi-flow
    if (_namedFlows != null) {
      var first = true;
      for (var namedFlow in _namedFlows!.entries) {
        if (!first) writer.write(',');
        writer.write('"${namedFlow.key}":');
        namedFlow.value.writeJson(writer);
        first = false;
      }
    } else {
      // Single flow
      writer.write('"${_currentFlow.name}":');
      _currentFlow.writeJson(writer);
    }

    writer.write('},');

    writer.write('"currentFlowName":"${_currentFlow.name}",');
    writer.write('"variablesState":');
    variablesState.writeJson(writer);
    writer.write(',');

    writer.write('"evalStack":');
    writeListRuntimeObjs(writer, evaluationStack);
    writer.write(',');

    if (!divertedPointer.isNull) {
      writer.write(
        '"currentDivertTarget":"${divertedPointer.path!.componentsString}",',
      );
    }

    writer.write('"visitCounts":');
    writeIntDictionary(writer, _visitCounts);
    writer.write(',');

    writer.write('"turnIndices":');
    writeIntDictionary(writer, _turnIndices);
    writer.write(',');

    writer.write('"turnIdx":$currentTurnIndex,');
    writer.write('"storySeed":$storySeed,');
    writer.write('"previousRandom":$previousRandom,');
    writer.write('"inkSaveVersion":$kInkSaveStateVersion,');
    writer.write('"inkFormatVersion":${Story.inkVersionCurrent}');

    writer.write('}');
  }

  void writeListRuntimeObjs(StringBuffer writer, List<RuntimeObject> list) {
    writer.write('[');
    var first = true;
    for (var obj in list) {
      if (!first) writer.write(',');
      obj.writeJson(writer);
      first = false;
    }
    writer.write(']');
  }

  void writeIntDictionary(StringBuffer writer, Map<String, int> dict) {
    writer.write('{');
    var first = true;
    for (var entry in dict.entries) {
      if (!first) writer.write(',');
      writer.write('"${entry.key}":${entry.value}');
      first = false;
    }
    writer.write('}');
  }

  void loadJson(String json) {
    final jObject = jsonDecode(json) as Map<String, dynamic>;
    loadJsonObj(jObject);
    onDidLoadState?.call();
  }

  void loadJsonObj(Map<String, dynamic> jObject) {
    final jSaveVersion = jObject['inkSaveVersion'];
    if (jSaveVersion == null) {
      throw Exception('ink save format incorrect, can\'t load.');
    } else if (jSaveVersion < kMinCompatibleLoadVersion) {
      throw Exception(
        'Ink save format isn\'t compatible with the current version (saw \'$jSaveVersion\', but minimum is $kMinCompatibleLoadVersion), so can\'t load.',
      );
    }

    // Flows: Always exists in latest format (even if there's just one default)
    // but this dictionary doesn't exist in prev format
    final flowsObj = jObject['flows'];
    if (flowsObj != null) {
      final flowsObjDict = flowsObj as Map<String, dynamic>;

      // Single default flow
      if (flowsObjDict.length == 1) {
        _namedFlows = null;
      }
      // Multi-flow, need to create flows dict
      else if (_namedFlows == null) {
        _namedFlows = {};
      }
      // Multi-flow, already have a flows dict
      else {
        _namedFlows!.clear();
      }

      // Load up each flow (there may only be one)
      for (var namedFlowObj in flowsObjDict.entries) {
        final name = namedFlowObj.key;
        final flowObj = namedFlowObj.value as Map<String, dynamic>;

        // Load up this flow using JSON data
        final flow = Flow(name, story, flowObj);

        if (flowsObjDict.length == 1) {
          _currentFlow = Flow(name, story, flowObj);
        } else {
          _namedFlows![name] = flow;
        }
      }

      if (_namedFlows != null && _namedFlows!.length > 1) {
        final currFlowName = jObject['currentFlowName'] as String;
        _currentFlow = _namedFlows![currFlowName]!;
      }
    }
    // Old format: individually load up callstack, output stream, choices in current/default flow
    else {
      _namedFlows = null;
      _currentFlow = Flow(kDefaultFlowName, story);
      _currentFlow.callStack.setJsonToken(
        jObject['callstackThreads'] as Map<String, dynamic>,
        story,
      );
      _currentFlow.outputStream = jArrayToRuntimeObjList(
        jObject['outputStream'] as List<dynamic>,
      );
      _currentFlow.currentChoices = jArrayToRuntimeObjList<Choice>(
        jObject['currentChoices'] as List<dynamic>,
      );

      final jChoiceThreadsObj = jObject['choiceThreads'];
      if (jChoiceThreadsObj != null) {
        _currentFlow.loadFlowChoiceThreads(
          jChoiceThreadsObj as Map<String, dynamic>,
          story,
        );
      }
    }

    outputStreamDirty();
    _aliveFlowNamesDirty = true;

    variablesState.setJsonToken(
      jObject['variablesState'] as Map<String, dynamic>,
    );
    variablesState.callStack = _currentFlow.callStack;

    evaluationStack = jArrayToRuntimeObjList(
      jObject['evalStack'] as List<dynamic>,
    );

    final currentDivertTargetPath = jObject['currentDivertTarget'];
    if (currentDivertTargetPath != null) {
      final divertPath = Path(currentDivertTargetPath.toString());
      divertedPointer = story.pointerAtPath(divertPath);
    }

    _visitCounts = jObjectToIntDictionary(
      jObject['visitCounts'] as Map<String, dynamic>,
    );
    _turnIndices = jObjectToIntDictionary(
      jObject['turnIndices'] as Map<String, dynamic>,
    );

    currentTurnIndex = jObject['turnIdx'] as int;
    storySeed = jObject['storySeed'] as int;

    // Not optional, but bug in inkjs means it's actually missing in inkjs saves
    final previousRandomObj = jObject['previousRandom'];
    if (previousRandomObj != null) {
      previousRandom = previousRandomObj as int;
    } else {
      previousRandom = 0;
    }
  }

  List<T> jArrayToRuntimeObjList<T>(List<dynamic> jArray) {
    final list = <T>[];
    for (var jTok in jArray) {
      final runtimeObj = RuntimeObject.createFromJson(
        jTok as Map<String, dynamic>,
        story,
      );
      list.add(runtimeObj as T);
    }
    return list;
  }

  Map<String, int> jObjectToIntDictionary(Map<String, dynamic> jObject) {
    final dict = <String, int>{};
    for (var entry in jObject.entries) {
      dict[entry.key] = entry.value as int;
    }
    return dict;
  }

  void resetErrors() {
    currentErrors = null;
    currentWarnings = null;
  }

  void resetOutput([List<RuntimeObject>? objs]) {
    outputStream.clear();
    if (objs != null) outputStream.addAll(objs);
    outputStreamDirty();
  }

  void pushToOutputStream(RuntimeObject obj) {
    final text = obj as StringValue?;
    if (text != null) {
      final listText = trySplittingHeadTailWhitespace(text);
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

  List<StringValue>? trySplittingHeadTailWhitespace(StringValue single) {
    final str = single.value;

    int headFirstNewlineIdx = -1;
    int headLastNewlineIdx = -1;
    for (int i = 0; i < str.length; i++) {
      final c = str[i];
      if (c == '\n') {
        if (headFirstNewlineIdx == -1) headFirstNewlineIdx = i;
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
      final c = str[i];
      if (c == '\n') {
        if (tailLastNewlineIdx == -1) tailLastNewlineIdx = i;
        tailFirstNewlineIdx = i;
      } else if (c == ' ' || c == '\t') {
        continue;
      } else {
        break;
      }
    }

    // No splitting to be done?
    if (headFirstNewlineIdx == -1 && tailLastNewlineIdx == -1) return null;

    final listTexts = <StringValue>[];
    int innerStrStart = 0;
    int innerStrEnd = str.length;

    if (headFirstNewlineIdx != -1) {
      if (headFirstNewlineIdx > 0) {
        final leadingSpaces = StringValue(
          str.substring(0, headFirstNewlineIdx),
        );
        listTexts.add(leadingSpaces);
      }
      listTexts.add(StringValue('\n'));
      innerStrStart = headLastNewlineIdx + 1;
    }

    if (tailLastNewlineIdx != -1) {
      innerStrEnd = tailFirstNewlineIdx;
    }

    if (innerStrEnd > innerStrStart) {
      final innerStrText = str.substring(innerStrStart, innerStrEnd);
      listTexts.add(StringValue(innerStrText));
    }

    if (tailLastNewlineIdx != -1 && tailFirstNewlineIdx > headLastNewlineIdx) {
      listTexts.add(StringValue('\n'));
      if (tailLastNewlineIdx < str.length - 1) {
        final numSpaces = (str.length - tailLastNewlineIdx) - 1;
        final trailingSpaces = StringValue(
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

  void pushToOutputStreamIndividual(RuntimeObject obj) {
    final glue = obj as Glue?;
    final text = obj as StringValue?;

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
      final currEl = callStack.currentElement;
      if (currEl.type == PushPopType.function) {
        functionTrimIndex = currEl.functionStartInOuputStream;
      }

      // Do 2 things:
      //  - Find latest glue
      //  - Check whether we're in the middle of string evaluation
      // If we're in string eval within the current function, we
      // don't want to trim back further than the length of the current string.
      int glueTrimIndex = -1;
      for (int i = outputStream.length - 1; i >= 0; i--) {
        final o = outputStream[i];
        final c = o as ControlCommand?;
        final g = o as Glue?;

        // Find latest glue
        if (g != null) {
          glueTrimIndex = i;
          break;
        }
        // Don't function-trim past the start of a string evaluation section
        else if (c != null && c.commandType == ControlCommandType.beginString) {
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
          if (glueTrimIndex > -1) removeExistingGlue();

          // Tell all functions in callstack that we have seen proper text,
          // so trimming whitespace at the start is done.
          if (functionTrimIndex > -1) {
            final callstackElements = callStack.elements;
            for (int i = callstackElements.length - 1; i >= 0; i--) {
              final el = callstackElements[i];
              if (el.type == PushPopType.function) {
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
      outputStream.add(obj);
      outputStreamDirty();
    }
  }

  void trimNewlinesFromOutputStream() {
    int removeWhitespaceFrom = -1;

    // Work back from the end, and try to find the point where
    // we need to start removing content.
    //  - Simply work backwards to find the first newline in a string of whitespace
    // e.g. This is the content   \n   \n\n
    //                            ^---------^ whitespace to remove
    //                        ^--- first while loop stops here
    int i = outputStream.length - 1;
    while (i >= 0) {
      final obj = outputStream[i];
      final cmd = obj as ControlCommand?;
      final txt = obj as StringValue?;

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
        final text = outputStream[i] as StringValue?;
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
      final c = outputStream[i];
      if (c is Glue) {
        outputStream.removeAt(i);
      } else if (c is ControlCommand) {
        // e.g. BeginString
        break;
      }
    }

    outputStreamDirty();
  }

  bool get outputStreamEndsInNewline {
    if (outputStream.isNotEmpty) {
      for (int i = outputStream.length - 1; i >= 0; i--) {
        final obj = outputStream[i];
        if (obj is ControlCommand) // e.g. BeginString
          break;
        final text = obj as StringValue?;
        if (text != null) {
          if (text.isNewline)
            return true;
          else if (text.isNonWhitespace)
            break;
        }
      }
    }

    return false;
  }

  bool get outputStreamContainsContent {
    for (var content in outputStream) {
      if (content is StringValue) return true;
    }
    return false;
  }

  bool get inStringEvaluation {
    for (int i = outputStream.length - 1; i >= 0; i--) {
      final cmd = outputStream[i] as ControlCommand?;
      if (cmd != null && cmd.commandType == ControlCommandType.beginString) {
        return true;
      }
    }

    return false;
  }

  void pushEvaluationStack(RuntimeObject obj) {
    // Include metadata about the origin List for list values when
    // they're used, so that lower level functions can make use
    // of the origin list to get related items, or make comparisons
    // with the integer values etc.
    final listValue = obj as ListValue?;
    if (listValue != null) {
      // Update origin when list is has something to indicate the list origin
      final rawList = listValue.value;
      if (rawList.originNames != null) {
        if (rawList.origins == null) rawList.origins = [];
        rawList.origins.clear();

        for (var n in rawList.originNames!) {
          ListDefinition? def;
          story.listDefinitions.tryListGetDefinition(n, out: def);
          if (def != null && !rawList.origins!.contains(def)) {
            rawList.origins!.add(def);
          }
        }
      }
    }

    evaluationStack.add(obj);
  }

  RuntimeObject popEvaluationStack() {
    final obj = evaluationStack[evaluationStack.length - 1];
    evaluationStack.removeLast();
    return obj;
  }

  RuntimeObject peekEvaluationStack() {
    return evaluationStack[evaluationStack.length - 1];
  }

  List<RuntimeObject> popEvaluationStack(int numberOfObjects) {
    if (numberOfObjects > evaluationStack.length) {
      throw Exception('trying to pop too many objects');
    }

    final popped = evaluationStack.sublist(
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

    currentPointer = Pointer.nullPointer;
    previousPointer = Pointer.nullPointer;

    didSafeExit = true;
  }

  // Add the end of a function call, trim any whitespace from the end.
  // We always trim the start and end of the text that a function produces.
  // The start whitespace is discard as it is generated, and the end
  // whitespace is trimmed in one go here when we pop the function.
  void trimWhitespaceFromFunctionEnd() {
    assert(callStack.currentElement.type == PushPopType.function);

    var functionStartPoint =
        callStack.currentElement.functionStartInOuputStream;

    // If the start point has become -1, it means that some non-whitespace
    // text has been pushed, so it's safe to go as far back as we're able.
    if (functionStartPoint == -1) {
      functionStartPoint = 0;
    }

    // Trim whitespace from END of function call
    for (int i = outputStream.length - 1; i >= functionStartPoint; i--) {
      final obj = outputStream[i];
      final txt = obj as StringValue?;
      final cmd = obj as ControlCommand?;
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

  void popCallstack([PushPopType? popType]) {
    // Add the end of a function call, trim any whitespace from the end.
    if (callStack.currentElement.type == PushPopType.function) {
      trimWhitespaceFromFunctionEnd();
    }

    callStack.pop(popType);
  }

  // Don't make public since the method need to be wrapped in Story for visit counting
  void setChosenPath(Path path, bool incrementingTurnIndex) {
    // Changing direction, assume we need to clear current set of choices
    _currentFlow.currentChoices.clear();

    final newPointer = story.pointerAtPath(path);
    if (!newPointer.isNull && newPointer.index == -1) {
      newPointer.index = 0;
    }

    currentPointer = newPointer;

    if (incrementingTurnIndex) {
      currentTurnIndex++;
    }
  }

  void startFunctionEvaluationFromGame(
    Container funcContainer, [
    List<dynamic>? arguments,
  ]) {
    callStack.push(
      PushPopType.functionEvaluationFromGame,
      evaluationStack.length,
    );
    callStack.currentElement.currentPointer = Pointer.startOf(funcContainer);

    passArgumentsToEvaluationStack(arguments);
  }

  void passArgumentsToEvaluationStack([List<dynamic>? arguments]) {
    // Pass arguments onto the evaluation stack
    if (arguments != null) {
      for (var arg in arguments) {
        if (!(arg is int ||
            arg is double ||
            arg is String ||
            arg is bool ||
            arg is InkList)) {
          throw ArgumentError(
            'ink arguments when calling EvaluateFunction / ChoosePathStringWithParameters must be int, float, string, bool or InkList. Argument was ${arg == null ? "null" : arg.runtimeType}',
          );
        }

        pushEvaluationStack(Value.create(arg));
      }
    }
  }

  bool tryExitFunctionEvaluationFromGame() {
    if (callStack.currentElement.type ==
        PushPopType.functionEvaluationFromGame) {
      currentPointer = Pointer.nullPointer;
      didSafeExit = true;
      return true;
    }

    return false;
  }

  dynamic completeFunctionEvaluationFromGame() {
    if (callStack.currentElement.type !=
        PushPopType.functionEvaluationFromGame) {
      throw Exception(
        'Expected external function evaluation to be complete. Stack trace: ${callStack.callStackTrace}',
      );
    }

    final originalEvaluationStackHeight =
        callStack.currentElement.evaluationStackHeightWhenPushed;

    // Do we have a returned value?
    // Potentially pop multiple values off the stack, in case we need
    // to clean up after ourselves (e.g. caller of EvaluateFunction may
    // have passed too many arguments, and we currently have no way to check for that)
    RuntimeObject? returnedObj;
    while (evaluationStack.length > originalEvaluationStackHeight) {
      final poppedObj = popEvaluationStack();
      if (returnedObj == null) {
        returnedObj = poppedObj;
      }
    }

    // Finally, pop the external function evaluation
    popCallstack(PushPopType.functionEvaluationFromGame);

    // What did we get back?
    if (returnedObj != null) {
      if (returnedObj is Void) {
        return null;
      }

      // Some kind of value, if not void
      final returnVal = returnedObj as Value;

      // DivertTargets get returned as the string of components
      // (rather than a Path, which isn't public)
      if (returnVal.valueType == ValueType.divertTarget) {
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
      currentErrors ??= [];
      currentErrors!.add(message);
    } else {
      currentWarnings ??= [];
      currentWarnings!.add(message);
    }
  }

  int visitCountAtPathString(String pathString) {
    int? visitCountOut;

    if (_patch != null) {
      final container = story.contentAtPath(Path(pathString)).container;
      if (container == null) {
        throw Exception('Content at path not found: $pathString');
      }

      if (_patch!.tryGetVisitCount(container, out: visitCountOut)) {
        return visitCountOut!;
      }
    }

    return _visitCounts[pathString] ?? 0;
  }

  int visitCountForContainer(Container container) {
    if (!container.visitsShouldBeCounted) {
      story.error(
        'Read count for target (${container.name} - on ${container.debugMetadata}) unknown.',
      );
      return 0;
    }

    int count = 0;
    if (_patch != null && _patch!.tryGetVisitCount(container, out: count)) {
      return count;
    }

    final containerPathStr = container.path.toString();
    return _visitCounts[containerPathStr] ?? 0;
  }

  void incrementVisitCountForContainer(Container container) {
    if (_patch != null) {
      final currCount = visitCountForContainer(container);
      _patch!.setVisitCount(container, currCount + 1);
      return;
    }

    final containerPathStr = container.path.toString();
    final count = (_visitCounts[containerPathStr] ?? 0) + 1;
    _visitCounts[containerPathStr] = count;
  }

  void recordTurnIndexVisitToContainer(Container container) {
    if (_patch != null) {
      _patch!.setTurnIndex(container, currentTurnIndex);
      return;
    }

    final containerPathStr = container.path.toString();
    _turnIndices[containerPathStr] = currentTurnIndex;
  }

  int turnsSinceForContainer(Container container) {
    if (!container.turnIndexShouldBeCounted) {
      story.error(
        'TURNS_SINCE() for target (${container.name} - on ${container.debugMetadata}) unknown.',
      );
    }

    int? index;

    if (_patch != null && _patch!.tryGetTurnIndex(container, out: index)) {
      return currentTurnIndex - index!;
    }

    final containerPathStr = container.path.toString();
    index = _turnIndices[containerPathStr];
    if (index != null) {
      return currentTurnIndex - index;
    } else {
      return -1;
    }
  }

  String get currentFlowName => _currentFlow.name;

  bool get currentFlowIsDefaultFlow => _currentFlow.name == kDefaultFlowName;

  List<String> get aliveFlowNames {
    if (_aliveFlowNamesDirty) {
      _aliveFlowNames = [];

      if (_namedFlows != null) {
        for (var flowName in _namedFlows!.keys) {
          if (flowName != kDefaultFlowName) {
            _aliveFlowNames!.add(flowName);
          }
        }
      }

      _aliveFlowNamesDirty = false;
    }

    return _aliveFlowNames ?? [];
  }

  List<String>? _aliveFlowNames;

  bool get inExpressionEvaluation =>
      callStack.currentElement.inExpressionEvaluation;
  set inExpressionEvaluation(bool value) {
    callStack.currentElement.inExpressionEvaluation = value;
  }

  void switchFlowInternal(String flowName) {
    if (flowName.isEmpty) {
      throw Exception('Must pass a non-null string to Story.SwitchFlow');
    }

    if (_namedFlows == null) {
      _namedFlows = {};
      _namedFlows![kDefaultFlowName] = _currentFlow;
    }

    if (flowName == _currentFlow.name) {
      return;
    }

    Flow? flow;
    if (!_namedFlows!.containsKey(flowName)) {
      flow = Flow(flowName, story);
      _namedFlows![flowName] = flow;
      _aliveFlowNamesDirty = true;
    } else {
      flow = _namedFlows![flowName];
    }

    _currentFlow = flow!;
    variablesState.callStack = _currentFlow.callStack;

    // Cause text to be regenerated from output stream if necessary
    outputStreamDirty();
  }

  void switchToDefaultFlowInternal() {
    if (_namedFlows == null) return;
    switchFlowInternal(kDefaultFlowName);
  }

  void removeFlowInternal(String flowName) {
    if (flowName.isEmpty) {
      throw Exception('Must pass a non-null string to Story.DestroyFlow');
    }
    if (flowName == kDefaultFlowName) {
      throw Exception('Cannot destroy default flow');
    }

    // If we're currently in the flow that's being removed, switch back to default
    if (_currentFlow.name == flowName) {
      switchToDefaultFlowInternal();
    }

    _namedFlows!.remove(flowName);
    _aliveFlowNamesDirty = true;
  }

  StoryState copyAndStartPatching(bool forBackgroundSave) {
    final copy = StoryState(story);

    copy._patch = StatePatch(_patch);

    // Hijack the new default flow to become a copy of our current one
    // If the patch is applied, then this new flow will replace the old one in _namedFlows
    copy._currentFlow = Flow(_currentFlow.name, story);
    copy._currentFlow.callStack = CallStack(_currentFlow.callStack);
    copy._currentFlow.outputStream.addAll(_currentFlow.outputStream);
    copy.outputStreamDirty();

    // When background saving we need to make copies of choices since they each have
    // a snapshot of the thread at the time of generation since the game could progress
    // significantly and threads modified during the save process.
    // However, when doing internal saving and restoring of snapshots this isn't an issue,
    // and we can simply ref-copy the choices with their existing threads.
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
      copy._namedFlows = {};
      for (var namedFlow in _namedFlows!.entries) {
        copy._namedFlows![namedFlow.key] = namedFlow.value;
      }
      copy._namedFlows![_currentFlow.name] = copy._currentFlow;
      copy._aliveFlowNamesDirty = true;
    }

    if (hasError) {
      copy.currentErrors = [];
      copy.currentErrors!.addAll(currentErrors!);
    }
    if (hasWarning) {
      copy.currentWarnings = [];
      copy.currentWarnings!.addAll(currentWarnings!);
    }

    // ref copy - exactly the same variables state!
    // we're expecting not to read it only while in patch mode
    // (though the callstack will be modified)
    copy.variablesState = variablesState;
    copy.variablesState.callStack = copy.callStack;
    copy.variablesState.patch = copy._patch;

    copy.evaluationStack.addAll(evaluationStack);

    if (!divertedPointer.isNull) {
      copy.divertedPointer = divertedPointer;
    }

    copy.previousPointer = previousPointer;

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
      applyCountChanges(pathToCount.key, pathToCount.value, isVisit: true);
    }

    for (var pathToIndex in _patch!.turnIndices.entries) {
      applyCountChanges(pathToIndex.key, pathToIndex.value, isVisit: false);
    }

    _patch = null;
  }

  void applyCountChanges(
    Container container,
    int newCount, {
    required bool isVisit,
  }) {
    final counts = isVisit ? _visitCounts : _turnIndices;
    counts[container.path.toString()] = newCount;
  }
}
