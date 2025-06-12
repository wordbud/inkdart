import 'dart:convert';
import 'package:inkdart/src/runtime_engine/object.dart';
import 'package:inkdart/src/runtime_engine/container.dart';
import 'package:inkdart/src/runtime_engine/divert.dart';
import 'package:inkdart/src/runtime_engine/choice_point.dart';
import 'package:inkdart/src/runtime_engine/value.dart';
import 'package:inkdart/src/runtime_engine/glue.dart';
import 'package:inkdart/src/runtime_engine/control_command.dart';
import 'package:inkdart/src/runtime_engine/native_function_call.dart';
import 'package:inkdart/src/runtime_engine/variable_reference.dart';
import 'package:inkdart/src/runtime_engine/variable_assignment.dart';
import 'package:inkdart/src/runtime_engine/void.dart';
import 'package:inkdart/src/runtime_engine/tag.dart';
import 'package:inkdart/src/runtime_engine/choice.dart';
import 'package:inkdart/src/runtime_engine/list_value.dart';
import 'package:inkdart/src/runtime_engine/list_definitions_origin.dart';

class Json {
  static List<T> jArrayToRuntimeObjList<T extends Object>(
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

  static List<Object> jArrayToRuntimeObjList(
    List<dynamic> jArray, {
    bool skipLast = false,
  }) {
    return jArrayToRuntimeObjList<Object>(jArray, skipLast: skipLast);
  }

  static void writeDictionaryRuntimeObjs(
    StringBuffer writer,
    Map<String, Object> dictionary,
  ) {
    writer.write('{');
    var first = true;
    dictionary.forEach((key, value) {
      if (!first) writer.write(',');
      first = false;
      writer.write('"$key":');
      writeRuntimeObject(writer, value);
    });
    writer.write('}');
  }

  static void writeListRuntimeObjs(StringBuffer writer, List<Object> list) {
    writer.write('[');
    for (var i = 0; i < list.length; i++) {
      if (i > 0) writer.write(',');
      writeRuntimeObject(writer, list[i]);
    }
    writer.write(']');
  }

  static void writeIntDictionary(StringBuffer writer, Map<String, int> dict) {
    writer.write('{');
    var first = true;
    dict.forEach((key, value) {
      if (!first) writer.write(',');
      first = false;
      writer.write('"$key":$value');
    });
    writer.write('}');
  }

  static void writeRuntimeObject(StringBuffer writer, Object obj) {
    if (obj is Container) {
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
        targetStr = obj.variableDivertName;
      } else {
        targetStr = obj.targetPathString;
      }

      writer.write('{');
      writer.write('"$divTypeKey":"$targetStr"');

      if (obj.hasVariableTarget) {
        writer.write(',"var":true');
      }

      if (obj.isConditional) {
        writer.write(',"c":true');
      }

      if (obj.externalArgs > 0) {
        writer.write(',"exArgs":${obj.externalArgs}');
      }

      writer.write('}');
      return;
    }

    if (obj is ChoicePoint) {
      writer.write('{');
      writer.write('"*":"${obj.pathStringOnChoice}"');
      writer.write(',"flg":${obj.flags}');
      writer.write('}');
      return;
    }

    if (obj is BoolValue) {
      writer.write(obj.value);
      return;
    }

    if (obj is IntValue) {
      writer.write(obj.value);
      return;
    }

    if (obj is FloatValue) {
      writer.write(obj.value);
      return;
    }

    if (obj is StringValue) {
      if (obj.isNewline) {
        writer.write('"\\n"');
      } else {
        writer.write('"^${obj.value}"');
      }
      return;
    }

    if (obj is ListValue) {
      writeInkList(writer, obj);
      return;
    }

    if (obj is DivertTargetValue) {
      writer.write('{');
      writer.write('"^->":"${obj.value.componentsString}"');
      writer.write('}');
      return;
    }

    if (obj is VariablePointerValue) {
      writer.write('{');
      writer.write('"^var":"${obj.value}"');
      writer.write(',"ci":${obj.contextIndex}');
      writer.write('}');
      return;
    }

    if (obj is Glue) {
      writer.write('"<>"');
      return;
    }

    if (obj is ControlCommand) {
      writer.write('"${_controlCommandNames[obj.commandType.index]}"');
      return;
    }

    if (obj is NativeFunctionCall) {
      var name = obj.name;
      if (name == "^") name = "L^";
      writer.write('"$name"');
      return;
    }

    if (obj is VariableReference) {
      writer.write('{');
      String readCountPath = obj.pathStringForCount;
      if (readCountPath != null) {
        writer.write('"CNT?":"$readCountPath"');
      } else {
        writer.write('"VAR?":"${obj.name}"');
      }
      writer.write('}');
      return;
    }

    if (obj is VariableAssignment) {
      writer.write('{');
      String key = obj.isGlobal ? "VAR=" : "temp=";
      writer.write('"$key":"${obj.variableName}"');
      if (!obj.isNewDeclaration) {
        writer.write(',"re":true');
      }
      writer.write('}');
      return;
    }

    if (obj is Void) {
      writer.write('"void"');
      return;
    }

    if (obj is Tag) {
      writer.write('{');
      writer.write('"#":"${obj.text}"');
      writer.write('}');
      return;
    }

    if (obj is Choice) {
      writeChoice(writer, obj);
      return;
    }

    throw Exception("Failed to write runtime object to JSON: $obj");
  }

