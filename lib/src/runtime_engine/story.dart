import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:inkdart/src/runtime_engine/container.dart';
import 'package:inkdart/src/runtime_engine/choice.dart';
import 'package:inkdart/src/runtime_engine/story_state.dart';
import 'package:inkdart/src/runtime_engine/variables_state.dart';
import 'package:inkdart/src/runtime_engine/list_definitions_origin.dart';
import 'package:inkdart/src/runtime_engine/list_definition.dart';
import 'package:inkdart/src/runtime_engine/path.dart';
import 'package:inkdart/src/runtime_engine/pointer.dart';
import 'package:inkdart/src/runtime_engine/search_result.dart';
import 'package:inkdart/src/runtime_engine/profiler.dart';

class Story {
  static const int inkVersionCurrent = 21;
  static const int inkVersionMinimumCompatible = 18;

  final List<Choice> currentChoices = [];
  String? _currentText;
  List<String>? _currentTags;
  List<String> get currentErrors => _state.currentErrors;
  List<String> get currentWarnings => _state.currentWarnings;
  String get currentFlowName => _state.currentFlowName;
  bool get currentFlowIsDefaultFlow => _state.currentFlowIsDefaultFlow;
  List<String> get aliveFlowNames => _state.aliveFlowNames;
  bool get hasError => _state.hasError;
  bool get hasWarning => _state.hasWarning;
  VariablesState get variablesState => _state.variablesState;
  ListDefinitionsOrigin? listDefinitions;
  StoryState get state => _state;

  // Events
  void Function(String)? onError;
  void Function()? onDidContinue;
  void Function(Choice)? onMakeChoice;
  void Function(String, List<dynamic>)? onEvaluateFunction;
  void Function(String, List<dynamic>, String, dynamic)?
  onCompleteEvaluateFunction;
  void Function(String, List<dynamic>)? onChoosePathString;

  late StoryState _state;
  late Container _mainContentContainer;
  ListDefinitionsOrigin? _listDefinitions;
  bool _hasValidatedExternals = false;
  Container? _temporaryEvaluationContainer;
  bool _asyncContinueActive = false;
  StoryState? _stateSnapshotAtLastNewline;
  bool _sawLookaheadUnsafeFunctionAfterNewline = false;
  int _recursiveContinueCount = 0;
  bool _asyncSaving = false;
  Profiler? _profiler;

  Story(Container contentContainer, [List<ListDefinition>? lists]) {
    _mainContentContainer = contentContainer;
    if (lists != null) {
      _listDefinitions = ListDefinitionsOrigin(lists);
    }
    _state = StoryState(this);
    ResetState();
  }

  Story.fromJson(String jsonString) : currentChoices = [] {
    final json = jsonDecode(jsonString);
    _mainContentContainer = Container.fromJson(json['contentContainer']);
    if (json['listDefinitions'] != null) {
      _listDefinitions = ListDefinitionsOrigin.fromJson(
        json['listDefinitions'],
      );
    }
    _state = StoryState(this);
    ResetState();
  }

  String toJson() {
    final writer = StringBuffer();
    toJsonWriter(writer);
    return writer.toString();
  }

  void toJsonWriter(StringBuffer writer) {
    writer.write('{');
    writer.write('"contentContainer":');
    _mainContentContainer.toJson(writer);
    if (_listDefinitions != null) {
      writer.write(',"listDefinitions":');
      _listDefinitions!.toJson(writer);
    }
    writer.write('}');
  }

  void ResetState() {
    _state = StoryState(this);
    _state.variablesState = VariablesState(this);
    ResetErrors();
    ResetCallstack();
    ResetGlobals();
  }

  void ResetErrors() {
    _state.currentErrors.clear();
    _state.currentWarnings.clear();
  }

  void ResetCallstack() {
    _state.callStack.Clear();
  }

  void ResetGlobals() {
    if (_mainContentContainer.namedContent.containsKey('global decl')) {
      var originalPointer = _state.currentPointer;
      ChoosePath(Path.fromString('global decl'));
      Continue();
      _state.currentPointer = originalPointer;
    }
  }

  void SwitchFlow(String flowName) {
    if (flowName == currentFlowName) return;
    if (!aliveFlowNames.contains(flowName)) {
      Error("Cannot switch to non-existent flow: $flowName");
      return;
    }
    _state.currentFlowName = flowName;
    _state.currentFlowIsDefaultFlow = flowName == 'DEFAULT_FLOW';
  }

  void RemoveFlow(String flowName) {
    if (flowName == 'DEFAULT_FLOW') {
      Error("Cannot remove default flow");
      return;
    }
    if (!aliveFlowNames.contains(flowName)) {
      Error("Cannot remove non-existent flow: $flowName");
      return;
    }
    _state.aliveFlowNames.remove(flowName);
  }

  void SwitchToDefaultFlow() {
    SwitchFlow('DEFAULT_FLOW');
  }

