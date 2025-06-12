import 'call_stack.dart';
import 'pointer.dart';
import 'path.dart';
import 'story.dart';
import '../engine/json.dart';
import 'simple_json.dart';
import 'push_pop.dart';

class Thread {
  List<CallStackElement> callstack = [];
  int threadIndex = 0;
  Pointer previousPointer = Pointer.null_;

  Thread();

  Thread.fromJson(Map<String, dynamic> jThreadObj, Story storyContext) {
    threadIndex = jThreadObj["threadIndex"] as int;

    var jThreadCallstack = jThreadObj["callstack"] as List<dynamic>;
    for (var jElTok in jThreadCallstack) {
      var jElementObj = jElTok as Map<String, dynamic>;
      var pushPopType = PushPopType.values[jElementObj["type"] as int];

      var pointer = Pointer.null_;

      if (jElementObj.containsKey("cPath")) {
        var currentContainerPathStr = jElementObj["cPath"] as String;
        var threadPointerResult = storyContext.contentAtPath(
          Path.fromString(currentContainerPathStr),
        );
        pointer.container = threadPointerResult.container;
        pointer.index = jElementObj["idx"] as int;

        if (threadPointerResult.obj == null) {
          throw Exception(
            "When loading state, internal story location couldn't be found: $currentContainerPathStr. Has the story changed since this save data was created?",
          );
        }
      }

      var el = CallStackElement(
        pushPopType,
        pointer,
        inExpressionEvaluation: jElementObj["exp"] as bool,
      );
      if (jElementObj.containsKey("temp")) {
        el.temporaryVariables = Json.jObjectToDictionaryRuntimeObjs(
          jElementObj["temp"] as Map<String, dynamic>,
        );
      } else {
        el.temporaryVariables.clear();
      }

      callstack.add(el);
    }

    if (jThreadObj.containsKey("previousContentObject")) {
      var prevPath = Path.fromString(
        jThreadObj["previousContentObject"] as String,
      );
      previousPointer = storyContext.pointerAtPath(prevPath);
    }
  }

  Thread copy() {
    var copy = Thread();
    copy.threadIndex = threadIndex;
    for (var e in callstack) {
      copy.callstack.add(e.copy());
    }
    copy.previousPointer = previousPointer;
    return copy;
  }

  void writeJson(SimpleJsonWriter writer) {
    writer.writeObjectStart();

    // callstack
    writer.writePropertyStart("callstack");
    writer.writeArrayStart();
    for (var el in callstack) {
      writer.writeObjectStart();
      if (!el.currentPointer.isNull) {
        writer.writeProperty(
          "cPath",
          el.currentPointer.container!.path.componentsString,
        );
        writer.writeProperty("idx", el.currentPointer.index);
      }

      writer.writeProperty("exp", el.inExpressionEvaluation);
      writer.writeProperty("type", el.type.index);

      if (el.temporaryVariables.isNotEmpty) {
        writer.writePropertyStart("temp");
        Json.writeDictionaryRuntimeObjs(writer, el.temporaryVariables);
        writer.writePropertyEnd();
      }

      writer.writeObjectEnd();
    }
    writer.writeArrayEnd();
    writer.writePropertyEnd();

    // threadIndex
    writer.writeProperty("threadIndex", threadIndex);

    if (!previousPointer.isNull) {
      writer.writeProperty(
        "previousContentObject",
        previousPointer.resolve()!.path.toString(),
      );
    }

    writer.writeObjectEnd();
  }
}
