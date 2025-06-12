import 'package:inkdart/src/runtime_engine/value.dart';

class InkList {
  final Map<InkListItem, int> _items = {};
  List<String>? _originNames;

  void setInitialOriginNames(List<String> names) {
    _originNames = names;
  }

  void add(InkListItem item, int value) {
    _items[item] = value;
  }

  bool get isEmpty => _items.isEmpty;

  List<String> get originNames => _originNames ?? [];

  Map<InkListItem, int> get items => _items;
}

class InkListItem {
  final String? originName;
  final String itemName;

  InkListItem(String fullName)
    : originName = fullName.contains('.') ? fullName.split('.')[0] : null,
      itemName = fullName.contains('.') ? fullName.split('.')[1] : fullName;
}

class ListValue extends Value {
  ListValue(InkList value) : super(value);

  InkList get value => super.value as InkList;
}
