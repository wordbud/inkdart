import '../../../../runtime_engine/container.dart';
import '../../../../runtime_engine/object.dart' as runtime;
import '../../../../misc_helpers.dart';
import 'object.dart';
import 'text.dart';

class ContentList extends ParsedObject {
  bool dontFlatten = false;

  RuntimeContainer get runtimeContainer =>
      runtimeObject as RuntimeContainer;

  ContentList([List<ParsedObject>? objects, ...List<ParsedObject> moreObjects])
      : super() {
    if (objects != null) {
      addContent(objects);
    }

    if (moreObjects.isNotEmpty) {
      addContent(moreObjects);
    }
  }

  @override
  String get typeName => 'ContentList';

  void trimTrailingWhitespace() {
    for (var ii = content.length - 1; ii >= 0; --ii) {
      final text = castOrNull<Text>(content[ii]);
      if (text == null) {
        break;
      }

      text.text = text.text.replaceAll(RegExp(r'[ \t]'), '');
      if (text.text.isEmpty) {
        content.removeAt(ii);
      } else {
        break;
      }
    }
  }

  @override
  RuntimeObject? generateRuntimeObject() {
    final container = RuntimeContainer();
    if (content.isNotEmpty) {
      for (final obj in content) {
        final contentObjRuntime = obj.runtimeObject;

        // Some objects (e.g. author warnings) don't generate runtime objects
        if (contentObjRuntime != null) {
          container.addContent(contentObjRuntime);
        }
      }
    }

    if (dontFlatten) {
      story.dontFlattenContainer(container);
    }

    return container;
  }

  @override
  String toString() => 'ContentList(${content.join(', ')})';
}

