import 'package:collection/collection.dart';
import 'package:equatable/equatable.dart';

import 'list_definition.dart';
import 'story.dart';
import 'value.dart';

/// The underlying type for a list item in ink. It stores the original list
/// definition name as well as the item name, but without the value of the item.
/// When the value is stored, it's stored in a KeyValuePair of InkListItem and
/// int.
class RuntimeInkListItem extends Equatable {
  //----------------------------
  // INSTANCE VARIABLES

  /// The name of the list where the item was originally defined.
  final String? originName;

  /// The main name of the item as defined in ink.
  final String? itemName;

  //----------------------------
  // GETTERS & SETTERS

  bool get isNull => originName == null && itemName == null;

  /// Get the full dot-separated name of the item, in the form
  /// "listDefinitionName.itemName".
  String get fullName => "${originName ?? "?"}.${itemName ?? "?"}";
  // (above is a slight deviation from the source C# logic bc yikes itemName
  // could be null, seems very unsafe)

  @override
  List<Object?> get props => [originName, itemName];

  //----------------------------
  // CONSTRUCTORS

  /// Create an item with the given original list definition name, and the name
  /// of this item.
  RuntimeInkListItem(this.originName, this.itemName);

  /// Create an item from a dot-separted string of the form
  /// "listDefinitionName.listItemName".
  RuntimeInkListItem.fromFullName(String fullName)
    : originName = fullName.split('.')[0],
      itemName = fullName.split('.')[1];

  // can't use 'null' name from orig code bc it's dart keyword
  static RuntimeInkListItem getNull() => RuntimeInkListItem(null, null);

  //----------------------------
  // PUBLIC METHODS

  /// Get the full dot-separated name of the item, in the form
  /// "listDefinitionName.itemName".
  /// Calls fullName internally.
  @override
  String toString() {
    return fullName;
  }
}

/// The InkList is the underlying type that's used to store an instance of a
/// list in ink. It's not used for the *definition* of the list, but for a list
/// value that's stored in a variable.
/// Somewhat confusingly, it's backed by a C# Dictionary, and has nothing to
/// do with a C# List!
class RuntimeInkList extends DelegatingMap<RuntimeInkListItem, int> {
  //----------------------------
  // INSTANCE VARIABLES

  final List<String> _originNames = [];

  // Story has to set this so that the value knows its origin,
  // necessary for certain operations (e.g. interacting with ints).
  // Only the story has access to the full set of lists, so that
  // the origin can be resolved from the originListName.
  List<RuntimeListDefinition>? origins;

  //----------------------------
  // GETTERS & SETTERS

  RuntimeListDefinition? get originOfMaxItem {
    if (origins == null) {
      return null;
    }

    final maxOriginName = maxItem.key.originName;
    for (final origin in origins!) {
      if (origin.name == maxOriginName) {
        return origin;
      }
    }

    return null;
  }

  /// Get the maximum item in the list, equivalent to calling LIST_MAX(list)
  /// in ink.
  MapEntry<RuntimeInkListItem, int> get maxItem {
    MapEntry<RuntimeInkListItem, int> max = MapEntry(
      RuntimeInkListItem.getNull(),
      0,
    );
    for (final kv in entries) {
      if (max.key.isNull || kv.value > max.value) {
        max = kv;
      }
    }
    return max;
  }

  /// Get the minimum item in the list, equivalent to calling LIST_MIN(list)
  /// in ink.
  MapEntry<RuntimeInkListItem, int> get minItem {
    MapEntry<RuntimeInkListItem, int> min = MapEntry(
      RuntimeInkListItem.getNull(),
      0,
    );
    for (final kv in entries) {
      if (min.key.isNull || kv.value < min.value) {
        min = kv;
      }
    }
    return min;
  }

  // Origin name needs to be serialised when content is empty,
  // assuming a name is availble, for list definitions with variable
  // that is currently empty.
  List<String> get originNames {
    if (isNotEmpty) {
      _originNames.clear();
      _originNames.addAll(keys.map((e) => e.originName!).toList());
    }

    return _originNames;
  }

  /// The inverse of the list, equivalent to calling LIST_INVERSE(list) in ink
  RuntimeInkList get inverse {
    final list = RuntimeInkList();
    if (origins != null) {
      for (final origin in origins!) {
        for (final itemAndValue in origin.items.entries) {
          if (!containsKey(itemAndValue.key)) {
            list[itemAndValue.key] = itemAndValue.value;
          }
        }
      }
    }
    return list;
  }

