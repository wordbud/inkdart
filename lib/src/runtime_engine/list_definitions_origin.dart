import 'package:inkdart/src/runtime_engine/list_definition.dart';
import 'package:inkdart/src/runtime_engine/list_value.dart' as list_value;
import 'package:inkdart/src/runtime_engine/ink_list.dart';

class ListDefinitionsOrigin {
  final Map<String, ListDefinition> _lists;
  final Map<String, list_value.ListValue> _allUnambiguousListValueCache;

  List<ListDefinition> get lists => _lists.values.toList();

  ListDefinitionsOrigin(List<ListDefinition> lists)
    : _lists = {},
      _allUnambiguousListValueCache = {} {
    for (var list in lists) {
      _lists[list.name] = list;

      for (var entry in list.items.entries) {
        var item = entry.key;
        var val = entry.value;
        var inkList = InkList();
        inkList[item] = val;
        var listValue = list_value.ListValue(inkList);

        // May be ambiguous, but compiler should've caught that,
        // so we may be doing some replacement here, but that's okay.
        _allUnambiguousListValueCache[item.itemName!] = listValue;
        _allUnambiguousListValueCache[item.fullName] = listValue;
      }
    }
  }

  bool tryListGetDefinition(String name, ListDefinition? def) {
    def = _lists[name];
    return def != null;
  }

  list_value.ListValue? findSingleItemListWithName(String name) {
    if (name.trim().isEmpty) return null;
    return _allUnambiguousListValueCache[name];
  }
}
