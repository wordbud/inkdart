import '../../../../runtime_engine/object.dart';
import '../identifier.dart';
import '../object.dart';
import '../story.dart';
import '../symbol_type.dart';
import 'list_definition.dart';

class ParsedListElementDefinition extends ParsedObject {
  int seriesValue = 0;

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

  String? get name => indentifier.name;

  final ParsedIdentifier indentifier;
  final bool inInitialList;
  final int? explicitValue;

  ParsedListElementDefinition(
    this.indentifier,
    this.inInitialList, [
    this.explicitValue,
  ]) : super();

  @override
  RuntimeObject? generateRuntimeObject() {
    throw Exception('Not implemented.');
  }

  @override
  void resolveReferences(ParsedStory context) {
    super.resolveReferences(context);
    context.checkForNamingCollisions(
      this,
      indentifier,
      ParsedSymbolType.listItem,
    );
  }

  @override
  String toString() => fullName;
}
