import '../../../../runtime_engine/ink_list.dart';
import '../../../../runtime_engine/list_definition.dart';
import '../../../../runtime_engine/object.dart';
import '../../../../runtime_engine/value.dart';
import '../identifier.dart';
import '../object.dart';
import '../story.dart';
import '../symbol_type.dart';
import '../variable/variable_assignment.dart';
import 'list_element_definition.dart';

class ListDefinition extends ParsedObject {
  Identifier? identifier;
  VariableAssignment? variableAssignment;

  @override
  String get typeName => 'ListDefinition';

  Map<String, ListElementDefinition>? _elementsByName;

  RuntimeListDefinition get runtimeListDefinition {
    final allItems = <String, int>{};
    for (final e in itemDefinitions) {
      if (!allItems.containsKey(e.name)) {
        allItems[e.name!] = e.seriesValue;
      } else {
        error(
          'List \'${identifier}\' contains duplicate items called \'${e.name}\'',
        );
      }
    }

    return RuntimeListDefinition(identifier?.name ?? '', allItems);
  }

  ListElementDefinition? itemNamed(String itemName) {
    if (_elementsByName == null) {
      _elementsByName = {};

      for (final el in itemDefinitions) {
        if (el.name != null) {
          _elementsByName![el.name!] = el;
        }
      }
    }

    return _elementsByName![itemName];
  }

  final List<ListElementDefinition> itemDefinitions;

  ListDefinition(this.itemDefinitions) : super() {
    var currentValue = 1;
    for (final e in itemDefinitions) {
      if (e.explicitValue != null) {
        currentValue = e.explicitValue!;
      }

      e.seriesValue = currentValue;

      currentValue += 1;
    }

    addContent(itemDefinitions);
  }

  @override
  RuntimeObject? generateRuntimeObject() {
    final initialValues = RuntimeInkList();
    for (final itemDef in itemDefinitions) {
      if (itemDef.inInitialList) {
        final item = RuntimeInkListItem(identifier?.name, itemDef.name);
        initialValues.add(item, itemDef.seriesValue);
      }
    }

    // Set origin name, so
    initialValues.setInitialOriginName(identifier?.name ?? '');

    return RuntimeListValue.fromInkList(initialValues);
  }

  @override
  void resolveReferences(Story context) {
    super.resolveReferences(context);
    if (identifier != null) {
      context.checkForNamingCollisions(this, identifier!, SymbolType.list);
    }
  }
}
