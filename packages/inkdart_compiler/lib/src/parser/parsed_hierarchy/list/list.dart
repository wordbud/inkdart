import 'package:inkdart_runtime/src/container.dart';
import 'package:inkdart_runtime/src/ink_list.dart';
import 'package:inkdart_runtime/src/value.dart';
import '../expression/expression.dart';
import '../identifier.dart';

class ParsedList extends ParsedExpression {
  //----------------------------
  // INSTANCE VARIABLES

  final List<ParsedIdentifier> _itemIdentifierList;

  //----------------------------
  // CONSTRUCTORS

  ParsedList(this._itemIdentifierList) : super();

  //----------------------------
  // GETTERS & SETTERS

  @override
  String get typeName => 'List';

  //----------------------------
  // PUBLIC METHODS

  @override
  void generateIntoContainer(RuntimeContainer container) {
    final runtimeRawList = RuntimeInkList();

    if (_itemIdentifierList.isNotEmpty) {
      for (final itemIdentifier in _itemIdentifierList) {
        final nameParts = itemIdentifier.name.split('.');

        String? listName;
        String listItemName;
        if (nameParts.length > 1) {
          listName = nameParts[0];
          listItemName = nameParts[1];
        } else {
          listItemName = nameParts[0];
        }

        final listItem = story.resolveListItem(listName, listItemName, this);

        if (listItem == null) {
          if (listName == null) {
            error(
              'Could not find list definition that contains item \'$itemIdentifier\'',
            );
          } else {
            error('Could not find list item $itemIdentifier');
          }
        } else {
          if (listItem.parent == null) {
            error('Could not find list definition for item $itemIdentifier');
            return;
          }
          listName ??= listItem.parent!.identifier?.name;

          final item = RuntimeInkListItem(listName, listItem.name);

          if (runtimeRawList.containsKey(item)) {
            warning('Duplicate of item \'$itemIdentifier\' in list.');
          } else {
            runtimeRawList[item] = listItem.seriesValue;
          }
        }
      }
    }

    container.addContentObj(RuntimeListValue.fromInkList(runtimeRawList));
  }
}
