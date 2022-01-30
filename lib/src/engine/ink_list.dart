import 'package:collection/collection.dart';
import 'package:equatable/equatable.dart';

import 'list_definition.dart';

/// The underlying type for a list item in ink. It stores the original list definition
/// name as well as the item name, but without the value of the item. When the value is
/// stored, it's stored in a KeyValuePair of InkListItem and int.
class InkListItem extends Equatable {
  //----------------------------
  // INSTANCE VARIABLES

  /// The name of the list where the item was originally defined.
  final String? originName;

  /// The main name of the item as defined in ink.
  final String? itemName;

  //----------------------------
  // GETTERS & SETTERS

  bool get isNull => originName == null && itemName == null;

  /// Get the full dot-separated name of the item, in the form "listDefinitionName.itemName".
  String get fullName => (originName ?? "?") + "." + itemName!;

  @override
  List<Object?> get props => [
        originName,
        itemName,
      ];

  //----------------------------
  // CONSTRUCTORS

  /// Create an item with the given original list definition name, and the name of this
  /// item.
  InkListItem(
    this.originName,
    this.itemName,
  );

  /// Create an item from a dot-separted string of the form "listDefinitionName.listItemName".
  InkListItem.fromFullName(String fullName)
      : originName = fullName.split('.')[0],
        itemName = fullName.split('.')[1];

  // can't use 'null' name from orig code bc it's dart keyword
  static InkListItem getNull() => InkListItem(null, null);

  //----------------------------
  // PUBLIC METHODS

  /// Get the full dot-separated name of the item, in the form "listDefinitionName.itemName".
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
class InkList extends DelegatingMap<InkListItem, int> {
  //----------------------------
  // INSTANCE VARIABLES

  final List<String> _originNames = [];

  // Story has to set this so that the value knows its origin,
  // necessary for certain operations (e.g. interacting with ints).
  // Only the story has access to the full set of lists, so that
  // the origin can be resolved from the originListName.
  List<ListDefinition>? origins;

  //----------------------------
  // GETTERS & SETTERS

