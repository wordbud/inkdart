import 'dart:collection';
import 'story.dart';
import 'list_definition.dart';

/// The underlying type for a list item in ink. It stores the original list definition
/// name as well as the item name, but without the value of the item. When the value is
/// stored, it's stored in a MapEntry of InkListItem and int.
class InkListItem {
  /// The name of the list where the item was originally defined.
  final String? originName;

  /// The main name of the item as defined in ink.
  final String? itemName;

  /// Create an item with the given original list definition name, and the name of this
  /// item.
  InkListItem(this.originName, this.itemName);

  /// Create an item from a dot-separated string of the form "listDefinitionName.listItemName".
  factory InkListItem.fromString(String fullName) {
    final nameParts = fullName.split('.');
    return InkListItem(nameParts[0], nameParts[1]);
  }

  static InkListItem get null_ => InkListItem(null, null);

  bool get isNull => originName == null && itemName == null;

  /// Get the full dot-separated name of the item, in the form "listDefinitionName.itemName".
  String get fullName => '${originName ?? "?"}.$itemName';

  @override
  String toString() => fullName;

  @override
  bool operator ==(Object other) {
    if (other is InkListItem) {
      return other.itemName == itemName && other.originName == originName;
    }
    return false;
  }

  @override
  int get hashCode {
    int originCode = 0;
    int itemCode = itemName?.hashCode ?? 0;
    if (originName != null) {
      originCode = originName.hashCode;
    }
    return originCode + itemCode;
  }
}

/// The InkList is the underlying type that's used to store an instance of a
/// list in ink. It's not used for the *definition* of the list, but for a list
/// value that's stored in a variable.
/// Somewhat confusingly, it's backed by a Dart Map, and has nothing to
/// do with a Dart List!
class InkList extends MapBase<InkListItem, int> {
  final Map<InkListItem, int> _map = {};
  List<String>? _originNames;
  List<ListDefinition>? origins;

  /// Create a new empty ink list.
  InkList();

  /// Create a new ink list that contains the same contents as another list.
  InkList.from(InkList otherList) {
    _map.addAll(otherList);
    if (otherList.originNames != null) {
      _originNames = List<String>.from(otherList.originNames!);
    }
    if (otherList.origins != null) {
      origins = List<ListDefinition>.from(otherList.origins!);
    }
  }

  /// Create a new empty ink list that's intended to hold items from a particular origin
  /// list definition. The origin Story is needed in order to be able to look up that definition.
  InkList.fromOrigin(String singleOriginListName, Story originStory) {
    setInitialOriginName(singleOriginListName);

    ListDefinition? def;
    if (originStory.listDefinitions.tryListGetDefinition(
      singleOriginListName,
      out: def,
    )) {
      origins = [def!];
    } else {
      throw Exception(
        'InkList origin could not be found in story when constructing new list: $singleOriginListName',
      );
    }
  }

  InkList.fromSingleElement(MapEntry<InkListItem, int> singleElement) {
    this[singleElement.key] = singleElement.value;
  }

  /// Converts a string to an ink list and returns for use in the story.
  static InkList fromString(String myListItem, Story originStory) {
    if (myListItem.isEmpty) {
      return InkList();
    }
    final listValue = originStory.listDefinitions.findSingleItemListWithName(
      myListItem,
    );
    if (listValue != null) {
      return InkList.fromSingleElement(listValue);
    } else {
      throw Exception(
        'Could not find the InkListItem from the string \'$myListItem\' to create an InkList because it doesn\'t exist in the original list definition in ink.',
      );
    }
  }

  /// Adds the given item to the ink list. Note that the item must come from a list definition that
  /// is already "known" to this list, so that the item's value can be looked up.
  void addItem(InkListItem item) {
    if (item.originName == null) {
      addItemByName(item.itemName!);
      return;
    }

    for (var origin in origins ?? []) {
      if (origin.name == item.originName) {
        int? intVal;
        if (origin.tryGetValueForItem(item, out: intVal)) {
          this[item] = intVal!;
          return;
        } else {
          throw Exception(
            'Could not add the item $item to this list because it doesn\'t exist in the original list definition in ink.',
          );
        }
      }
    }

    throw Exception(
      'Failed to add item to list because the item was from a new list definition that wasn\'t previously known to this list. Only items from previously known lists can be used, so that the int value can be found.',
    );
  }

