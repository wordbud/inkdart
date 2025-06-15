import 'list_definition.dart';
import 'value.dart';

class ListDefinitionsOrigin {
  //----------------------------
  // INSTANCE VARIABLES

  final Map<String, ListDefinition> _lists;
  final Map<String, ListValue> _allUnambiguousListValueCache;

  //----------------------------
  // CONSTRUCTORS

  ListDefinitionsOrigin(List<ListDefinition> lists)
    : _lists = {},
      _allUnambiguousListValueCache = {} {
    for (final list in lists) {
      _lists[list.name] = list;

      for (final itemWithValue in list.items.entries) {
        final item = itemWithValue.key;
        final val = itemWithValue.value;
        final listValue = ListValue.fromInkListItem(item, val);

        // May be ambiguous, but compiler should've caught that,
        // so we may be doing some replacement here, but that's okay.
        _allUnambiguousListValueCache[item.itemName!] = listValue;
        _allUnambiguousListValueCache[item.fullName] = listValue;
      }
    }
  }

  //----------------------------
  // GETTERS & SETTERS

  List<ListDefinition> get lists {
    final List<ListDefinition> listOfLists = [];
    for (final namedList in _lists.entries) {
      listOfLists.add(namedList.value);
    }
    return listOfLists;
  }

  //----------------------------
  // PUBLIC METHODS

  /// Returns ListDefinition if value in _lists Map;
  /// returns null if value not present in Map.
  /// (changed from C# out parameter implementation)
  ListDefinition? tryListGetDefinition(String? name) {
    if (name == null) {
      return null;
    }
    return _lists[name];
  }

  /// Returns ListValue if value in _lists Map;
  /// returns null if value not present in Map.
  /// (changed from C# out parameter implementation)
  ListValue? findSingleItemListWithName(String? name) {
    if (name != null && name.isNotEmpty) {
      return _allUnambiguousListValueCache[name];
    }
    return null;
  }
}
