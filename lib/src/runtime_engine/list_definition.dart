import 'ink_list.dart';

class RuntimeListDefinition {
  //----------------------------
  // INSTANCE VARIABLES

  final String _name;
  final Map<RuntimeInkListItem, int> _items = {};

  // The main representation should be simple item names rather than a
  // RawListItem, since we mainly want to access items based on their simple
  // name, since that's how they'll be most commonly requested from ink.
  final Map<String, int> _itemNameToValues;

  //----------------------------
  // GETTERS & SETTERS

  String get name => _name;
  Map<RuntimeInkListItem, int> get items => _items;

  //----------------------------
  // CONSTRUCTORS

  RuntimeListDefinition(String name, Map<String, int> items)
    : _name = name,
      _itemNameToValues = items {
    for (final itemNameAndValue in _itemNameToValues.entries) {
      final item = RuntimeInkListItem(name, itemNameAndValue.key);
      _items[item] = itemNameAndValue.value;
    }
  }

  //----------------------------
  // PUBLIC METHODS

  int valueForItem(RuntimeInkListItem item) {
    final intVal = _itemNameToValues[item.itemName];
    if (intVal != null) {
      return intVal;
    } else {
      return 0;
    }
  }

  bool containsItem(RuntimeInkListItem item) {
    if (item.originName != name) {
      return false;
    }

    return _itemNameToValues.containsKey(item.itemName);
  }

  bool containsItemWithName(String itemName) {
    return _itemNameToValues.containsKey(itemName);
  }

  /// Returns item if exists in Map; returns null if doesn't exist.
  /// (changed from orig C# code because Dart doesn't have 'out' parameters)
  RuntimeInkListItem? tryGetItemWithValue(int val) {
    for (final namedItem in _itemNameToValues.entries) {
      if (namedItem.value == val) {
        return RuntimeInkListItem(name, namedItem.key);
      }
    }

    return null;
  }

  /// Returns item if exists in Map; returns null if doesn't exist.
  /// (changed from orig C# code because Dart doesn't have 'out' parameters)
  int? tryGetValueForItem(RuntimeInkListItem item) {
    return _itemNameToValues[item.itemName];
  }
}
