import 'dart:collection';
import 'json_serialisation.dart';
import 'pointer.dart';
import 'simple_json.dart';
import 'story.dart';
import 'push_pop.dart';
import 'object.dart';
import 'path.dart';
import 'value.dart';

class RuntimeCallStackElement {
  RuntimePointer currentPointer;
  bool inExpressionEvaluation;
  Map<String, RuntimeObject> temporaryVariables;
  RuntimePushPopType type;
  int evaluationStackHeightWhenPushed = 0;
  int functionStartInOuputStream = 0;

  RuntimeCallStackElement(
    this.type,
    this.currentPointer, {
    this.inExpressionEvaluation = false,
  }) : temporaryVariables = HashMap<String, RuntimeObject>();

  RuntimeCallStackElement copy() {
    var copy = RuntimeCallStackElement(
      type,
      currentPointer,
      inExpressionEvaluation: inExpressionEvaluation,
    );
    copy.temporaryVariables = HashMap<String, RuntimeObject>.from(
      temporaryVariables,
    );
    copy.evaluationStackHeightWhenPushed = evaluationStackHeightWhenPushed;
    copy.functionStartInOuputStream = functionStartInOuputStream;
    return copy;
  }
}

// ============================================================================

class RuntimeCallStackThread {
  //----------------------------
  // INSTANCE VARIABLES

  List<RuntimeCallStackElement> callstack = [];
  int threadIndex = 0;
  RuntimePointer previousPointer = RuntimePointer.nullPointer;

  //----------------------------
  // CONSTRUCTORS

  RuntimeCallStackThread();

  RuntimeCallStackThread.fromJson(
    Map<String, dynamic> jThreadObj,
    RuntimeStory storyContext,
  ) {
    threadIndex = jThreadObj["threadIndex"] as int;

    List<dynamic> jThreadCallstack = jThreadObj["callstack"] as List<dynamic>;
    for (var jElTok in jThreadCallstack) {
      var jElementObj = jElTok as Map<String, dynamic>;

      RuntimePushPopType pushPopType =
          RuntimePushPopType.values[jElementObj["type"] as int];

      RuntimePointer pointer = RuntimePointer.nullPointer;

      String? currentContainerPathStr;
      if (jElementObj.containsKey("cPath")) {
        currentContainerPathStr = jElementObj["cPath"].toString();

        var threadPointerResult = storyContext.contentAtPath(
          RuntimePath.fromComponentsString(currentContainerPathStr),
        );
        pointer.container = threadPointerResult.container;
        pointer.index = jElementObj["idx"] as int;

        if (threadPointerResult.obj == null) {
          throw Exception(
            "When loading state, internal story location couldn't be found: "
            "$currentContainerPathStr. Has the story changed since this save "
            "data was created?",
          );
        } else if (threadPointerResult.approximate) {
          if (pointer.container != null) {
            storyContext.warning(
              "When loading state, exact internal story location couldn't be "
              "found: '$currentContainerPathStr', so it was approximated to "
              "'${pointer.container?.path}' to recover. Has the story changed "
              "since this save data was created?",
            );
          } else {
            storyContext.warning(
              "When loading state, exact internal story location couldn't be "
              "found: '$currentContainerPathStr' and it may not be recoverable."
              " Has the story changed since this save data was created?",
            );
          }
        }
      }

      bool inExpressionEvaluation = jElementObj["exp"] as bool;

      var el = RuntimeCallStackElement(
        pushPopType,
        pointer,
        inExpressionEvaluation: inExpressionEvaluation,
      );

      if (jElementObj.containsKey("temp")) {
        el.temporaryVariables = RuntimeJson.jObjectToDictionaryRuntimeObjs(
          jElementObj["temp"] as Map<String, dynamic>,
        );
      } else {
        el.temporaryVariables.clear();
      }

      callstack.add(el);
    }

    if (jThreadObj.containsKey("previousContentObject")) {
      var prevPath = RuntimePath.fromComponentsString(
        jThreadObj["previousContentObject"] as String,
      );
      previousPointer = storyContext.pointerAtPath(prevPath);
    }
  }

  RuntimeCallStackThread copy() {
    var copy = RuntimeCallStackThread();
    copy.threadIndex = threadIndex;
    for (var e in callstack) {
      copy.callstack.add(e.copy());
    }
    copy.previousPointer = previousPointer;
    return copy;
  }

