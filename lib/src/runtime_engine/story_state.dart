import 'package:inkdart/src/runtime_engine/call_stack.dart';
import 'package:inkdart/src/runtime_engine/variables_state.dart';
import 'package:inkdart/src/runtime_engine/pointer.dart';
import 'package:inkdart/src/runtime_engine/story.dart';

class StoryState {
  final Story story;
  late VariablesState variablesState;
  final CallStack callStack = CallStack();
  final List<String> currentErrors = [];
  final List<String> currentWarnings = [];
  String currentFlowName = 'DEFAULT_FLOW';
  bool currentFlowIsDefaultFlow = true;
  final List<String> aliveFlowNames = ['DEFAULT_FLOW'];
  Pointer? currentPointer;
  int turnIndex = 0;

  StoryState(this.story) {
    variablesState = VariablesState(story);
  }

  bool get hasError => currentErrors.isNotEmpty;
  bool get hasWarning => currentWarnings.isNotEmpty;

  StoryState CopyStateForBackgroundThreadSave() {
    var copy = StoryState(story);
    copy.variablesState = variablesState;
    copy.currentFlowName = currentFlowName;
    copy.currentFlowIsDefaultFlow = currentFlowIsDefaultFlow;
    copy.aliveFlowNames.addAll(aliveFlowNames);
    copy.currentPointer = currentPointer;
    copy.turnIndex = turnIndex;
    return copy;
  }
}
