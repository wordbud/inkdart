import 'ink_list.dart';

/// Represents a list definition in ink, which is a collection of items with associated integer values.
class ListDefinition {
  /// The name of this list definition.
  final String name;

  /// The items in this list definition, mapping from InkListItem to integer value.
  final Map<InkListItem, int> items;

  /// Create a new list definition with the given name and items.
  ListDefinition(this.name, this.items);

  /// Try to get the value for an item in this list definition.
  /// Returns true if the item was found, false otherwise.
  /// The value is returned in the [out] parameter.
  bool tryGetValueForItem(InkListItem item, {int? out}) {
    final value = items[item];
    if (value != null) {
      out = value;
      return true;
    }
    return false;
  }

  /// Get the value for an item in this list definition.
  /// Throws an exception if the item is not found.
  int valueForItem(InkListItem item) {
    final value = items[item];
    if (value == null) {
      throw Exception('Item $item not found in list definition $name');
    }
    return value;
  }

  /// Check if this list definition contains an item with the given name.
  bool containsItemWithName(String itemName) {
    for (var item in items.keys) {
      if (item.itemName == itemName) {
        return true;
      }
    }
    return false;
  }
}
