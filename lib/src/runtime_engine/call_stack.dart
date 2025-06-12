import 'dart:collection';
import 'package:inkdart/src/runtime_engine/pointer.dart';
import 'package:inkdart/src/runtime_engine/story.dart';
import 'package:inkdart/src/runtime_engine/push_pop.dart';
import 'package:inkdart/src/runtime_engine/object.dart';
import 'package:inkdart/src/runtime_engine/path.dart';
import 'package:inkdart/src/engine/json.dart';

class CallStackElement {
  Pointer currentPointer;
  bool inExpressionEvaluation;
  Map<String, Object> temporaryVariables;
  PushPopType type;
  int evaluationStackHeightWhenPushed;
  int functionStartInOuputStream;

  CallStackElement(PushPopType type, Pointer pointer, {bool inExpressionEvaluation = false}) {
    this.currentPointer = pointer;
    this.inExpressionEvaluation = inExpressionEvaluation;
    this.temporaryVariables = HashMap<String, Object>();
    this.type = type;
  }

  CallStackElement copy() {
    var copy = CallStackElement(this.type, currentPointer, inExpressionEvaluation: this.inExpressionEvaluation);
    copy.temporaryVariables = HashMap<String, Object>.from(this.temporaryVariables);
    copy.evaluationStackHeightWhenPushed = evaluationStackHeightWhenPushed;
    copy.functionStartInOuputStream = functionStartInOuputStream;
    return copy;
  }
}

class CallStackThread {
  List<CallStackElement> callstack;
  int threadIndex;
  Pointer previousPointer;

  CallStackThread() {
    callstack = <CallStackElement>[];
  }

  CallStackThread.fromJson(Map<String, dynamic> jThreadObj, Story storyContext) : this() {
    threadIndex = jThreadObj["threadIndex"] as int;

    List<dynamic> jThreadCallstack = jThreadObj["callstack"] as List<dynamic>;
    for (var jElTok in jThreadCallstack) {
      var jElementObj = jElTok as Map<String, dynamic>;

      PushPopType pushPopType = PushPopType.values[jElementObj["type"] as int];

      Pointer pointer = Pointer.null_;

      String? currentContainerPathStr;
      if (jElementObj.containsKey("cPath")) {
        currentContainerPathStr = jElementObj["cPath"].toString();

        var threadPointerResult = storyContext.contentAtPath(Path(currentContainerPathStr));
        pointer.container = threadPointerResult.container;
        pointer.index = jElementObj["idx"] as int;

        if (threadPointerResult.obj == null) {
          throw Exception("When loading state, internal story location couldn't be found: $currentContainerPathStr. Has the story changed since this save data was created?");
        } else if (threadPointerResult.approximate) {
          if (pointer.container != null) {
            storyContext.warning("When loading state, exact internal story location couldn't be found: '$currentContainerPathStr', so it was approximated to '${pointer.container.path}' to recover. Has the story changed since this save data was created?");
          } else {
            storyContext.warning("When loading state, exact internal story location couldn't be found: '$currentContainerPathStr' and it may not be recoverable. Has the story changed since this save data was created?");
          }
        }
      }

      bool inExpressionEvaluation = jElementObj["exp"] as bool;

      var el = CallStackElement(pushPopType, pointer, inExpressionEvaluation: inExpressionEvaluation);

      if (jElementObj.containsKey("temp")) {
        el.temporaryVariables = Json.jObjectToDictionaryRuntimeObjs(jElementObj["temp"] as Map<String, dynamic>);
      } else {
        el.temporaryVariables.clear();
      }

      callstack.add(el);
    }

    if (jThreadObj.containsKey("previousContentObject")) {
      var prevPath = Path(jThreadObj["previousContentObject"] as String);
      previousPointer = storyContext.pointerAtPath(prevPath);
    }
  }

  CallStackThread copy() {
    var copy = CallStackThread();
    copy.threadIndex = threadIndex;
    for (var e in callstack) {
      copy.callstack.add(e.copy());
    }
    copy.previousPointer = previousPointer;
    return copy;
  }

  void writeJson(SimpleJson.Writer writer) {
    writer.writeObjectStart();

    // callstack
    writer.writePropertyStart("callstack");
    writer.writeArrayStart();
    for (var el in callstack) {
      writer.writeObjectStart();
      if (!el.currentPointer.isNull) {
        writer.writeProperty("cPath", el.currentPointer.container.path.componentsString);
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
      writer.writeProperty("previousContentObject", previousPointer.resolve().path.toString());
    }

    writer.writeObjectEnd();
  }
}

class CallStack {
  List<CallStackElement> get elements => callStack;

  int get depth => elements.length;

  CallStackElement get currentElement {
    var thread = _threads[_threads.length - 1];
    var cs = thread.callstack;
    return cs[cs.length - 1];
  }

