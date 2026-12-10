import 'package:inkdart_runtime/src/misc_helpers.dart';
import 'package:inkdart_runtime/src/container.dart';
import 'package:inkdart_runtime/src/object.dart';
import 'object.dart';
import 'text.dart';

class ParsedContentList extends ParsedObject {
  //----------------------------
  // INSTANCE VARIABLES

  final bool _dontFlatten = false;

  //----------------------------
  // CONSTRUCTORS

  ParsedContentList([
    List<ParsedObject>? objects,
    List<ParsedObject>? moreObjects,
  ]) : super() {
    if (objects != null) {
      addContent(objects);
    }

    if (moreObjects != null && moreObjects.isNotEmpty) {
      addContent(moreObjects);
    }
  }

  //----------------------------
  // GETTERS & SETTERS

  @override
  String get typeName => 'ContentList';

  RuntimeContainer get runtimeContainer => runtimeObject as RuntimeContainer;

  //----------------------------
  // PUBLIC METHODS

  void trimTrailingWhitespace() {
    for (var ii = content.length - 1; ii >= 0; --ii) {
      final text = castOrNull<ParsedText>(content[ii]);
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

        // Some objects (e.g. author warnings) don't generate runtime
        // objects
        container.addContentObj(contentObjRuntime);
      }
    }

    if (_dontFlatten) {
      story.dontFlattenContainer(container);
    }

    return container;
  }

  @override
  String toString() => 'ContentList(${content.join(', ')})';
}