  static Map<String, Object> jObjectToDictionaryRuntimeObjs(
    Map<String, dynamic> jObject,
  ) {
    var dict = <String, Object>{};
    jObject.forEach((key, value) {
      dict[key] = jTokenToRuntimeObject(value);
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

  static Object jTokenToRuntimeObject(dynamic token) {
    if (token is int || token is double || token is bool) {
      return Value.create(token);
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
      for (var i = 0; i < _controlCommandNames.length; i++) {
        String cmdName = _controlCommandNames[i];
        if (str == cmdName) {
          return ControlCommand(ControlCommandType.values[i]);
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
        return Void();
      }
    }

    if (token is Map<String, dynamic>) {
      var obj = token;

      // Divert target value to path
      if (obj.containsKey("^->")) {
        return DivertTargetValue(Path(obj["^->"]));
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
          var item = InkListItem(name);
          rawList.add(item, val as int);
        });
        return ListValue(rawList);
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
    StringBuffer writer,
    Container container, {
    bool withoutName = false,
  }) {
    writer.write('[');

    for (var i = 0; i < container.content.length; i++) {
      if (i > 0) writer.write(',');
      writeRuntimeObject(writer, container.content[i]);
    }

    var namedOnlyContent = container.namedOnlyContent;
    var countFlags = container.countFlags;
    var hasNameProperty = container.name != null && !withoutName;

    bool hasTerminator =
        namedOnlyContent != null || countFlags > 0 || hasNameProperty;

    if (hasTerminator) {
      writer.write(',{');
      var first = true;

      if (namedOnlyContent != null) {
        namedOnlyContent.forEach((name, content) {
          if (!first) writer.write(',');
          first = false;
          writer.write('"$name":');
          writeRuntimeContainer(
            writer,
            content as Container,
            withoutName: true,
          );
        });
      }

      if (countFlags > 0) {
        if (!first) writer.write(',');
        first = false;
        writer.write('"#f":$countFlags');
      }

      if (hasNameProperty) {
        if (!first) writer.write(',');
        writer.write('"#n":"${container.name}"');
      }

      writer.write('}');
    } else {
      writer.write(',null');
    }

    writer.write(']');
  }

  static Container jArrayToContainer(List<dynamic> jArray) {
    var container = Container();
    container.content = jArrayToRuntimeObjList(jArray, skipLast: true);

    var terminatingObj = jArray[jArray.length - 1] as Map<String, dynamic>;
    if (terminatingObj != null) {
      var namedOnlyContent = <String, Object>{};

      terminatingObj.forEach((key, value) {
        if (key == "#f") {
          container.countFlags = value as int;
        } else if (key == "#n") {
          container.name = value.toString();
        } else {
          var namedContentItem = jTokenToRuntimeObject(value);
          if (namedContentItem is Container) {
            (namedContentItem as Container).name = key;
          }
          namedOnlyContent[key] = namedContentItem;
        }
      });

      container.namedOnlyContent = namedOnlyContent;
    }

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

  static List<String> jArrayToTags(Map<String, dynamic> jObj, Choice choice) {
    if (!jObj.containsKey("tags")) return null;

    var tags = <String>[];
    for (var stringValue in jObj["tags"] as List<dynamic>) {
      tags.add(stringValue.toString());
    }
    return tags;
  }

  static void writeChoice(StringBuffer writer, Choice choice) {
    writer.write('{');
    writer.write('"text":"${choice.text}"');
    writer.write(',"index":${choice.index}');
    writer.write(',"originalChoicePath":"${choice.sourcePath}"');
    writer.write(',"originalThreadIndex":${choice.originalThreadIndex}');
    writer.write(',"targetPath":"${choice.pathStringOnChoice}"');
    writeChoiceTags(writer, choice);
    writer.write('}');
  }

  static void writeChoiceTags(StringBuffer writer, Choice choice) {
    if (choice.tags == null || choice.tags.isEmpty) return;
    writer.write(',"tags":[');
    for (var i = 0; i < choice.tags.length; i++) {
      if (i > 0) writer.write(',');
      writer.write('"${choice.tags[i]}"');
    }
    writer.write(']');
  }

  static void writeInkList(StringBuffer writer, ListValue listVal) {
    var rawList = listVal.value;

    writer.write('{');
    writer.write('"list":{');

    var first = true;
    rawList.forEach((item, value) {
      if (!first) writer.write(',');
      first = false;
      writer.write('"${item.originName ?? "?"}.${item.itemName}":$value');
    });

    writer.write('}');

    if (rawList.isEmpty &&
        rawList.originNames != null &&
        rawList.originNames.isNotEmpty) {
      writer.write(',"origins":[');
      for (var i = 0; i < rawList.originNames.length; i++) {
        if (i > 0) writer.write(',');
        writer.write('"${rawList.originNames[i]}"');
      }
      writer.write(']');
    }

    writer.write('}');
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

  static final List<String> _controlCommandNames = [
    "ev",
    "out",
    "/ev",
    "du",
    "pop",
    "~ret",
    "->->",
    "str",
    "/str",
    "nop",
    "choiceCnt",
    "turn",
    "turns",
    "readc",
    "rnd",
    "srnd",
    "visit",
    "seq",
    "thread",
    "done",
    "end",
    "listInt",
    "range",
    "lrnd",
    "#",
    "/#",
  ];
}
