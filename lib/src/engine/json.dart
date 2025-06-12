import 'package:inkdart/src/engine/object.dart';
import 'package:inkdart/src/engine/choice.dart';

class Json {
  static Map<String, Object> jObjectToDictionaryRuntimeObjs(
    Map<String, dynamic> jObject,
  ) {
    var dict = <String, Object>{};
    for (var key in jObject.keys) {
      dict[key] = jObject[key] as Object;
    }
    return dict;
  }

  static void writeDictionaryRuntimeObjs(
    SimpleJson.Writer writer,
    Map<String, Object> dict,
  ) {
    for (var key in dict.keys) {
      writer.writeProperty(key, dict[key]);
    }
  }

  static List<RuntimeObject> jArrayToRuntimeObjList(List<dynamic> jArray) {
    return jArray.map((item) => RuntimeObject.fromJson(item)).toList();
  }

  static List<T> jArrayToRuntimeObjList<T>(List<dynamic> jArray) {
    return jArray.map((item) {
      if (T == Choice) {
        return Choice.fromJson(item) as T;
      }
      throw Exception('Unsupported type: $T');
    }).toList();
  }

  static List<Map<String, dynamic>> writeListRuntimeObjs(
    List<RuntimeObject> list,
  ) {
    return list.map((obj) => obj.toJson()).toList();
  }
}