  //----------------------------
  // PUBLIC METHODS

  void writeJson(RuntimeSimpleJsonWriter writer) {
    writer.writeObjectStart();

    // callstack
    writer.writePropertyStart("callstack");
    writer.writeArrayStart();
    for (var el in callstack) {
      writer.writeObjectStart();
      if (!el.currentPointer.isNull) {
        writer.writeProperty(
          "cPath",
          (w) =>
              w.writeString(el.currentPointer.container!.path.componentsString),
        );
        writer.writeProperty("idx", (w) => w.writeInt(el.currentPointer.index));
      }

      writer.writeProperty(
        "exp",
        (w) => w.writeBool(el.inExpressionEvaluation),
      );
      writer.writeProperty("type", (w) => w.writeInt(el.type.index));

      if (el.temporaryVariables.isNotEmpty) {
        writer.writePropertyStart("temp");
        RuntimeJson.writeDictionaryRuntimeObjs(writer, el.temporaryVariables);
        writer.writePropertyEnd();
      }

      writer.writeObjectEnd();
    }
    writer.writeArrayEnd();
    writer.writePropertyEnd();

    // threadIndex
    writer.writeProperty("threadIndex", (w) => w.writeInt(threadIndex));

    if (!previousPointer.isNull) {
      writer.writeProperty(
        "previousContentObject",
        (w) => w.writeString(previousPointer.resolve()!.path.toString()),
      );
    }

    writer.writeObjectEnd();
  }
}

// ============================================================================

class RuntimeCallStack {
  //----------------------------
  // INSTANCE VARIABLES

  List<RuntimeCallStackThread> _threads = [];
  int _threadCounter = 0;
  late RuntimePointer _startOfRoot;

  //----------------------------
  // GETTERS & SETTERS

  List<RuntimeCallStackElement> get elements => callStack;

  int get depth => elements.length;

  RuntimeCallStackElement get currentElement {
    var thread = _threads[_threads.length - 1];
    var cs = thread.callstack;
    return cs[cs.length - 1];
  }

  int get currentElementIndex => callStack.length - 1;

  RuntimeCallStackThread get currentThread => _threads[_threads.length - 1];
  set currentThread(RuntimeCallStackThread value) {
    assert(
      _threads.length == 1,
      "Shouldn't be directly setting the current thread when we have a stack "
      "of them",
    );
    _threads.clear();
    _threads.add(value);
  }

  bool get canPop => callStack.length > 1;

  bool get canPopThread => _threads.length > 1 && !elementIsEvaluateFromGame;

  bool get elementIsEvaluateFromGame =>
      currentElement.type == RuntimePushPopType.functionEvaluationFromGame;

  List<RuntimeCallStackElement> get callStack => currentThread.callstack;

  String get callStackTrace {
    var sb = StringBuffer();

    for (var t = 0; t < _threads.length; t++) {
      var thread = _threads[t];
      var isCurrent = (t == _threads.length - 1);
      sb.writeln(
        "=== THREAD ${t + 1}/${_threads.length} ${isCurrent ? "(current) " : ""}===",
      );

      for (var i = 0; i < thread.callstack.length; i++) {
        if (thread.callstack[i].type == RuntimePushPopType.function) {
          sb.write("  [FUNCTION] ");
        } else {
          sb.write("  [TUNNEL] ");
        }

        var pointer = thread.callstack[i].currentPointer;
        if (!pointer.isNull) {
          sb.write("<SOMEWHERE IN ");
          sb.write(pointer.container?.path.toString());
          sb.writeln(">");
        }
      }
    }

    return sb.toString();
  }

  //----------------------------
  // CONSTRUCTORS

  RuntimeCallStack(RuntimeStory storyContext) {
    _startOfRoot = RuntimePointer.startOf(storyContext.rootContentContainer);
    reset();
  }

  RuntimeCallStack.copy(RuntimeCallStack toCopy) {
    _threads = <RuntimeCallStackThread>[];
    for (var otherThread in toCopy._threads) {
      _threads.add(otherThread.copy());
    }
    _threadCounter = toCopy._threadCounter;
    _startOfRoot = toCopy._startOfRoot;
  }

  //----------------------------
  // PUBLIC METHODS

