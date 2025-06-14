import 'call_stack.dart';
import 'choice.dart';
import 'json_serialisation.dart';
import 'story.dart';
import 'object.dart';
import 'simple_json.dart';

class Flow {
  //----------------------------
  // INSTANCE VARIABLES

  final String name;
  final CallStack callStack;
  final List<RuntimeObject> outputStream;
  final List<Choice> currentChoices;

  //----------------------------
  // CONSTRUCTORS

  Flow(this.name, Story story)
    : callStack = CallStack(story),
      outputStream = [],
      currentChoices = [];

  Flow.fromJson(this.name, Story story, Map<String, dynamic> json)
    : callStack = CallStack(story),
      outputStream = RuntimeJson.jArrayToRuntimeObjList(
        json['outputStream'] as List,
      ),
      currentChoices = RuntimeJson.jArrayToRuntimeObjList<Choice>(
        json['currentChoices'] as List,
      ) {
    callStack.setJsonToken(json['callstack'] as Map<String, dynamic>, story);

    // choiceThreads is optional
    if (json.containsKey('choiceThreads')) {
      loadFlowChoiceThreads(
        json['choiceThreads'] as Map<String, dynamic>,
        story,
      );
    }
  }

  //----------------------------
  // PUBLIC METHODS

  void writeJson(SimpleJsonWriter writer) {
    writer.writeObjectStart();

    writer.writeProperty("callstack", (w) => callStack.writeJson(w));
    writer.writeProperty(
      "outputStream",
      (w) => RuntimeJson.writeListRuntimeObjs(w, outputStream),
    );

    // choiceThreads: optional
    // Has to come BEFORE the choices themselves are written out
    // since the originalThreadIndex of each choice needs to be set
    bool hasChoiceThreads = false;
    for (var choice in currentChoices) {
      final threadIndex = choice.threadAtGeneration?.threadIndex;
      if (threadIndex != null) {
        choice.originalThreadIndex = threadIndex;
      }

      if (threadIndex != null &&
          callStack.threadWithIndex(threadIndex) == null) {
        if (!hasChoiceThreads) {
          hasChoiceThreads = true;
          writer.writeProperty("choiceThreads", (w) {
            w.writeObjectStart();
            for (var c in currentChoices) {
              if (c.threadAtGeneration?.threadIndex == threadIndex) {
                writer.writeProperty(
                  threadIndex.toString(),
                  (w) => c.threadAtGeneration?.writeJson(w),
                );
              }
            }
            w.writeObjectEnd();
          });
        }
      }
    }

    writer.writeProperty("currentChoices", (w) {
      w.writeArrayStart();
      for (var c in currentChoices) {
        RuntimeJson.writeChoice(w, c);
      }
      w.writeArrayEnd();
    });

    writer.writeObjectEnd();
  }

  // Used both to load old format and current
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
          choice.threadAtGeneration = CallStackThread.fromJson(
            jSavedChoiceThread,
            story,
          );
        }
      }
    }
  }
}
