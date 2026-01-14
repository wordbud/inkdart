import '../../../runtime_engine/object.dart';
import 'object.dart';

class ParsedWrap<T extends RuntimeObject> extends ParsedObject {
  //----------------------------
  // INSTANCE VARIABLES

  final T _objToWrap;

  //----------------------------
  // CONSTRUCTORS

  ParsedWrap(this._objToWrap) : super();

  //----------------------------
  // PUBLIC METHODS

  @override
  RuntimeObject? generateRuntimeObject() => _objToWrap;
}
