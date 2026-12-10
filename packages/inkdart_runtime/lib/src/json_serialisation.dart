import 'ink_list.dart';
import 'list_definition.dart';
import 'object.dart';
import 'container.dart';
import 'divert.dart';
import 'choice_point.dart';
import 'path.dart';
import 'push_pop.dart';
import 'value.dart';
import 'glue.dart';
import 'control_command.dart';
import 'native_function_call.dart';
import 'variable_reference.dart';
import 'variable_assignment.dart';
import 'void.dart';
import 'tag.dart';
import 'choice.dart';
import 'list_definitions_origin.dart';
import 'simple_json.dart';

class RuntimeJson {
  //----------------------------
  // CONSTANTS

  static const Map<RuntimeControlCommandType, String> _controlCommandNames = {
    RuntimeControlCommandType.evalStart: "ev",
    RuntimeControlCommandType.evalOutput: "out",
    RuntimeControlCommandType.evalEnd: "/ev",
    RuntimeControlCommandType.duplicate: "du",
    RuntimeControlCommandType.popEvaluatedValue: "pop",
    RuntimeControlCommandType.popFunction: "~ret",
    RuntimeControlCommandType.popTunnel: "->->",
    RuntimeControlCommandType.beginString: "str",
    RuntimeControlCommandType.endString: "/str",
    RuntimeControlCommandType.noOp: "nop",
    RuntimeControlCommandType.choiceCount: "choiceCnt",
    RuntimeControlCommandType.turns: "turn",
    RuntimeControlCommandType.turnsSince: "turns",
    RuntimeControlCommandType.readCount: "readc",
    RuntimeControlCommandType.random: "rnd",
    RuntimeControlCommandType.seedRandom: "srnd",
    RuntimeControlCommandType.visitIndex: "visit",
    RuntimeControlCommandType.sequenceShuffleIndex: "seq",
    RuntimeControlCommandType.startThread: "thread",
    RuntimeControlCommandType.done: "done",
    RuntimeControlCommandType.end: "end",
    RuntimeControlCommandType.listFromInt: "listInt",
    RuntimeControlCommandType.listRange: "range",
    RuntimeControlCommandType.listRandom: "lrnd",
    RuntimeControlCommandType.beginTag: "#",
    RuntimeControlCommandType.endTag: "/#",
  };

  //----------------------------
  // STATIC METHODS

  static List<T> jArrayToRuntimeObjList<T extends RuntimeObject>(
    List<dynamic> jArray, {
    bool skipLast = false,
  }) {
    int count = jArray.length;
    if (skipLast) {
      count--;
    }

    var list = <T>[];

    for (int i = 0; i < count; i++) {
      var jTok = jArray[i];
      var runtimeObj = jTokenToRuntimeObject(jTok) as T;
      list.add(runtimeObj);
    }

    return list;
  }

  static void writeDictionaryRuntimeObjs(
    RuntimeSimpleJsonWriter writer,
    Map<String, RuntimeObject> dictionary,
  ) {
    writer.writeObjectStart();
    dictionary.forEach((key, value) {
      writer.writePropertyStart(key);
      writeRuntimeObject(writer, value);
      writer.writePropertyEnd();
    });
    writer.writeObjectEnd();
  }

  static void writeListRuntimeObjs(
    RuntimeSimpleJsonWriter writer,
    List<RuntimeObject> list,
  ) {
    writer.writeArrayStart();
    for (var val in list) {
      writeRuntimeObject(writer, val);
    }
    writer.writeArrayEnd();
  }

  static void writeIntDictionary(
    RuntimeSimpleJsonWriter writer,
    Map<String, int> dict,
  ) {
    writer.writeObjectStart();
    dict.forEach((key, value) {
      writer.writePropertyInt(key, value);
    });
    writer.writeObjectEnd();
  }

