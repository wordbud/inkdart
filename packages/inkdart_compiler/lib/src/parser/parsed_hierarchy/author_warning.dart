import 'package:inkdart_runtime/object_model.dart';
import 'object.dart';

class ParsedAuthorWarning extends ParsedObject {
  //----------------------------
  // INSTANCE VARIABLES

  final String _warningMessage;

  //----------------------------
  // CONSTRUCTORS

  ParsedAuthorWarning(this._warningMessage) : super();

  //----------------------------
  // GETTERS & SETTERS

  @override
  String get typeName => 'AuthorWarning';

  //----------------------------
  // PUBLIC METHODS

  @override
  RuntimeObject? generateRuntimeObject() {
    warning(_warningMessage);
    return null;
  }
}