  /// Adds the given item to the ink list, attempting to find the origin list definition that it belongs to.
  void addItemByName(String itemName, [Story? storyObject]) {
    ListDefinition? foundListDef;

    if (origins != null) {
      for (var origin in origins!) {
        if (origin.containsItemWithName(itemName)) {
          if (foundListDef != null) {
            throw Exception(
              'Could not add the item $itemName to this list because it could come from either ${origin.name} or ${foundListDef.name}',
            );
          } else {
            foundListDef = origin;
          }
        }
      }
    }

    if (foundListDef == null) {
      if (storyObject == null) {
        throw Exception(
          'Could not add the item $itemName to this list because it isn\'t known to any list definitions previously associated with this list, and no ink Story object was provided to create it from.',
        );
      } else {
        final newItem = fromString(itemName, storyObject).orderedItems[0];
        this[newItem.key] = newItem.value;
      }
    } else {
      final item = InkListItem(foundListDef.name, itemName);
      final itemVal = foundListDef.valueForItem(item);
      this[item] = itemVal;
    }
  }

  /// Returns true if this ink list contains an item with the given short name
  /// (ignoring the original list where it was defined).
  bool containsItemNamed(String itemName) {
    for (var itemWithValue in entries) {
      if (itemWithValue.key.itemName == itemName) return true;
    }
    return false;
  }

  ListDefinition? get originOfMaxItem {
    if (origins == null) return null;

    final maxOriginName = maxItem.key.originName;
    for (var origin in origins!) {
      if (origin.name == maxOriginName) {
        return origin;
      }
    }

    return null;
  }

  List<String>? get originNames {
    if (isNotEmpty) {
      if (_originNames == null && isNotEmpty) {
        _originNames = [];
      } else {
        _originNames?.clear();
      }

      for (var itemAndValue in entries) {
        _originNames?.add(itemAndValue.key.originName!);
      }
    }

    return _originNames;
  }

  void setInitialOriginName(String initialOriginName) {
    _originNames = [initialOriginName];
  }

  void setInitialOriginNames(List<String>? initialOriginNames) {
    if (initialOriginNames == null) {
      _originNames = null;
    } else {
      _originNames = List<String>.from(initialOriginNames);
    }
  }

  /// Get the maximum item in the list, equivalent to calling LIST_MAX(list) in ink.
  MapEntry<InkListItem, int> get maxItem {
    MapEntry<InkListItem, int> max = MapEntry(InkListItem.null_, 0);
    for (var kv in entries) {
      if (max.key.isNull || kv.value > max.value) {
        max = kv;
      }
    }
    return max;
  }

  /// Get the minimum item in the list, equivalent to calling LIST_MIN(list) in ink.
  MapEntry<InkListItem, int> get minItem {
    var min = MapEntry(InkListItem.null_, 0);
    for (var kv in entries) {
      if (min.key.isNull || kv.value < min.value) {
        min = kv;
      }
    }
    return min;
  }

  /// The inverse of the list, equivalent to calling LIST_INVERSE(list) in ink
  InkList get inverse {
    var list = InkList();
    if (origins != null) {
      for (var origin in origins!) {
        for (var itemAndValue in origin.items.entries) {
          if (!containsKey(itemAndValue.key)) {
            list[itemAndValue.key] = itemAndValue.value;
          }
        }
      }
    }
    return list;
  }

  /// The list of all items from the original list definition, equivalent to calling
  /// LIST_ALL(list) in ink.
  InkList get all {
    var list = InkList();
    if (origins != null) {
      for (var origin in origins!) {
        for (var itemAndValue in origin.items.entries) {
          list[itemAndValue.key] = itemAndValue.value;
        }
      }
    }
    return list;
  }

  /// Returns a new list that is the combination of the current list and one that's
  /// passed in. Equivalent to calling (list1 + list2) in ink.
  InkList union(InkList otherList) {
    var union = InkList.from(this);
    for (var kv in otherList.entries) {
      union[kv.key] = kv.value;
    }
    return union;
  }

