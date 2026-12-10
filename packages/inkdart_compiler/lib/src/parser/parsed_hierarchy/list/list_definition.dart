import 'package:inkdart_runtime/src/ink_list.dart';
import 'package:inkdart_runtime/src/list_definition.dart';
import 'package:inkdart_runtime/src/object.dart';
import 'package:inkdart_runtime/src/value.dart';
import '../identifier.dart';
import '../object.dart';
import '../story.dart';
import '../symbol_type.dart';
import '../variable/variable_assignment.dart';
import 'list_element_definition.dart';

class ParsedListDefinition extends ParsedObject {
  //----------------------------
  // INSTANCE VARIABLES

  ParsedIdentifier? identifier;
  ParsedVariableAssignment? variableAssignment;
  Map<String, ParsedListElementDefinition>? _elementsByName;
  final List<ParsedListElementDefinition> itemDefinitions;

  //----------------------------
  // CONSTRUCTORS

  ParsedListDefinition(this.itemDefinitions) : super() {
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

  //----------------------------
  // GETTERS & SETTERS

  @override
  String get typeName => 'ListDefinition';

  RuntimeListDefinition get runtimeListDefinition {
    final allItems = <String, int>{};
    for (final e in itemDefinitions) {
      if (!allItems.containsKey(e.name)) {
        allItems[e.name!] = e.seriesValue;
      } else {
        error(
          'List \'$identifier\' contains duplicate items called \'${e.name}\'',
        );
      }
    }

    return RuntimeListDefinition(identifier?.name ?? '', allItems);
  }

  //----------------------------
  // PUBLIC METHODS

  ParsedListElementDefinition? itemNamed(String itemName) {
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

  @override
  RuntimeObject? generateRuntimeObject() {
    final initialValues = RuntimeInkList();
    for (final itemDef in itemDefinitions) {
      if (itemDef.inInitialList) {
        final item = RuntimeInkListItem(identifier?.name, itemDef.name);
        initialValues[item] = itemDef.seriesValue;
      }
    }

    // Set origin name, so
    initialValues.setInitialOriginName(identifier?.name ?? '');

    return RuntimeListValue.fromInkList(initialValues);
  }

  @override
  void resolveReferences(ParsedStory context) {
    super.resolveReferences(context);
    if (identifier != null) {
      context.checkForNamingCollisions(
        this,
        identifier!,
        ParsedSymbolType.list,
      );
    }
  }
}
