import '../../../../runtime_engine/object.dart' as runtime;
import 'object.dart';

class Wrap<T extends RuntimeObject> extends ParsedObject {
  final T _objToWrap;

  Wrap(this._objToWrap) : super();

  @override
  RuntimeObject? generateRuntimeObject() => _objToWrap;
}