  ListDefinition? get originOfMaxItem {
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

  /// Get the maximum item in the list, equivalent to calling LIST_MAX(list) in ink.
  MapEntry<InkListItem, int> get maxItem {
    MapEntry<InkListItem, int> max = MapEntry(InkListItem.getNull(), 0);
    for (final kv in entries) {
      if (max.key.isNull || kv.value > max.value) {
        max = kv;
      }
    }
    return max;
  }

  /// Get the minimum item in the list, equivalent to calling LIST_MIN(list) in ink.
  MapEntry<InkListItem, int> get minItem {
    MapEntry<InkListItem, int> min = MapEntry(InkListItem.getNull(), 0);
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

  //----------------------------
  // CONSTRUCTORS

  /// Create a new empty ink list.
  InkList() : super({});

  /// Create a new ink list that contains the same contents as another list.
  InkList.fromOtherList(InkList otherList,) : super(otherList) {
    _originNames.addAll(otherList.originNames);
    if (otherList.origins != null) {
      origins = List<ListDefinition>.from(otherList.origins!);
    }
  }

    /// Create a new empty ink list that's intended to hold items from a particular origin
    /// list definition. The origin Story is needed in order to be able to look up that definition.
    InkList.emptyFromSingleOrigin(String singleOriginListName, Story originStory,)
    {
        setInitialOriginName(singleOriginListName);

        ListDefinition def;
        if (originStory.listDefinitions.TryListGetDefinition (singleOriginListName, out def))
            origins = new List<ListDefinition> { def };
        else
            throw new System.Exception ("InkList origin could not be found in story when constructing new list: " + singleOriginListName);
    }

//     InkList (KeyValuePair<InkListItem, int> singleElement)
//     {
//         Add (singleElement.Key, singleElement.Value);
// }

// /// Converts a string to an ink list and returns for use in the story.
// /// <returns>InkList created from string list item</returns>
// /// <param name="itemKey">Item key.</param>
// /// <param name="originStory">Origin story.</param>
// static InkList FromString(string myListItem, Story originStory) {
//   var listValue = originStory.listDefinitions.FindSingleItemListWithName (myListItem);
//   if (listValue)
//     return new InkList (listValue.value);
//   else
//             throw new System.Exception ("Could not find the InkListItem from the string '" + myListItem + "' to create an InkList because it doesn't exist in the original list definition in ink.");
// }

  //----------------------------
  // PUBLIC METHODS

//     /// Adds the given item to the ink list. Note that the item must come from a list definition that
//     /// is already "known" to this list, so that the item's value can be looked up. By "known", we mean
//     /// that it already has items in it from that source, or it did at one point - it can't be a
//     /// completely fresh empty list, or a list that only contains items from a different list definition.
//     void AddItem (InkListItem item)
//     {
//         if (item.originName == null) {
//             AddItem (item.itemName);
//             return;
//         }

//         foreach (var origin in origins) {
//             if (origin.name == item.originName) {
//                 int intVal;
//                 if (origin.TryGetValueForItem (item, out intVal)) {
//                     this [item] = intVal;
//                     return;
//                 } else {
//                     throw new System.Exception ("Could not add the item " + item + " to this list because it doesn't exist in the original list definition in ink.");
//                 }
//             }
//         }

//         throw new System.Exception ("Failed to add item to list because the item was from a new list definition that wasn't previously known to this list. Only items from previously known lists can be used, so that the int value can be found.");
//     }

//     /// Adds the given item to the ink list, attempting to find the origin list definition that it belongs to.
//     /// The item must therefore come from a list definition that is already "known" to this list, so that the
//     /// item's value can be looked up. By "known", we mean that it already has items in it from that source, or
//     /// it did at one point - it can't be a completely fresh empty list, or a list that only contains items from
//     /// a different list definition.
//     void AddItem (string itemName)
//     {
//         ListDefinition foundListDef = null;

//         foreach (var origin in origins) {
//             if (origin.ContainsItemWithName (itemName)) {
//                 if (foundListDef != null) {
//                     throw new System.Exception ("Could not add the item " + itemName + " to this list because it could come from either " + origin.name + " or " + foundListDef.name);
//                 } else {
//                     foundListDef = origin;
//                 }
//             }
//         }

//         if (foundListDef == null)
//             throw new System.Exception ("Could not add the item " + itemName + " to this list because it isn't known to any list definitions previously associated with this list.");

//         var item = new InkListItem (foundListDef.name, itemName);
//         var itemVal = foundListDef.ValueForItem(item);
//         this [item] = itemVal;
//     }

//     /// Returns true if this ink list contains an item with the given short name
//     /// (ignoring the original list where it was defined).
//     bool ContainsItemNamed (string itemName)
//     {
//         foreach (var itemWithValue in this) {
//             if (itemWithValue.Key.itemName == itemName) return true;
//         }
//         return false;
//     }

    void setInitialOriginName (String initialOriginName,)
    {
      _originNames.clear();
        _originNames.add(initialOriginName);
    }

    void setInitialOriginNames (List<String>? initialOriginNames,)
    {
            _originNames.clear();
        if (initialOriginNames != null)
     {   _originNames.addAll(initialOriginNames);}
    }

//     /// The inverse of the list, equivalent to calling LIST_INVERSE(list) in ink
//     InkList inverse {
//         get {
//             var list = new InkList ();
//             if (origins != null) {
//                 foreach (var origin in origins) {
//                     foreach (var itemAndValue in origin.items) {
//                         if (!this.ContainsKey (itemAndValue.Key))
//                             list.Add (itemAndValue.Key, itemAndValue.Value);
//                     }
//                 }

//             }
//             return list;
//         }
//     }

//     /// The list of all items from the original list definition, equivalent to calling
//     /// LIST_ALL(list) in ink.
//     InkList all {
//         get {
//             var list = new InkList ();
//             if (origins != null) {
//                 foreach (var origin in origins) {
//                     foreach (var itemAndValue in origin.items)
//                         list[itemAndValue.Key] = itemAndValue.Value;
//                 }
//             }
//             return list;
//         }
//     }

//     /// Returns a new list that is the combination of the current list and one that's
//     /// passed in. Equivalent to calling (list1 + list2) in ink.
//     InkList Union (InkList otherList)
//     {
//         var union = new InkList (this);
//         foreach (var kv in otherList) {
//             union [kv.Key] = kv.Value;
//         }
//         return union;
//     }

//     /// Returns a new list that is the intersection of the current list with another
//     /// list that's passed in - i.e. a list of the items that are shared between the
//     /// two other lists. Equivalent to calling (list1 ^ list2) in ink.
//     InkList Intersect (InkList otherList)
//     {
//         var intersection = new InkList ();
//         foreach (var kv in this) {
//             if (otherList.ContainsKey (kv.Key))
//                 intersection.Add (kv.Key, kv.Value);
//         }
//         return intersection;
//     }

//     /// Fast test for the existence of any intersection between the current list and another
//     bool HasIntersection(InkList otherList)
//     {
//         foreach (var kv in this)
//         {
//             if (otherList.ContainsKey(kv.Key))
//                 return true;
//         }
//         return false;
//     }

//     /// Returns a new list that's the same as the current one, except with the given items
//     /// removed that are in the passed in list. Equivalent to calling (list1 - list2) in ink.
//     /// <param name="listToRemove">List to remove.</param>
//     InkList Without (InkList listToRemove)
//     {
//         var result = new InkList (this);
//         foreach (var kv in listToRemove)
//             result.Remove (kv.Key);
//         return result;
//     }

//     /// Returns true if the current list contains all the items that are in the list that
//     /// is passed in. Equivalent to calling (list1 ? list2) in ink.
//     /// <param name="otherList">Other list.</param>
//     bool Contains (InkList otherList)
//     {
//         foreach (var kv in otherList) {
//             if (!this.ContainsKey (kv.Key)) return false;
//         }
//         return true;
//     }
//     /// Returns true if the current list contains an item matching the given name.
//     /// <param name="otherList">Other list.</param>
//     bool Contains(string listItemName)
//     {
//         foreach (var kv in this)
//         {
//             if (kv.Key.itemName == listItemName) return true;
//         }
//         return false;
//     }

//     /// Returns true if all the item values in the current list are greater than all the
//     /// item values in the passed in list. Equivalent to calling (list1 > list2) in ink.
//     bool GreaterThan (InkList otherList)
//     {
//         if (Count == 0) return false;
//         if (otherList.Count == 0) return true;

//         // All greater
//         return minItem.Value > otherList.maxItem.Value;
//     }

//     /// Returns true if the item values in the current list overlap or are all greater than
//     /// the item values in the passed in list. None of the item values in the current list must
//     /// fall below the item values in the passed in list. Equivalent to (list1 >= list2) in ink,
//     /// or LIST_MIN(list1) >= LIST_MIN(list2) &amp;&amp; LIST_MAX(list1) >= LIST_MAX(list2).
//     bool GreaterThanOrEquals (InkList otherList)
//     {
//         if (Count == 0) return false;
//         if (otherList.Count == 0) return true;

//         return minItem.Value >= otherList.minItem.Value
//             && maxItem.Value >= otherList.maxItem.Value;
//     }

//     /// Returns true if all the item values in the current list are less than all the
//     /// item values in the passed in list. Equivalent to calling (list1 &lt; list2) in ink.
//     bool LessThan (InkList otherList)
//     {
//         if (otherList.Count == 0) return false;
//         if (Count == 0) return true;

//         return maxItem.Value < otherList.minItem.Value;
//     }

//     /// Returns true if the item values in the current list overlap or are all less than
//     /// the item values in the passed in list. None of the item values in the current list must
//     /// go above the item values in the passed in list. Equivalent to (list1 &lt;= list2) in ink,
//     /// or LIST_MAX(list1) &lt;= LIST_MAX(list2) &amp;&amp; LIST_MIN(list1) &lt;= LIST_MIN(list2).
//     bool LessThanOrEquals (InkList otherList)
//     {
//         if (otherList.Count == 0) return false;
//         if (Count == 0) return true;

//         return maxItem.Value <= otherList.maxItem.Value
//             && minItem.Value <= otherList.minItem.Value;
//     }

//     InkList MaxAsList ()
//     {
//         if (Count > 0)
//             return new InkList (maxItem);
//         else
//             return new InkList ();
//     }

//     InkList MinAsList ()
//     {
//         if (Count > 0)
//             return new InkList (minItem);
//         else
//             return new InkList ();
//     }

//     /// Returns a sublist with the elements given the minimum and maxmimum bounds.
//     /// The bounds can either be ints which are indices into the entire (sorted) list,
//     /// or they can be InkLists themselves. These are intended to be single-item lists so
//     /// you can specify the upper and lower bounds. If you pass in multi-item lists, it'll
//     /// use the minimum and maximum items in those lists respectively.
//     /// WARNING: Calling this method requires a full sort of all the elements in the list.
//     InkList ListWithSubRange(object minBound, object maxBound)
//     {
//         if (this.Count == 0) return new InkList();

//         var ordered = orderedItems;

//         int minValue = 0;
//         int maxValue = int.MaxValue;

//         if (minBound is int)
//         {
//             minValue = (int)minBound;
//         }

//         else
//         {
//             if( minBound is InkList && ((InkList)minBound).Count > 0 )
//                 minValue = ((InkList)minBound).minItem.Value;
//         }

//         if (maxBound is int)
//             maxValue = (int)maxBound;
//         else
//         {
//             if (minBound is InkList && ((InkList)minBound).Count > 0)
//                 maxValue = ((InkList)maxBound).maxItem.Value;
//         }

//         var subList = new InkList();
//         subList.SetInitialOriginNames(originNames);
//         foreach(var item in ordered) {
//             if( item.Value >= minValue && item.Value <= maxValue ) {
//                 subList.Add(item.Key, item.Value);
//             }
//         }

//         return subList;
//     }

//     /// Returns true if the passed object is also an ink list that contains
//     /// the same items as the current list, false otherwise.
//     override bool Equals (object other)
//     {
//         var otherRawList = other as InkList;
//         if (otherRawList == null) return false;
//         if (otherRawList.Count != Count) return false;

//         foreach (var kv in this) {
//             if (!otherRawList.ContainsKey (kv.Key))
//                 return false;
//         }

//         return true;
//     }

//     /// Return the hashcode for this object, used for comparisons and inserting into dictionaries.
//     override int GetHashCode ()
//     {
//         int ownHash = 0;
//         foreach (var kv in this)
//             ownHash += kv.Key.GetHashCode ();
//         return ownHash;
//     }

//     List<KeyValuePair<InkListItem, int>> orderedItems {
//         get {
//             var ordered = new List<KeyValuePair<InkListItem, int>>();
//             ordered.AddRange(this);
//             ordered.Sort((x, y) => {
//                 // Ensure consistent ordering of mixed lists.
//                 if( x.Value == y.Value ) {
//                     return x.Key.originName.CompareTo(y.Key.originName);
//                 } else {
//                     return x.Value.CompareTo(y.Value);
//                 }
//             });
//             return ordered;
//         }
//     }

//     /// Returns a string in the form "a, b, c" with the names of the items in the list, without
//     /// the origin list definition names. Equivalent to writing {list} in ink.
//     override string ToString ()
//     {
//         var ordered = orderedItems;

//         var sb = new StringBuilder ();
//         for (int i = 0; i < ordered.Count; i++) {
//             if (i > 0)
//                 sb.Append (", ");

//             var item = ordered [i].Key;
//             sb.Append (item.itemName);
//         }

//         return sb.ToString ();
//     }
}
