import 'ink_list.dart';

/// Represents a list definition in the Ink runtime.
class ListDefinition {
  final String _name;
  final Map<String, int> _itemNameToValues;
  Map<InkListItem, int>? _items;

  ListDefinition(this._name, this._itemNameToValues);

  String get name => _name;

  Map<InkListItem, int> get items {
    if (_items == null) {
      _items = {};
      for (var entry in _itemNameToValues.entries) {
        var item = InkListItem(name, entry.key);
        _items![item] = entry.value;
      }
    }
    return _items!;
  }

  int valueForItem(InkListItem item) {
    return _itemNameToValues[item.itemName] ?? 0;
  }

  bool containsItem(InkListItem item) {
    if (item.originName != name) return false;
    return _itemNameToValues.containsKey(item.itemName);
  }

  bool containsItemWithName(String itemName) {
    return _itemNameToValues.containsKey(itemName);
  }

  (InkListItem, bool) tryGetItemWithValue(int val) {
    for (var entry in _itemNameToValues.entries) {
      if (entry.value == val) {
        return (InkListItem(name, entry.key), true);
      }
    }
    return (InkListItem.nullItem, false);
  }

  (int?, bool) tryGetValueForItem(InkListItem item) {
    final value = _itemNameToValues[item.itemName];
    return (value, value != null);
  }
}
