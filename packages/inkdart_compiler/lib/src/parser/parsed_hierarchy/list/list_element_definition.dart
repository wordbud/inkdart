import 'package:inkdart_runtime/object_model.dart';
import '../identifier.dart';
import '../object.dart';
import '../story.dart';
import '../symbol_type.dart';
import 'list_definition.dart';

class ParsedListElementDefinition extends ParsedObject {
  //----------------------------
  // INSTANCE VARIABLES

  int seriesValue = 0;
  final ParsedIdentifier _indentifier;
  final bool inInitialList;
  final int? explicitValue;

  //----------------------------
  // CONSTRUCTORS

  ParsedListElementDefinition(
    this._indentifier,
    this.inInitialList, [
    this.explicitValue,
  ]) : super();

  //----------------------------
  // GETTERS & SETTERS

  @override
  ParsedListDefinition? get parent => super.parent as ParsedListDefinition?;

  String get fullName {
    final parentList = parent;
    if (parentList == null) {
      throw Exception("Can't get full name without a parent list.");
    }

    return '${parentList.identifier?.name}.$name';
  }

  @override
  String get typeName => 'ListElement';

  String? get name => _indentifier.name;

  //----------------------------
  // PUBLIC METHODS

  @override
  RuntimeObject? generateRuntimeObject() {
    throw Exception('Not implemented.');
  }

  @override
  void resolveReferences(ParsedStory context) {
    super.resolveReferences(context);
    context.checkForNamingCollisions(
      this,
      _indentifier,
      ParsedSymbolType.listItem,
    );
  }

  @override
  String toString() => fullName;
}