  static void writeRuntimeObject(
    RuntimeSimpleJsonWriter writer,
    RuntimeObject obj,
  ) {
    if (obj is RuntimeContainer) {
      writeRuntimeContainer(writer, obj);
      return;
    }

    if (obj is RuntimeDivert) {
      String divTypeKey = "->";
      if (obj.isExternal) {
        divTypeKey = "x()";
      } else if (obj.pushesToStack) {
        if (obj.stackPushType == RuntimePushPopType.function) {
          divTypeKey = "f()";
        } else if (obj.stackPushType == RuntimePushPopType.tunnel) {
          divTypeKey = "->t->";
        }
      }

      String targetStr;
      if (obj.hasVariableTarget) {
        targetStr = obj.variableDivertName ?? "";
      } else {
        targetStr = obj.targetPathString ?? "";
      }

      writer.writeObjectStart();
      writer.writePropertyString(divTypeKey, targetStr);

      if (obj.hasVariableTarget) {
        writer.writePropertyBool("var", true);
      }

      if (obj.isConditional) {
        writer.writePropertyBool("c", true);
      }

      if (obj.externalArgs > 0) {
        writer.writePropertyInt("exArgs", obj.externalArgs);
      }

      writer.writeObjectEnd();
      return;
    }

    if (obj is RuntimeChoicePoint) {
      writer.writeObjectStart();
      writer.writePropertyString("*", obj.pathStringOnChoice);
      writer.writePropertyInt("flg", obj.flags);
      writer.writeObjectEnd();
      return;
    }

    if (obj is RuntimeBoolValue) {
      writer.writeBool(obj.value);
      return;
    }

    if (obj is RuntimeIntValue) {
      writer.writeInt(obj.value);
      return;
    }

    if (obj is RuntimeFloatValue) {
      writer.writeDouble(obj.value);
      return;
    }

    if (obj is RuntimeStringValue) {
      if (obj.isNewline) {
        writer.writeString("\\n", escape: false);
      } else {
        writer.writeStringStart();
        writer.writeStringInner("^");
        writer.writeStringInner(obj.value);
        writer.writeStringEnd();
      }
      return;
    }

    if (obj is RuntimeListValue) {
      writeInkList(writer, obj);
      return;
    }

    if (obj is RuntimeDivertTargetValue) {
      writer.writeObjectStart();
      writer.writePropertyString("^->", obj.value.componentsString);
      writer.writeObjectEnd();
      return;
    }

    if (obj is RuntimeVariablePointerValue) {
      writer.writeObjectStart();
      writer.writePropertyString("^var", obj.value);
      writer.writePropertyInt("ci", obj.contextIndex);
      writer.writeObjectEnd();
      return;
    }

    if (obj is RuntimeGlue) {
      writer.writeString("<>", escape: false);
      return;
    }

    if (obj is RuntimeControlCommand) {
      writer.writeString(_controlCommandNames[obj.commandType]!);
      return;
    }

    if (obj is RuntimeNativeFunctionCall) {
      var name = obj.name;
      // Avoid collision with ^ used to indicate a string
      if (name == "^") name = "L^";
      writer.writeString(name);
      return;
    }

    // Variable reference
    if (obj is RuntimeVariableReference) {
      writer.writeObjectStart();
      String? readCountPath = obj.pathStringForCount;
      if (readCountPath != null) {
        writer.writePropertyString("CNT?", readCountPath);
      } else {
        writer.writePropertyString("VAR?", obj.name ?? "");
      }
      writer.writeObjectEnd();
      return;
    }

    // Variable assignment
    if (obj is RuntimeVariableAssignment) {
      writer.writeObjectStart();

      String key = obj.isGlobal ? "VAR=" : "temp=";
      writer.writePropertyString(key, obj.variableName ?? "");

      // Reassignment?
      if (!obj.isNewDeclaration) {
        writer.writePropertyBool("re", true);
      }

      writer.writeObjectEnd();
      return;
    }

    // Void
    if (obj is RuntimeVoid) {
      writer.writeString("void", escape: false);
      return;
    }

    // Legacy tag
    if (obj is RuntimeTag) {
      writer.writeObjectStart();
      writer.writePropertyString("#", obj.text);
      writer.writeObjectEnd();
      return;
    }

    // Used when serialising save state only
    if (obj is RuntimeChoice) {
      writeChoice(writer, obj);
      return;
    }

    throw Exception("Failed to write runtime object to JSON: $obj");
  }

  static Map<String, RuntimeObject> jObjectToDictionaryRuntimeObjs(
    Map<String, dynamic> jObject,
  ) {
    var dict = <String, RuntimeObject>{};
    jObject.forEach((key, value) {
      dict[key] = jTokenToRuntimeObject(value)!;
    });
    return dict;
  }

  static Map<String, int> jObjectToIntDictionary(Map<String, dynamic> jObject) {
    var dict = <String, int>{};
    jObject.forEach((key, value) {
      dict[key] = value as int;
    });
    return dict;
  }