  String Continue() {
    if (!canContinue) {
      Error(
        "Story cannot continue - should check canContinue before calling Continue",
      );
      return '';
    }

    _currentText = '';
    _currentTags = null;

    var outputStreamEndsInNewline = false;
    var contentProcessed = false;

    while (canContinue) {
      var text = ContinueSingleStep();
      if (text != null) {
        _currentText = text;
        outputStreamEndsInNewline = text.endsWith('\n');
      }
      contentProcessed = true;
    }

    if (!contentProcessed) {
      Error(
        "Story content required, but ink ended early. See debugging output.",
      );
    }

    onDidContinue?.call();

    return _currentText ?? '';
  }

  bool get canContinue {
    return _state.currentPointer != null && !_state.hasError;
  }

  bool get asyncContinueComplete {
    return !_asyncContinueActive;
  }

  void ContinueAsync(int millisecsLimitAsync) {
    if (_asyncContinueActive) {
      Error(
        "Story is already in async continue. Should call ContinueAsync only once.",
      );
      return;
    }

    _asyncContinueActive = true;
    ContinueInternal(millisecsLimitAsync);
  }

  void ContinueInternal([int millisecsLimitAsync = 0]) {
    var startTime = DateTime.now().millisecondsSinceEpoch;
    var outputStreamEndsInNewline = false;
    var contentProcessed = false;

    while (canContinue) {
      var text = ContinueSingleStep();
      if (text != null) {
        _currentText = text;
        outputStreamEndsInNewline = text.endsWith('\n');
      }
      contentProcessed = true;

      if (millisecsLimitAsync > 0) {
        var currentTime = DateTime.now().millisecondsSinceEpoch;
        var elapsed = currentTime - startTime;
        if (elapsed > millisecsLimitAsync) {
          _asyncContinueActive = false;
          return;
        }
      }
    }

    if (!contentProcessed) {
      Error(
        "Story content required, but ink ended early. See debugging output.",
      );
    }

    _asyncContinueActive = false;
    onDidContinue?.call();
  }

  String? ContinueSingleStep() {
    if (!canContinue) return null;

    var currentContentObj = _state.currentPointer?.Resolve();
    if (currentContentObj == null) return null;

    var text = '';
    var isNewline = false;

    if (currentContentObj is Container) {
      VisitContainer(currentContentObj as Container, true);
    } else {
      text = currentContentObj.toString();
      isNewline = text == '\n';
    }

    if (isNewline) {
      _stateSnapshotAtLastNewline = _state.CopyStateForBackgroundThreadSave();
    }

    NextContent();

    return text;
  }

  void VisitContainer(Container container, bool atStart) {
    if (container.visitsShouldBeCounted) {
      if (atStart) {
        container.visits++;
      }
    }

    if (container.turnIndexShouldBeCounted) {
      if (atStart) {
        container.turnIndex++;
      }
    }
  }

  void NextContent() {
    if (_state.currentPointer == null) return;

    var successfulPointerIncrement = IncrementContentPointer();
    if (!successfulPointerIncrement) {
      _state.currentPointer = null;
    }
  }

  bool IncrementContentPointer() {
    var pointer = _state.currentPointer;
    if (pointer == null) return false;

    var index = pointer.index;
    var container = pointer.container;

    if (container == null) return false;

    index++;
    if (index >= container.content.length) {
      return false;
    }

    _state.currentPointer = Pointer(container, index);
    return true;
  }

  void ChoosePathString(
    String path, {
    bool resetCallstack = true,
    List<dynamic>? arguments,
  }) {
    ChoosePath(Path.fromString(path), resetCallstack);
    if (arguments != null) {
      onChoosePathString?.call(path, arguments);
    }
  }

  void ChoosePath(Path p, [bool incrementingTurnIndex = true]) {
    var targetContent = ContentAtPath(p);
    if (targetContent.obj == null) {
      Error("Failed to find content at path: $p");
      return;
    }

    if (incrementingTurnIndex) {
      _state.turnIndex++;
    }

    _state.currentPointer = Pointer(targetContent.obj as Container, 0);
  }

  void ChooseChoiceIndex(int choiceIdx) {
    var choices = currentChoices;
    if (choiceIdx < 0 || choiceIdx >= choices.length) {
      Error("Choice index out of range: $choiceIdx");
      return;
    }

    var choiceToChoose = choices[choiceIdx];
    ChoosePath(choiceToChoose.targetPath!);
  }

  SearchResult ContentAtPath(Path path) {
    if (path.isRelative) {
      Error("Expected absolute path for ContentAtPath");
      return SearchResult(null);
    }

    var container = _mainContentContainer;
    var pathLengthToUse = path.length;

    for (var i = 0; i < pathLengthToUse; i++) {
      var comp = path.GetComponent(i);
      if (comp == null) {
        return SearchResult(null);
      }

      var foundContent = container.ContentWithPathComponent(comp);
      if (foundContent == null) {
        return SearchResult(null);
      }

      if (foundContent is Container) {
        container = foundContent;
      } else {
        return SearchResult(foundContent);
      }
    }

    return SearchResult(container);
  }

  void Error(String message) {
    _state.currentErrors.add(message);
    onError?.call(message);
  }

  void Warning(String message) {
    _state.currentWarnings.add(message);
  }
}