  /// The list of all items from the original list definition, equivalent to
  /// calling LIST_ALL(list) in ink.
  RuntimeInkList get all {
    final list = RuntimeInkList();
    if (origins != null) {
      for (final origin in origins!) {
        list.addAll(origin.items);
      }
    }
    return list;
  }

  List<MapEntry<RuntimeInkListItem, int>> get orderedItems {
    final List<MapEntry<RuntimeInkListItem, int>> ordered = [];
    ordered.addAll(entries);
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

  /// If you have an InkList that's known to have one single item, this is a
  /// convenient way to get it.
  RuntimeInkListItem get singleItem {
    for (final item in entries) {
      return item.key;
    }
    return RuntimeInkListItem.getNull();
  }

  /// Return the hashcode for this object, used for comparisons and inserting
  /// into dictionaries.
  @override
  int get hashCode {
    int ownHash = 0;
    for (final kv in entries) {
      ownHash += kv.key.hashCode;
    }
    return ownHash;
  }

  //----------------------------
  // CONSTRUCTORS

  /// Create a new empty ink list.
  RuntimeInkList() : super({});

  /// Create a new ink list that contains the same contents as another list.
  /// Note: We use Map.from() to create a copy because DelegatingMap wraps
  /// the map reference rather than copying it.
  RuntimeInkList.fromOtherList(RuntimeInkList otherList)
    : super(Map.from(otherList)) {
    _originNames.clear();
    _originNames.addAll(otherList.originNames);
    if (otherList.origins != null) {
      origins = List<RuntimeListDefinition>.from(otherList.origins!);
    }
  }

  /// Create a new empty ink list that's intended to hold items from a
  /// particular origin list definition. The origin Story is needed in order to
  /// be able to look up that definition.
  RuntimeInkList.emptyFromSingleOrigin(
    String singleOriginListName,
    RuntimeStory originStory,
  ) : super({}) {
    setInitialOriginName(singleOriginListName);

    final RuntimeListDefinition? def = originStory.listDefinitions
        ?.tryListGetDefinition(singleOriginListName);
    if (def != null) {
      origins = [def];
    } else {
      throw Exception(
        "InkList origin could not be found in story when constructing new "
        "list: $singleOriginListName",
      );
    }
  }

  RuntimeInkList.fromSingleElement(
    MapEntry<RuntimeInkListItem, int> singleElement,
  ) : super({singleElement.key: singleElement.value});

  /// Converts a string to an ink list and returns for use in the story.
  /// Returns InkList created from string list item.
  static RuntimeInkList fromString(
    String myListItem,
    RuntimeStory originStory,
  ) {
    if (myListItem.isEmpty) {
      return RuntimeInkList();
    }

    final RuntimeListValue? listValue = originStory.listDefinitions
        ?.findSingleItemListWithName(myListItem);
    if (listValue != null) {
      return RuntimeInkList.fromOtherList(listValue.value);
    } else {
      throw Exception(
        "Could not find the InkListItem from the string '$myListItem' "
        "to create an InkList because it doesn't exist in the original list "
        "definition in ink.",
      );
    }
  }

  //----------------------------
  // PUBLIC METHODS

  /// Adds the given item to the ink list. Note that the item must come from a
  /// list definition that is already "known" to this list, so that the item's
  /// value can be looked up. By "known", we mean that it already has items in
  /// it from that source, or it did at one point - it can't be a completely
  /// fresh empty list, or a list that only contains items from a different
  /// list definition.
  void addItem(RuntimeInkListItem item) {
    if (item.originName == null) {
      addItemName(item.itemName!);
      return;
    }

    for (final origin in origins!) {
      if (origin.name == item.originName) {
        final int? intVal = origin.tryGetValueForItem(item);
        if (intVal != null) {
          this[item] = intVal;
          return;
        } else {
          throw Exception(
            "Could not add the item $item "
            "to this list because it doesn't exist in the original list "
            "definition in ink.",
          );
        }
      }
    }

    throw Exception(
      "Failed to add item to list because the item was from a new list "
      "definition that wasn't previously known to this list. Only items from "
      "previously known lists can be used, so that the int value can be found.",
    );
  }

  /// Adds the given item to the ink list, attempting to find the origin list
  /// definition that it belongs to. The item must therefore come from a list
  /// definition that is already "known" to this list, so that the item's value
  /// can be looked up. By "known", we mean that it already has items in it
  /// from that source, or it did at one point - it can't be a completely fresh
  /// empty list, or a list that only contains items from a different list
  /// definition.
  /// You can also provide the Story object, so in the case of an unknown
  /// element, it can be created fresh
  void addItemName(String itemName, [RuntimeStory? storyObject]) {
    RuntimeListDefinition? foundListDef;

    if (origins != null) {
      for (final origin in origins!) {
        if (origin.containsItemWithName(itemName)) {
          if (foundListDef != null) {
            throw Exception(
              "Could not add the item $itemName to this list because it could "
              "come from either ${origin.name} or ${foundListDef.name}",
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
          "Could not add the item $itemName to this list because it isn't "
          "known to any list definitions previously associated with this list, "
          "and no ink Story object was provided to create it from.",
        );
      } else {
        final newItem = RuntimeInkList.fromString(
          itemName,
          storyObject,
        ).orderedItems[0];
        this[newItem.key] = newItem.value;
      }
    } else {
      final item = RuntimeInkListItem(foundListDef.name, itemName);
      final itemVal = foundListDef.valueForItem(item);
      this[item] = itemVal;
    }
  }

  /// Returns true if this ink list contains an item with the given short name
  /// (ignoring the original list where it was defined).
  bool containsItemNamed(String itemName) {
    for (final itemWithValue in entries) {
      if (itemWithValue.key.itemName == itemName) return true;
    }
    return false;
  }

  void setInitialOriginName(String initialOriginName) {
    _originNames.clear();
    _originNames.add(initialOriginName);
  }

  void setInitialOriginNames(List<String>? initialOriginNames) {
    _originNames.clear();
    if (initialOriginNames != null) {
      _originNames.addAll(initialOriginNames);
    }
  }

  /// Returns a new list that is the combination of the current list and one
  /// that's passed in. Equivalent to calling (list1 + list2) in ink.
  RuntimeInkList union(RuntimeInkList otherList) {
    final union = RuntimeInkList.fromOtherList(this);
    union.addAll(otherList);
    return union;
  }

  /// Returns a new list that is the intersection of the current list with
  /// another list that's passed in - i.e. a list of the items that are shared
  /// between the two other lists. Equivalent to calling (list1 ^ list2) in ink.
  RuntimeInkList intersect(RuntimeInkList otherList) {
    final intersection = RuntimeInkList();
    for (final kv in entries) {
      if (otherList.containsKey(kv.key)) {
        intersection[kv.key] = kv.value;
      }
    }
    return intersection;
  }

  /// Fast test for the existence of any intersection between the current list
  /// and another
  bool hasIntersection(RuntimeInkList otherList) {
    for (final kv in entries) {
      if (otherList.containsKey(kv.key)) {
        return true;
      }
    }
    return false;
  }

  /// Returns a new list that's the same as the current one, except with the
  /// given items removed that are in the passed in list. Equivalent to calling
  /// (list1 - list2) in ink.
  RuntimeInkList without(RuntimeInkList listToRemove) {
    final result = RuntimeInkList.fromOtherList(this);
    for (final kv in listToRemove.entries) {
      result.remove(kv.key);
    }
    return result;
  }

  /// Returns true if the current list contains all the items that are in the
  /// list that is passed in. Equivalent to calling (list1 ? list2) in ink.
  bool containsAllItems(RuntimeInkList otherList) {
    if (otherList.isEmpty || isEmpty) {
      return false;
    }

    for (final kv in otherList.entries) {
      if (!containsKey(kv.key)) {
        return false;
      }
    }
    return true;
  }

  /// Returns true if the current list contains an item matching the given name.
  bool containsItemName(String listItemName) {
    for (final kv in entries) {
      if (kv.key.itemName == listItemName) {
        return true;
      }
    }
    return false;
  }

  /// Returns true if all the item values in the current list are greater than
  /// all the item values in the passed in list. Equivalent to calling
  /// (list1 > list2) in ink.
  bool greaterThan(RuntimeInkList otherList) {
    if (isEmpty) return false;
    if (otherList.isEmpty) return true;

    // All greater
    return minItem.value > otherList.maxItem.value;
  }

  /// Returns true if the item values in the current list overlap or are all
  /// greater than the item values in the passed in list. None of the item
  /// values in the current list must fall below the item values in the passed
  /// in list. Equivalent to (list1 >= list2) in ink, or LIST_MIN(list1) >=
  /// LIST_MIN(list2) &amp;&amp; LIST_MAX(list1) >= LIST_MAX(list2).
  bool greaterThanOrEquals(RuntimeInkList otherList) {
    if (isEmpty) return false;
    if (otherList.isEmpty) return true;

    return minItem.value >= otherList.minItem.value &&
        maxItem.value >= otherList.maxItem.value;
  }

  /// Returns true if all the item values in the current list are less than all
  /// the item values in the passed in list. Equivalent to calling (list1 &lt;
  /// list2) in ink.
  bool lessThan(RuntimeInkList otherList) {
    if (otherList.isEmpty) return false;
    if (isEmpty) return true;

    return maxItem.value < otherList.minItem.value;
  }

  /// Returns true if the item values in the current list overlap or are all
  /// less than the item values in the passed in list. None of the item values
  /// in the current list must go above the item values in the passed in list.
  /// Equivalent to (list1 &lt;= list2) in ink, or LIST_MAX(list1) &lt;=
  /// LIST_MAX(list2) &amp;&amp; LIST_MIN(list1) &lt;= LIST_MIN(list2).
  bool lessThanOrEquals(RuntimeInkList otherList) {
    if (otherList.isEmpty) return false;
    if (isEmpty) return true;

    return maxItem.value <= otherList.maxItem.value &&
        minItem.value <= otherList.minItem.value;
  }

  RuntimeInkList maxAsList() {
    if (isNotEmpty) {
      return RuntimeInkList.fromSingleElement(maxItem);
    } else {
      return RuntimeInkList();
    }
  }

  RuntimeInkList minAsList() {
    if (isNotEmpty) {
      return RuntimeInkList.fromSingleElement(minItem);
    } else {
      return RuntimeInkList();
    }
  }

  /// Returns a sublist with the elements given the minimum and maxmimum bounds.
  /// The bounds can either be ints which are indices into the entire (sorted)
  /// list, or they can be InkLists themselves. These are intended to be
  /// single-item lists so you can specify the upper and lower bounds. If you
  /// pass in multi-item lists, it'll use the minimum and maximum items in those
  /// lists respectively.
  /// WARNING: Calling this method requires a full sort of all the elements in
  /// the list.
  RuntimeInkList listWithSubRange(Object minBound, Object maxBound) {
    if (isEmpty) return RuntimeInkList();

    final ordered = orderedItems;

    int minValue = 0;
    int maxValue = 1 << 63;

    if (minBound is int) {
      minValue = minBound;
    } else {
      if (minBound is RuntimeInkList && (minBound).isNotEmpty) {
        minValue = (minBound).minItem.value;
      }
    }

    if (maxBound is int) {
      maxValue = maxBound;
    } else {
      if (maxBound is RuntimeInkList && (maxBound).isNotEmpty) {
        maxValue = (maxBound).maxItem.value;
      }
    }

    final subList = RuntimeInkList();
    subList.setInitialOriginNames(originNames);
    for (final item in ordered) {
      if (item.value >= minValue && item.value <= maxValue) {
        subList[item.key] = item.value;
      }
    }

    return subList;
  }

  /// Returns true if the passed object is also an ink list that contains
  /// the same items as the current list, false otherwise.
  @override
  bool operator ==(Object other) {
    var otherRawList = other as RuntimeInkList;
    if (otherRawList.length != length) return false;

    for (final kv in entries) {
      if (!otherRawList.containsKey(kv.key)) {
        return false;
      }
    }

    return true;
  }

  /// Returns a string in the form "a, b, c" with the names of the items in the
  /// list, without the origin list definition names. Equivalent to writing
  /// {list} in ink.
  @override
  String toString() {
    var ordered = orderedItems;

    var sb = StringBuffer();
    for (var i = 0; i < ordered.length; i++) {
      if (i > 0) sb.write(", ");

      final item = ordered[i].key;
      sb.write(item.itemName);
    }

    return sb.toString();
  }
}