  /// ----------------------
  /// JSON ENCODING SCHEME
  /// ----------------------
  ///
  /// Glue:           "<>", "G<", "G>"
  ///
  /// ControlCommand: "ev", "out", "/ev", "du" "pop", "->->", "~ret", "str",
  /// "/str", "nop",
  /// "choiceCnt", "turns", "visit", "seq", "thread", "done", "end"
  ///
  /// NativeFunction: "+", "-", "/", "*", "%" "~", "==", ">", "<", ">=", "<=",
  /// "!=", "!"... etc
  ///
  /// Void:           "void"
  ///
  /// Value:          "^string value", "^^string value beginning with ^"
  ///                 5, 5.2
  ///                 {"^->": "path.target"}
  ///                 {"^var": "varname", "ci": 0}
  ///
  /// Container:      [...]
  ///                 [...,
  ///                     {
  ///                         "subContainerName": ...,
  ///                         "#f": 5,                    // flags
  /// "#n": "containerOwnName" // only if not redundant
  ///                     }
  ///                 ]
  ///
  /// Divert:         {"->": "path.target", "c": true }
  ///                 {"->": "path.target", "var": true}
  ///                 {"f()": "path.func"}
  ///                 {"->t->": "path.tunnel"}
  ///                 {"x()": "externalFuncName", "exArgs": 5}
  ///
  /// Var Assign:     {"VAR=": "varName", "re": true}   // reassignment
  ///                 {"temp=": "varName"}
  ///
  /// Var ref:        {"VAR?": "varName"}
  ///                 {"CNT?": "stitch name"}
  ///
  /// ChoicePoint:    {"*": pathString,
  ///                  "flg": 18 }
  ///
  /// Choice:         Nothing too clever, it's only used in the save state,
  ///                 there's not likely to be many of them.
  ///
  /// Tag:            {"#": "the tag text"}
  static RuntimeObject? jTokenToRuntimeObject(dynamic token) {
    if (token is int || token is double || token is bool) {
      return RuntimeAbstractValue.create(token);
    }

    if (token is String) {
      String str = token;

      // String value
      if (str.isNotEmpty && str[0] == '^') {
        return RuntimeStringValue(str.substring(1));
      } else if (str == '\n') {
        return RuntimeStringValue('\n');
      }

      // Glue
      if (str == '<>') return RuntimeGlue();

      // Control commands
      for (var entry in _controlCommandNames.entries) {
        if (str == entry.value) {
          return RuntimeControlCommand(entry.key);
        }
      }

      // Native functions
      // "^" conflicts with the way to identify strings, so now
      // we know it's not a string, we can convert back to the proper
      // symbol for the operator.
      if (str == "L^") str = "^";
      if (RuntimeNativeFunctionCall.callExistsWithName(str)) {
        return RuntimeNativeFunctionCall.callWithName(str);
      }

      // Pop
      if (str == "->->") {
        return RuntimeControlCommand.popTunnel();
      } else if (str == "~ret") {
        return RuntimeControlCommand.popFunction();
      }

      // Void
      if (str == "void") {
        return RuntimeVoid();
      }
    }

    if (token is Map<String, dynamic>) {
      var obj = token;

      // Divert target value to path
      if (obj.containsKey("^->")) {
        return RuntimeDivertTargetValue(
          RuntimePath.fromComponentsString(obj["^->"]),
        );
      }

      // VariablePointerValue
      if (obj.containsKey("^var")) {
        var varPtr = RuntimeVariablePointerValue(obj["^var"]);
        if (obj.containsKey("ci")) {
          varPtr.contextIndex = obj["ci"];
        }
        return varPtr;
      }

      // Divert
      bool isDivert = false;
      bool pushesToStack = false;
      RuntimePushPopType divPushType = RuntimePushPopType.function;
      bool external = false;
      dynamic propValue;

      if (obj.containsKey("->")) {
        isDivert = true;
        propValue = obj["->"];
      } else if (obj.containsKey("f()")) {
        isDivert = true;
        pushesToStack = true;
        divPushType = RuntimePushPopType.function;
        propValue = obj["f()"];
      } else if (obj.containsKey("->t->")) {
        isDivert = true;
        pushesToStack = true;
        divPushType = RuntimePushPopType.tunnel;
        propValue = obj["->t->"];
      } else if (obj.containsKey("x()")) {
        isDivert = true;
        external = true;
        pushesToStack = false;
        divPushType = RuntimePushPopType.function;
        propValue = obj["x()"];
      }

      if (isDivert) {
        var divert = RuntimeDivert();
        divert.pushesToStack = pushesToStack;
        divert.stackPushType = divPushType;
        divert.isExternal = external;

        String target = propValue.toString();

        if (obj.containsKey("var")) {
          divert.variableDivertName = target;
        } else {
          divert.targetPathString = target;
        }

        divert.isConditional = obj.containsKey("c");

        if (external && obj.containsKey("exArgs")) {
          divert.externalArgs = obj["exArgs"];
        }

        return divert;
      }

      // Choice
      if (obj.containsKey("*")) {
        var choice = RuntimeChoicePoint();
        choice.pathStringOnChoice = obj["*"].toString();

        if (obj.containsKey("flg")) {
          choice.flags = obj["flg"];
        }

        return choice;
      }

      // Variable reference
      if (obj.containsKey("VAR?")) {
        return RuntimeVariableReference(obj["VAR?"].toString());
      } else if (obj.containsKey("CNT?")) {
        var readCountVarRef = RuntimeVariableReference();
        readCountVarRef.pathStringForCount = obj["CNT?"].toString();
        return readCountVarRef;
      }

      // Variable assignment
      bool isVarAss = false;
      bool isGlobalVar = false;
      if (obj.containsKey("VAR=")) {
        isVarAss = true;
        isGlobalVar = true;
        propValue = obj["VAR="];
      } else if (obj.containsKey("temp=")) {
        isVarAss = true;
        isGlobalVar = false;
        propValue = obj["temp="];
      }

      if (isVarAss) {
        var varName = propValue.toString();
        var isNewDecl = !obj.containsKey("re");
        var varAss = RuntimeVariableAssignment(varName, isNewDecl);
        varAss.isGlobal = isGlobalVar;
        return varAss;
      }

      // Legacy Tag with text
      if (obj.containsKey("#")) {
        return RuntimeTag(obj["#"].toString());
      }

      // List value
      if (obj.containsKey("list")) {
        var listContent = obj["list"] as Map<String, dynamic>;
        var rawList = RuntimeInkList();
        if (obj.containsKey("origins")) {
          var namesAsObjs = obj["origins"] as List<dynamic>;
          rawList.setInitialOriginNames(namesAsObjs.cast<String>().toList());
        }
        listContent.forEach((name, val) {
          var item = RuntimeInkListItem.fromFullName(name);
          rawList[item] = val as int;
        });
        return RuntimeListValue.fromInkList(rawList);
      }

      // Used when serialising save state only
      if (obj.containsKey("originalChoicePath")) {
        return jObjectToChoice(obj);
      }
    }

    // Array is always a Container
    if (token is List<dynamic>) {
      return jArrayToContainer(token);
    }

    if (token == null) {
      return null;
    }

    throw Exception("Failed to convert token to runtime object: $token");
  }

