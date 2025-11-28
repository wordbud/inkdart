import '../../../../runtime_engine/object.dart';
import '../identifier.dart';
import '../object.dart';
import '../story.dart';
import '../symbol_type.dart';
import 'list_definition.dart';

class ListElementDefinition extends ParsedObject {
  int seriesValue = 0;

  @override
  ListDefinition? get parent => super.parent as ListDefinition?;

  @override
  set parent(ParsedObject? value) {
    super.parent = value;
  }

  String get fullName {
    final parentList = parent;
    if (parentList == null) {
      throw Exception("Can't get full name without a parent list.");
    }

    return '${parentList.identifier?.name}.${name}';
  }

  @override
  String get typeName => 'ListElement';

  String? get name => indentifier.name;

  final Identifier indentifier;
  final bool inInitialList;
  final int? explicitValue;

  ListElementDefinition(
    this.indentifier,
    this.inInitialList, [
    this.explicitValue,
  ]) : super();

  @override
  RuntimeObject? generateRuntimeObject() {
    throw Exception('Not implemented.');
  }

  @override
  void resolveReferences(Story context) {
    super.resolveReferences(context);
    context.checkForNamingCollisions(this, indentifier, SymbolType.listItem);
  }

  @override
  String toString() => fullName;
}
