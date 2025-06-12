import 'package:inkdart/src/engine/container.dart';
import 'package:inkdart/src/engine/path.dart';
import 'package:inkdart/src/engine/object.dart';

class Pointer {
  Container? container;
  int index;

  Pointer({this.container, this.index = -1});

  static Pointer startOf(Container container) {
    return Pointer(container: container, index: 0);
  }

  static Pointer get null_ => Pointer();

  bool get isNull => container == null;

  Path? get path {
    if (isNull) return null;

    if (index >= 0) {
      return container!.path.pathByAppendingComponent(PathComponent(index));
    } else {
      return container!.path;
    }
  }

  Object? resolve() {
    if (index < 0) return container;
    if (container == null) return null;
    if (container!.content.isEmpty) return container;
    if (index >= container!.content.length) return null;
    return container!.content[index];
  }

  @override
  String toString() {
    if (container == null) return "Ink Pointer (null)";
    return "Ink Pointer -> ${container!.path} -- index $index";
  }
}