  static void writeRuntimeContainer(
    RuntimeSimpleJsonWriter writer,
    RuntimeContainer container, {
    bool withoutName = false,
  }) {
    writer.writeArrayStart();

    for (var c in container.content) {
      writeRuntimeObject(writer, c);
    }

    // Container is always an array [...]
    // But the final element is always either:
    //  - a dictionary containing the named content, as well as possibly
    //    the key "#" with the count flags
    //  - null, if neither of the above
    var namedOnlyContent = container.namedOnlyContent;
    var countFlags = container.countFlags;
    var hasNameProperty = container.name.isNotEmpty && !withoutName;

    bool hasTerminator =
        namedOnlyContent != null || countFlags > 0 || hasNameProperty;

    if (hasTerminator) {
      writer.writeObjectStart();
    }

    if (namedOnlyContent != null) {
      namedOnlyContent.forEach((name, content) {
        writer.writePropertyStart(name);
        writeRuntimeContainer(
          writer,
          content as RuntimeContainer,
          withoutName: true,
        );
        writer.writePropertyEnd();
      });
    }

    if (countFlags > 0) {
      writer.writePropertyInt("#f", countFlags);
    }

    if (hasNameProperty) {
      writer.writePropertyString("#n", container.name);
    }

    if (hasTerminator) {
      writer.writeObjectEnd();
    } else {
      writer.writeNull();
    }

    writer.writeArrayEnd();
  }

