import '../../../runtime_engine/object.dart';
import 'object.dart';

class ParsedWrap<T extends RuntimeObject> extends ParsedObject {
  final T _objToWrap;

  ParsedWrap(this._objToWrap) : super();

  @override
  RuntimeObject? generateRuntimeObject() => _objToWrap;
}