  void reset() {
    _threads = <RuntimeCallStackThread>[];
    _threads.add(RuntimeCallStackThread());

    _threads[0].callstack.add(
      RuntimeCallStackElement(RuntimePushPopType.tunnel, _startOfRoot),
    );
  }

  void setJsonToken(Map<String, dynamic> jObject, RuntimeStory storyContext) {
    _threads.clear();

    var jThreads = jObject["threads"] as List<dynamic>;

    for (var jThreadTok in jThreads) {
      var jThreadObj = jThreadTok as Map<String, dynamic>;
      var thread = RuntimeCallStackThread.fromJson(jThreadObj, storyContext);
      _threads.add(thread);
    }

    _threadCounter = jObject["threadCounter"] as int;
    _startOfRoot = RuntimePointer.startOf(storyContext.rootContentContainer);
  }

  void writeJson(RuntimeSimpleJsonWriter w) {
    w.writeObject((writer) {
      writer.writePropertyStart("threads");
      {
        writer.writeArrayStart();

        for (var thread in _threads) {
          thread.writeJson(writer);
        }

        writer.writeArrayEnd();
      }
      writer.writePropertyEnd();

      writer.writePropertyStart("threadCounter");
      {
        writer.writeInt(_threadCounter);
      }
      writer.writePropertyEnd();
    });
  }

  void pushThread() {
    var newThread = currentThread.copy();
    _threadCounter++;
    newThread.threadIndex = _threadCounter;
    _threads.add(newThread);
  }

  RuntimeCallStackThread forkThread() {
    var forkedThread = currentThread.copy();
    _threadCounter++;
    forkedThread.threadIndex = _threadCounter;
    return forkedThread;
  }

  void popThread() {
    if (canPopThread) {
      _threads.remove(currentThread);
    } else {
      throw Exception("Can't pop thread");
    }
  }

  void push(
    RuntimePushPopType type, {
    int externalEvaluationStackHeight = 0,
    int outputStreamLengthWithPushed = 0,
  }) {
    // When pushing to callstack, maintain the current content path, but jump
    // out of expressions by default
    var element = RuntimeCallStackElement(
      type,
      currentElement.currentPointer,
      inExpressionEvaluation: false,
    );

    element.evaluationStackHeightWhenPushed = externalEvaluationStackHeight;
    element.functionStartInOuputStream = outputStreamLengthWithPushed;

    callStack.add(element);
  }

  bool canPopType([RuntimePushPopType? type]) {
    if (!canPop) return false;
    if (type == null) return true;
    return currentElement.type == type;
  }

  void pop([RuntimePushPopType? type]) {
    if (canPopType(type)) {
      callStack.removeLast();
      return;
    } else {
      throw Exception("Mismatched push/pop in Callstack");
    }
  }

  RuntimeObject? getTemporaryVariableWithName(
    String? name, {
    int contextIndex = -1,
  }) {
    // contextIndex 0 means global, so index is actually 1-based
    if (contextIndex == -1) contextIndex = currentElementIndex + 1;

    var contextElement = callStack[contextIndex - 1];

    return contextElement.temporaryVariables[name];
  }

  void setTemporaryVariable(
    String name,
    RuntimeObject value, {
    bool declareNew = false,
    int contextIndex = -1,
  }) {
    if (contextIndex == -1) contextIndex = currentElementIndex + 1;

    var contextElement = callStack[contextIndex - 1];

    if (!declareNew && !contextElement.temporaryVariables.containsKey(name)) {
      throw Exception("Could not find temporary variable to set: $name");
    }

    var oldValue = contextElement.temporaryVariables[name];
    if (oldValue != null) {
      RuntimeListValue.retainListOriginsForAssignment(oldValue, value);
    }

    contextElement.temporaryVariables[name] = value;
  }

  int contextForVariableNamed(String name) {
    // Current temporary context?
    // (Shouldn't attempt to access contexts higher in the callstack.)
    if (currentElement.temporaryVariables.containsKey(name)) {
      return currentElementIndex + 1;
    }

    // Global
    return 0;
  }

  RuntimeCallStackThread? threadWithIndex(int index) {
    try {
      return _threads.firstWhere((t) => t.threadIndex == index);
    } catch (e) {
      return null;
    }
  }
}