  static RuntimeContainer jArrayToContainer(List<dynamic> jArray) {
    var container = RuntimeContainer();
    container.content = jArrayToRuntimeObjList(jArray, skipLast: true);

    // Final object in the array is always a combination of
    //  - named content
    //  - a "#f" key with the countFlags
    // (if either exists at all, otherwise null)
    if (jArray.isNotEmpty && jArray.last is Map<String, dynamic>) {
      var terminatingObj = jArray[jArray.length - 1] as Map<String, dynamic>;
      var namedOnlyContent = <String, RuntimeObject>{};

      terminatingObj.forEach((key, value) {
        if (key == "#f") {
          container.countFlags = value as int;
        } else if (key == "#n") {
          container.name = value.toString();
        } else {
          var namedContentItem = jTokenToRuntimeObject(value);
          if (namedContentItem is RuntimeContainer) {
            namedContentItem.name = key;
          }
          namedOnlyContent[key] = namedContentItem!;
        }
      });

      container.namedOnlyContent = namedOnlyContent;
    }

    return container;
  }

  static RuntimeChoice jObjectToChoice(Map<String, dynamic> jObj) {
    var choice = RuntimeChoice();
    choice.text = jObj["text"].toString();
    choice.index = jObj["index"] as int;
    choice.sourcePath = jObj["originalChoicePath"].toString();
    choice.originalThreadIndex = jObj["originalThreadIndex"] as int;
    choice.pathStringOnChoice = jObj["targetPath"].toString();
    choice.tags = jArrayToTags(jObj, choice);
    choice.isInvisibleDefault = jObj["isInvisibleDefault"] == true;
    return choice;
  }

  static List<String>? jArrayToTags(
    Map<String, dynamic> jObj,
    RuntimeChoice choice,
  ) {
    if (!jObj.containsKey("tags")) return null;

    var tags = <String>[];
    for (var stringValue in jObj["tags"] as List<dynamic>) {
      tags.add(stringValue.toString());
    }
    return tags;
  }

  static void writeChoice(
    RuntimeSimpleJsonWriter writer,
    RuntimeChoice choice,
  ) {
    writer.writeObjectStart();
    writer.writePropertyString("text", choice.text ?? "");
    writer.writePropertyInt("index", choice.index ?? 0);
    writer.writePropertyString("originalChoicePath", choice.sourcePath ?? "");
    writer.writePropertyInt(
      "originalThreadIndex",
      choice.originalThreadIndex ?? 0,
    );
    writer.writePropertyString("targetPath", choice.pathStringOnChoice);
    writer.writePropertyBool("isInvisibleDefault", choice.isInvisibleDefault);
    writeChoiceTags(writer, choice);
    writer.writeObjectEnd();
  }

  static void writeChoiceTags(
    RuntimeSimpleJsonWriter writer,
    RuntimeChoice choice,
  ) {
    if (choice.tags == null || choice.tags!.isEmpty) return;
    writer.writePropertyStart("tags");
    writer.writeArrayStart();
    for (var tag in choice.tags!) {
      writer.writeString(tag);
    }
    writer.writeArrayEnd();
    writer.writePropertyEnd();
  }

  static void writeInkList(
    RuntimeSimpleJsonWriter writer,
    RuntimeListValue listVal,
  ) {
    var rawList = listVal.value;

    writer.writeObjectStart();

    writer.writePropertyStart("list");

    writer.writeObjectStart();

    for (var itemAndValue in rawList.entries) {
      var item = itemAndValue.key;
      int itemVal = itemAndValue.value;

      if (item.itemName == null) {
        throw Exception("item.itemName is null");
      }

      writer.writePropertyNameStart();
      writer.writePropertyNameInner(item.originName ?? "?");
      writer.writePropertyNameInner(".");
      writer.writePropertyNameInner(item.itemName!);
      writer.writePropertyNameEnd();

      writer.writeInt(itemVal);

      writer.writePropertyEnd();
    }

    writer.writeObjectEnd();

    writer.writePropertyEnd();

    if (rawList.isEmpty && rawList.originNames.isNotEmpty) {
      writer.writePropertyStart("origins");
      writer.writeArrayStart();
      for (var name in rawList.originNames) {
        writer.writeString(name);
      }
      writer.writeArrayEnd();
      writer.writePropertyEnd();
    }

    writer.writeObjectEnd();
  }

  static RuntimeListDefinitionsOrigin jTokenToListDefinitions(dynamic obj) {
    var defsObj = obj as Map<String, dynamic>;

    var allDefs = <RuntimeListDefinition>[];

    defsObj.forEach((name, listDefJson) {
      // Cast (string, object) to (string, int) for items
      var items = <String, int>{};
      (listDefJson as Map<String, dynamic>).forEach((key, value) {
        items[key] = value as int;
      });

      var def = RuntimeListDefinition(name, items);
      allDefs.add(def);
    });

    return RuntimeListDefinitionsOrigin(allDefs);
  }
}
