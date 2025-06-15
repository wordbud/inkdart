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

  static const Map<ControlCommandType, String> _controlCommandNames = {
    ControlCommandType.evalStart: "ev",
    ControlCommandType.evalOutput: "out",
    ControlCommandType.evalEnd: "/ev",
    ControlCommandType.duplicate: "du",
    ControlCommandType.popEvaluatedValue: "pop",
    ControlCommandType.popFunction: "~ret",
    ControlCommandType.popTunnel: "->->",
    ControlCommandType.beginString: "str",
    ControlCommandType.endString: "/str",
    ControlCommandType.noOp: "nop",
    ControlCommandType.choiceCount: "choiceCnt",
    ControlCommandType.turns: "turn",
    ControlCommandType.turnsSince: "turns",
    ControlCommandType.readCount: "readc",
    ControlCommandType.random: "rnd",
    ControlCommandType.seedRandom: "srnd",
    ControlCommandType.visitIndex: "visit",
    ControlCommandType.sequenceShuffleIndex: "seq",
    ControlCommandType.startThread: "thread",
    ControlCommandType.done: "done",
    ControlCommandType.end: "end",
    ControlCommandType.listFromInt: "listInt",
    ControlCommandType.listRange: "range",
    ControlCommandType.listRandom: "lrnd",
    ControlCommandType.beginTag: "#",
    ControlCommandType.endTag: "/#",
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
    SimpleJsonWriter writer,
    Map<String, RuntimeObject> dictionary,
  ) {
    writer.writeObjectStart();
    dictionary.forEach((key, value) {
      writer.writeProperty(key, (w) => writeRuntimeObject(w, value));
    });
    writer.writeObjectEnd();
  }

  static void writeListRuntimeObjs(
    SimpleJsonWriter writer,
    List<RuntimeObject> list,
  ) {
    writer.writeArrayStart();
    for (var val in list) {
      writeRuntimeObject(writer, val);
    }
    writer.writeArrayEnd();
  }

  static void writeIntDictionary(
    SimpleJsonWriter writer,
    Map<String, int> dict,
  ) {
    writer.writeObjectStart();
    dict.forEach((key, value) {
      writer.writePropertyInt(key, value);
    });
    writer.writeObjectEnd();
  }

  static void writeRuntimeObject(SimpleJsonWriter writer, RuntimeObject obj) {
    if (obj is RuntimeContainer) {
      writeRuntimeContainer(writer, obj);
      return;
    }

    if (obj is Divert) {
      String divTypeKey = "->";
      if (obj.isExternal) {
        divTypeKey = "x()";
      } else if (obj.pushesToStack) {
        if (obj.stackPushType == PushPopType.function) {
          divTypeKey = "f()";
        } else if (obj.stackPushType == PushPopType.tunnel) {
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

    if (obj is ChoicePoint) {
      writer.writeObjectStart();
      writer.writePropertyString("*", obj.pathStringOnChoice);
      writer.writePropertyInt("flg", obj.flags);
      writer.writeObjectEnd();
      return;
    }

    if (obj is BoolValue) {
      writer.writeBool(obj.value);
      return;
    }

    if (obj is IntValue) {
      writer.writeInt(obj.value);
      return;
    }

    if (obj is FloatValue) {
      writer.writeDouble(obj.value);
      return;
    }

    if (obj is StringValue) {
      if (obj.isNewline) {
        writer.writeString("\\n", escape: false);
      } else {
        writer.writeString("^${obj.value}");
      }
      return;
    }

    if (obj is ListValue) {
      writeInkList(writer, obj);
      return;
    }

    if (obj is DivertTargetValue) {
      writer.writeObjectStart();
      writer.writePropertyString("^->", obj.value.componentsString);
      writer.writeObjectEnd();
      return;
    }

    if (obj is VariablePointerValue) {
      writer.writeObjectStart();
      writer.writePropertyString("^var", obj.value);
      writer.writePropertyInt("ci", obj.contextIndex);
      writer.writeObjectEnd();
      return;
    }

    if (obj is Glue) {
      writer.writeString("<>", escape: false);
      return;
    }

    if (obj is ControlCommand) {
      writer.writeString(_controlCommandNames[obj.commandType]!);
      return;
    }

    if (obj is NativeFunctionCall) {
      var name = obj.name;
      if (name == "^") name = "L^";
      writer.writeString(name);
      return;
    }

    if (obj is VariableReference) {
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

    if (obj is VariableAssignment) {
      writer.writeObjectStart();
      String key = obj.isGlobal ? "VAR=" : "temp=";
      writer.writePropertyString(key, obj.variableName ?? "");
      if (!obj.isNewDeclaration) {
        writer.writePropertyBool("re", true);
      }
      writer.writeObjectEnd();
      return;
    }

    if (obj is RuntimeVoid) {
      writer.writeString("void", escape: false);
      return;
    }

    if (obj is Tag) {
      writer.writeObjectStart();
      writer.writePropertyString("#", obj.text);
      writer.writeObjectEnd();
      return;
    }

    if (obj is Choice) {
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
  /// ControlCommand: "ev", "out", "/ev", "du" "pop", "->->", "~ret", "str", "/str", "nop",
  ///                 "choiceCnt", "turns", "visit", "seq", "thread", "done", "end"
  ///
  /// NativeFunction: "+", "-", "/", "*", "%" "~", "==", ">", "<", ">=", "<=", "!=", "!"... etc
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
  ///                         "#n": "containerOwnName"    // only if not redundant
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
      return AbstractValue.create(token);
    }

    if (token is String) {
      String str = token;

      // String value
      if (str.isNotEmpty && str[0] == '^') {
        return StringValue(str.substring(1));
      } else if (str == '\n') {
        return StringValue('\n');
      }

      // Glue
      if (str == '<>') return Glue();

      // Control commands
      for (var entry in _controlCommandNames.entries) {
        if (str == entry.value) {
          return ControlCommand(entry.key);
        }
      }

      // Native functions
      if (str == "L^") str = "^";
      if (NativeFunctionCall.callExistsWithName(str)) {
        return NativeFunctionCall.callWithName(str);
      }

      // Pop
      if (str == "->->") {
        return ControlCommand.popTunnel();
      } else if (str == "~ret") {
        return ControlCommand.popFunction();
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
        return DivertTargetValue(Path.fromComponentsString(obj["^->"]));
      }

      // VariablePointerValue
      if (obj.containsKey("^var")) {
        var varPtr = VariablePointerValue(obj["^var"]);
        if (obj.containsKey("ci")) {
          varPtr.contextIndex = obj["ci"];
        }
        return varPtr;
      }

      // Divert
      bool isDivert = false;
      bool pushesToStack = false;
      PushPopType divPushType = PushPopType.function;
      bool external = false;
      dynamic propValue;

      if (obj.containsKey("->")) {
        isDivert = true;
        propValue = obj["->"];
      } else if (obj.containsKey("f()")) {
        isDivert = true;
        pushesToStack = true;
        divPushType = PushPopType.function;
        propValue = obj["f()"];
      } else if (obj.containsKey("->t->")) {
        isDivert = true;
        pushesToStack = true;
        divPushType = PushPopType.tunnel;
        propValue = obj["->t->"];
      } else if (obj.containsKey("x()")) {
        isDivert = true;
        external = true;
        pushesToStack = false;
        divPushType = PushPopType.function;
        propValue = obj["x()"];
      }

      if (isDivert) {
        var divert = Divert();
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
        var choice = ChoicePoint();
        choice.pathStringOnChoice = obj["*"].toString();

        if (obj.containsKey("flg")) {
          choice.flags = obj["flg"];
        }

        return choice;
      }

      // Variable reference
      if (obj.containsKey("VAR?")) {
        return VariableReference(obj["VAR?"].toString());
      } else if (obj.containsKey("CNT?")) {
        var readCountVarRef = VariableReference();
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
        var varAss = VariableAssignment(varName, isNewDecl);
        varAss.isGlobal = isGlobalVar;
        return varAss;
      }

      // Legacy Tag with text
      if (obj.containsKey("#")) {
        return Tag(obj["#"].toString());
      }

      // List value
      if (obj.containsKey("list")) {
        var listContent = obj["list"] as Map<String, dynamic>;
        var rawList = InkList();
        if (obj.containsKey("origins")) {
          var namesAsObjs = obj["origins"] as List<dynamic>;
          rawList.setInitialOriginNames(namesAsObjs.cast<String>().toList());
        }
        listContent.forEach((name, val) {
          var item = InkListItem.fromFullName(name);
          rawList[item] = val as int;
        });
        return ListValue.fromInkList(rawList);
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
    SimpleJsonWriter writer,
    RuntimeContainer container, {
    bool withoutName = false,
  }) {
    writer.writeArrayStart();

    for (var c in container.content) {
      writeRuntimeObject(writer, c);
    }

    var namedOnlyContent = container.namedOnlyContent;
    var countFlags = container.countFlags;
    var hasNameProperty = !withoutName;

    bool hasTerminator =
        namedOnlyContent != null || countFlags > 0 || hasNameProperty;

    if (hasTerminator) {
      writer.writeObjectStart();

      if (namedOnlyContent != null) {
        namedOnlyContent.forEach((name, content) {
          writer.writeProperty(
            name,
            (w) => writeRuntimeContainer(
              w,
              content as RuntimeContainer,
              withoutName: true,
            ),
          );
        });
      }

      if (countFlags > 0) {
        writer.writePropertyInt("#f", countFlags);
      }

      if (hasNameProperty) {
        writer.writePropertyString("#n", container.name);
      }

      writer.writeObjectEnd();
    } else {
      writer.writeNull();
    }

    writer.writeArrayEnd();
  }

  static RuntimeContainer jArrayToContainer(List<dynamic> jArray) {
    var container = RuntimeContainer();
    container.content = jArrayToRuntimeObjList(jArray, skipLast: true);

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

    return container;
  }

  static Choice jObjectToChoice(Map<String, dynamic> jObj) {
    var choice = Choice();
    choice.text = jObj["text"].toString();
    choice.index = jObj["index"] as int;
    choice.sourcePath = jObj["originalChoicePath"].toString();
    choice.originalThreadIndex = jObj["originalThreadIndex"] as int;
    choice.pathStringOnChoice = jObj["targetPath"].toString();
    choice.tags = jArrayToTags(jObj, choice);
    return choice;
  }

  static List<String>? jArrayToTags(Map<String, dynamic> jObj, Choice choice) {
    if (!jObj.containsKey("tags")) return null;

    var tags = <String>[];
    for (var stringValue in jObj["tags"] as List<dynamic>) {
      tags.add(stringValue.toString());
    }
    return tags;
  }

  static void writeChoice(SimpleJsonWriter writer, Choice choice) {
    writer.writeObjectStart();
    writer.writePropertyString("text", choice.text ?? "");
    writer.writePropertyInt("index", choice.index ?? 0);
    writer.writePropertyString("originalChoicePath", choice.sourcePath ?? "");
    writer.writePropertyInt(
      "originalThreadIndex",
      choice.originalThreadIndex ?? 0,
    );
    writer.writePropertyString("targetPath", choice.pathStringOnChoice);
    writeChoiceTags(writer, choice);
    writer.writeObjectEnd();
  }

  static void writeChoiceTags(SimpleJsonWriter writer, Choice choice) {
    if (choice.tags == null || choice.tags!.isEmpty) return;
    writer.writeProperty("tags", (w) {
      w.writeArrayStart();
      for (var tag in choice.tags!) {
        w.writeString(tag);
      }
      w.writeArrayEnd();
    });
  }

  static void writeInkList(SimpleJsonWriter writer, ListValue listVal) {
    var rawList = listVal.value;

    writer.writeObjectStart();
    writer.writeProperty("list", (w) {
      w.writeObjectStart();
      rawList.forEach((item, value) {
        w.writePropertyInt("${item.originName ?? "?"}.${item.itemName}", value);
      });
      w.writeObjectEnd();
    });

    if (rawList.isEmpty && rawList.originNames.isNotEmpty) {
      writer.writeProperty("origins", (w) {
        w.writeArrayStart();
        for (var name in rawList.originNames) {
          w.writeString(name);
        }
        w.writeArrayEnd();
      });
    }

    writer.writeObjectEnd();
  }

  static ListDefinitionsOrigin jTokenToListDefinitions(dynamic obj) {
    var defsObj = obj as Map<String, dynamic>;

    var allDefs = <ListDefinition>[];

    defsObj.forEach((name, listDefJson) {
      var items = <String, int>{};
      (listDefJson as Map<String, dynamic>).forEach((key, value) {
        items[key] = value as int;
      });

      var def = ListDefinition(name, items);
      allDefs.add(def);
    });

    return ListDefinitionsOrigin(allDefs);
  }
}
