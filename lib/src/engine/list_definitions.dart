import 'list_definition.dart';
import 'ink_list.dart';

/// A collection of list definitions in an ink story.
class ListDefinitions {
  final Map<String, ListDefinition> _lists;

  ListDefinitions(this._lists);

  /// Try to get a list definition by name.
  /// Returns true if the list was found, false otherwise.
  /// The list is returned in the [out] parameter.
  bool tryListGetDefinition(String name, {ListDefinition? out}) {
    final list = _lists[name];
    if (list != null) {
      out = list;
      return true;
    }
    return false;
  }

  /// Find a single item list with the given name.
  /// Returns a MapEntry containing the item and its value if found, null otherwise.
  MapEntry<InkListItem, int>? findSingleItemListWithName(String itemName) {
    for (var list in _lists.values) {
      for (var item in list.items.entries) {
        if (item.key.itemName == itemName) {
          return item;
        }
      }
    }
    return null;
  }
}
