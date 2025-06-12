import 'object.dart';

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
}