  int get currentElementIndex => callStack.length - 1;

  CallStackThread get currentThread => _threads[_threads.length - 1];
  set currentThread(CallStackThread value) {
    assert(_threads.length == 1, "Shouldn't be directly setting the current thread when we have a stack of them");
    _threads.clear();
    _threads.add(value);
  }

  bool get canPop => callStack.length > 1;

  CallStack(Story storyContext) {
    _startOfRoot = Pointer.startOf(storyContext.rootContentContainer);
    reset();
  }

  CallStack.copy(CallStack toCopy) {
    _threads = <CallStackThread>[];
    for (var otherThread in toCopy._threads) {
      _threads.add(otherThread.copy());
    }
    _threadCounter = toCopy._threadCounter;
    _startOfRoot = toCopy._startOfRoot;
  }

  void reset() {
    _threads = <CallStackThread>[];
    _threads.add(CallStackThread());

    _threads[0].callstack.add(CallStackElement(PushPopType.tunnel, _startOfRoot));
  }

  void setJsonToken(Map<String, dynamic> jObject, Story storyContext) {
    _threads.clear();

    var jThreads = jObject["threads"] as List<dynamic>;

    for (var jThreadTok in jThreads) {
      var jThreadObj = jThreadTok as Map<String, dynamic>;
      var thread = CallStackThread.fromJson(jThreadObj, storyContext);
      _threads.add(thread);
    }

    _threadCounter = jObject["threadCounter"] as int;
    _startOfRoot = Pointer.startOf(storyContext.rootContentContainer);
  }

  void writeJson(SimpleJson.Writer w) {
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
        writer.write(_threadCounter);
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

  CallStackThread forkThread() {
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

  bool get canPopThread => _threads.length > 1 && !elementIsEvaluateFromGame;

  bool get elementIsEvaluateFromGame => currentElement.type == PushPopType.functionEvaluationFromGame;

  void push(PushPopType type, {int externalEvaluationStackHeight = 0, int outputStreamLengthWithPushed = 0}) {
    // When pushing to callstack, maintain the current content path, but jump out of expressions by default
    var element = CallStackElement(
      type,
      currentElement.currentPointer,
      inExpressionEvaluation: false
    );

    element.evaluationStackHeightWhenPushed = externalEvaluationStackHeight;
    element.functionStartInOuputStream = outputStreamLengthWithPushed;

    callStack.add(element);
  }

  bool canPop([PushPopType? type]) {
    if (!canPop) return false;
    if (type == null) return true;
    return currentElement.type == type;
  }

  void pop([PushPopType? type]) {
    if (canPop(type)) {
      callStack.removeLast();
      return;
    } else {
      throw Exception("Mismatched push/pop in Callstack");
    }
  }

  Object? getTemporaryVariableWithName(String name, {int contextIndex = -1}) {
    // contextIndex 0 means global, so index is actually 1-based
    if (contextIndex == -1) contextIndex = currentElementIndex + 1;

    var contextElement = callStack[contextIndex - 1];

    return contextElement.temporaryVariables[name];
  }

  void setTemporaryVariable(String name, Object value, {bool declareNew = false, int contextIndex = -1}) {
    if (contextIndex == -1) contextIndex = currentElementIndex + 1;

    var contextElement = callStack[contextIndex - 1];

    if (!declareNew && !contextElement.temporaryVariables.containsKey(name)) {
      throw Exception("Could not find temporary variable to set: $name");
    }

    var oldValue = contextElement.temporaryVariables[name];
    if (oldValue != null) {
      ListValue.retainListOriginsForAssignment(oldValue, value);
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

  CallStackThread? threadWithIndex(int index) {
    return _threads.firstWhere((t) => t.threadIndex == index, orElse: () => null);
  }

  List<CallStackElement> get callStack => currentThread.callstack;

  String get callStackTrace {
    var sb = StringBuffer();

    for (var t = 0; t < _threads.length; t++) {
      var thread = _threads[t];
      var isCurrent = (t == _threads.length - 1);
      sb.writeln("=== THREAD ${t + 1}/${_threads.length} ${isCurrent ? "(current) " : ""}===");

      for (var i = 0; i < thread.callstack.length; i++) {
        if (thread.callstack[i].type == PushPopType.function) {
          sb.write("  [FUNCTION] ");
        } else {
          sb.write("  [TUNNEL] ");
        }

        var pointer = thread.callstack[i].currentPointer;
        if (!pointer.isNull) {
          sb.write("<SOMEWHERE IN ");
          sb.write(pointer.container.path.toString());
          sb.writeln(">");
        }
      }
    }

    return sb.toString();
  }

  List<CallStackThread> _threads = [];
  int _threadCounter = 0;
  late Pointer _startOfRoot;
}