  /// Returns a new list that is the intersection of the current list with another
  /// list that's passed in - i.e. a list of the items that are shared between the
  /// two other lists. Equivalent to calling (list1 ^ list2) in ink.
  InkList intersect(InkList otherList) {
    var intersection = InkList();
    for (var kv in entries) {
      if (otherList.containsKey(kv.key)) {
        intersection[kv.key] = kv.value;
      }
    }
    return intersection;
  }

  /// Fast test for the existence of any intersection between the current list and another
  bool hasIntersection(InkList otherList) {
    for (var kv in entries) {
      if (otherList.containsKey(kv.key)) {
        return true;
      }
    }
    return false;
  }

  /// Returns a new list that's the same as the current one, except with the given items
  /// removed that are in the passed in list. Equivalent to calling (list1 - list2) in ink.
  InkList without(InkList listToRemove) {
    var result = InkList.from(this);
    for (var kv in listToRemove.entries) {
      result.remove(kv.key);
    }
    return result;
  }

  /// Returns true if the current list contains all the items that are in the list that
  /// is passed in. Equivalent to calling (list1 ? list2) in ink.
  bool containsAll(InkList otherList) {
    if (otherList.isEmpty || isEmpty) return false;
    for (var kv in otherList.entries) {
      if (!containsKey(kv.key)) return false;
    }
    return true;
  }

  /// Returns true if the current list contains an item matching the given name.
  bool contains(String listItemName) {
    for (var kv in entries) {
      if (kv.key.itemName == listItemName) return true;
    }
    return false;
  }

  /// Returns true if all the item values in the current list are greater than all the
  /// item values in the passed in list. Equivalent to calling (list1 > list2) in ink.
  bool greaterThan(InkList otherList) {
    if (isEmpty) return false;
    if (otherList.isEmpty) return true;

    // All greater
    return minItem.value > otherList.maxItem.value;
  }

  /// Returns true if the item values in the current list overlap or are all greater than
  /// the item values in the passed in list. None of the item values in the current list must
  /// fall below the item values in the passed in list. Equivalent to (list1 >= list2) in ink,
  /// or LIST_MIN(list1) >= LIST_MIN(list2) && LIST_MAX(list1) >= LIST_MAX(list2).
  bool greaterThanOrEquals(InkList otherList) {
    if (isEmpty) return false;
    if (otherList.isEmpty) return true;

    return minItem.value >= otherList.minItem.value &&
        maxItem.value >= otherList.maxItem.value;
  }

  /// Returns true if all the item values in the current list are less than all the
  /// item values in the passed in list. Equivalent to calling (list1 < list2) in ink.
  bool lessThan(InkList otherList) {
    if (otherList.isEmpty) return false;
    if (isEmpty) return true;

    return maxItem.value < otherList.minItem.value;
  }

  /// Returns true if the item values in the current list overlap or are all less than
  /// the item values in the passed in list. None of the item values in the current list must
  /// go above the item values in the passed in list. Equivalent to (list1 <= list2) in ink,
  /// or LIST_MAX(list1) <= LIST_MAX(list2) && LIST_MIN(list1) <= LIST_MIN(list2).
  bool lessThanOrEquals(InkList otherList) {
    if (otherList.isEmpty) return false;
    if (isEmpty) return true;

    return maxItem.value <= otherList.maxItem.value &&
        minItem.value <= otherList.minItem.value;
  }

  InkList maxAsList() {
    if (isNotEmpty) {
      return InkList.fromSingleElement(maxItem);
    } else {
      return InkList();
    }
  }

  InkList minAsList() {
    if (isNotEmpty) {
      return InkList.fromSingleElement(minItem);
    } else {
      return InkList();
    }
  }

