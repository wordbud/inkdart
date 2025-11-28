import '../../../../runtime_engine/container.dart';
import '../../../../runtime_engine/ink_list.dart';
import '../../../../runtime_engine/value.dart';
import '../expression/expression.dart';
import '../identifier.dart';
import 'list_element_definition.dart';

class List extends Expression {
  final List<Identifier> itemIdentifierList;

  List(this.itemIdentifierList) : super();

  @override
  String get typeName => 'List';

  @override
  void generateIntoContainer(RuntimeContainer container) {
    final runtimeRawList = RuntimeInkList();

    if (itemIdentifierList.isNotEmpty) {
      for (final itemIdentifier in itemIdentifierList) {
        final nameParts = itemIdentifier.name?.split('.') ?? [];

        String? listName;
        String listItemName;
        if (nameParts.length > 1) {
          listName = nameParts[0];
          listItemName = nameParts[1];
        } else {
          listItemName = nameParts[0];
        }

        final listItem = story.resolveListItem(
          listName,
          listItemName,
          this,
        ) as ListElementDefinition?;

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
            error(
              'Could not find list definition for item $itemIdentifier',
            );
            return;
          }
          if (listName == null) {
            listName = listItem.parent!.identifier?.name;
          }

          final item = RuntimeInkListItem(listName, listItem.name);

          if (runtimeRawList.has(item.serialized())) {
            warning('Duplicate of item \'$itemIdentifier\' in list.');
          } else {
            runtimeRawList.add(item, listItem.seriesValue);
          }
        }
      }
    }

    container.addContent(RuntimeListValue.fromInkList(runtimeRawList));
  }
}

