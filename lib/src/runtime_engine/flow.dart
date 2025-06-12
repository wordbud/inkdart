import 'package:inkdart/src/runtime_engine/call_stack.dart';
import 'package:inkdart/src/runtime_engine/choice.dart';
import 'package:inkdart/src/runtime_engine/story.dart';
import 'package:inkdart/src/runtime_engine/object.dart';
import 'package:inkdart/src/engine/json.dart';

class Flow {
  final String name;
  late CallStack callStack;
  late List<RuntimeObject> outputStream;
  late List<Choice> currentChoices;

  Flow(this.name, Story story) {
    callStack = CallStack(story);
    outputStream = [];
    currentChoices = [];
  }

  Flow.fromJson(this.name, Story story, Map<String, dynamic> json) {
    callStack = CallStack(story);
    callStack.setJsonToken(json['callstack'] as Map<String, dynamic>, story);
    outputStream = Json.jArrayToRuntimeObjList(json['outputStream'] as List);
    currentChoices = Json.jArrayToRuntimeObjList<Choice>(
      json['currentChoices'] as List,
    );

    // choiceThreads is optional
    if (json.containsKey('choiceThreads')) {
      loadFlowChoiceThreads(
        json['choiceThreads'] as Map<String, dynamic>,
        story,
      );
    }
  }

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    json['callstack'] = callStack.toJson();
    json['outputStream'] = Json.writeListRuntimeObjs(outputStream);

    // Handle choiceThreads
    bool hasChoiceThreads = false;
    Map<String, dynamic> choiceThreads = {};

    for (var choice in currentChoices) {
      final threadIndex = choice.threadAtGeneration?.threadIndex;
      if (threadIndex != null) {
        choice.originalThreadIndex = threadIndex;
      }

      if (threadIndex != null &&
          callStack.threadWithIndex(threadIndex) == null) {
        hasChoiceThreads = true;
        choiceThreads[threadIndex.toString()] = choice.threadAtGeneration
            ?.toJson();
      }
    }

    if (hasChoiceThreads) {
      json['choiceThreads'] = choiceThreads;
    }

    json['currentChoices'] = currentChoices.map((c) => c.toJson()).toList();

    return json;
  }

  void loadFlowChoiceThreads(Map<String, dynamic> jChoiceThreads, Story story) {
    for (var choice in currentChoices) {
      final threadIndex = choice.originalThreadIndex;
      if (threadIndex != null) {
        var foundActiveThread = callStack.threadWithIndex(threadIndex);
        if (foundActiveThread != null) {
          choice.threadAtGeneration = foundActiveThread.copy();
        } else {
          var jSavedChoiceThread =
              jChoiceThreads[threadIndex.toString()] as Map<String, dynamic>;
          choice.threadAtGeneration = CallStack.Thread.fromJson(
            jSavedChoiceThread,
            story,
          );
        }
      }
    }
  }
}