  /// Returns a sublist with the elements given the minimum and maxmimum bounds.
  /// The bounds can either be ints which are indices into the entire (sorted) list,
  /// or they can be InkLists themselves. These are intended to be single-item lists so
  /// you can specify the upper and lower bounds. If you pass in multi-item lists, it'll
  /// use the minimum and maximum items in those lists respectively.
  /// WARNING: Calling this method requires a full sort of all the elements in the list.
  InkList listWithSubRange(dynamic minBound, dynamic maxBound) {
    if (isEmpty) return InkList();

    var ordered = orderedItems;

    int minValue = 0;
    int maxValue = 0x7fffffff; // int.MaxValue

    if (minBound is int) {
      minValue = minBound;
    } else if (minBound is InkList && minBound.isNotEmpty) {
      minValue = minBound.minItem.value;
    }

    if (maxBound is int) {
      maxValue = maxBound;
    } else if (maxBound is InkList && maxBound.isNotEmpty) {
      maxValue = maxBound.maxItem.value;
    }

    var subList = InkList();
    subList.setInitialOriginNames(originNames);
    for (var item in ordered) {
      if (item.value >= minValue && item.value <= maxValue) {
        subList[item.key] = item.value;
      }
    }

    return subList;
  }

  @override
  bool operator ==(Object other) {
    var otherRawList = other as InkList?;
    if (otherRawList == null) return false;
    if (otherRawList.length != length) return false;

    for (var kv in entries) {
      if (!otherRawList.containsKey(kv.key)) return false;
    }

    return true;
  }

  @override
  int get hashCode {
    int ownHash = 0;
    for (var kv in entries) {
      ownHash += kv.key.hashCode;
    }
    return ownHash;
  }

  List<MapEntry<InkListItem, int>> get orderedItems {
    var ordered = List<MapEntry<InkListItem, int>>.from(entries);
    ordered.sort((x, y) {
      // Ensure consistent ordering of mixed lists.
      if (x.value == y.value) {
        return x.key.originName!.compareTo(y.key.originName!);
      } else {
        return x.value.compareTo(y.value);
      }
    });
    return ordered;
  }

  /// If you have an InkList that's known to have one single item, this is a convenient way to get it.
  InkListItem get singleItem {
    for (var item in keys) {
      return item;
    }
    return InkListItem.null_;
  }

  /// Returns a string in the form "a, b, c" with the names of the items in the list, without
  /// the origin list definition names. Equivalent to writing {list} in ink.
  @override
  String toString() {
    var ordered = orderedItems;

    var sb = StringBuffer();
    for (int i = 0; i < ordered.length; i++) {
      if (i > 0) {
        sb.write(', ');
      }

      var item = ordered[i].key;
      sb.write(item.itemName);
    }

    return sb.toString();
  }

  // MapBase implementation
  @override
  int? operator [](Object? key) => _map[key as InkListItem];

  @override
  void operator []=(InkListItem key, int value) {
    _map[key] = value;
  }

  @override
  void clear() {
    _map.clear();
  }

  @override
  Iterable<InkListItem> get keys => _map.keys;

  @override
  int? remove(Object? key) => _map.remove(key as InkListItem);

  @override
  Iterable<int> get values => _map.values;

  @override
  bool containsKey(Object? key) => _map.containsKey(key as InkListItem);

  @override
  bool containsValue(Object? value) => _map.containsValue(value as int);

  @override
  void addAll(Map<InkListItem, int> other) {
    _map.addAll(other);
  }

  @override
  void addEntries(Iterable<MapEntry<InkListItem, int>> entries) {
    _map.addEntries(entries);
  }

  @override
  Map<RK, RV> cast<RK, RV>() => _map.cast<RK, RV>();

  @override
  void removeWhere(bool Function(InkListItem key, int value) test) {
    _map.removeWhere(test);
  }

  @override
  void updateAll(int Function(InkListItem key, int value) update) {
    _map.updateAll(update);
  }

  @override
  int update(
    InkListItem key,
    int Function(int value) update, {
    int Function()? ifAbsent,
  }) {
    return _map.update(key, update, ifAbsent: ifAbsent);
  }

  @override
  int putIfAbsent(InkListItem key, int Function() ifAbsent) {
    return _map.putIfAbsent(key, ifAbsent);
  }

  @override
  int get length => _map.length;

  @override
  bool get isEmpty => _map.isEmpty;

  @override
  bool get isNotEmpty => _map.isNotEmpty;

  @override
  Iterable<MapEntry<InkListItem, int>> get entries => _map.entries;

  @override
  Map<RK, RV> map<RK, RV>(
    MapEntry<RK, RV> Function(InkListItem key, int value) convert,
  ) {
    return _map.map(convert);
  }

  @override
  void forEach(void Function(InkListItem key, int value) action) {
    _map.forEach(action);
  }
}
