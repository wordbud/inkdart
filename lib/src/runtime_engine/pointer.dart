import 'container.dart';
import 'object.dart';
import 'path.dart';

/// Internal structure used to point to a particular / current point in the
/// story. Where Path is a set of components that make content fully
/// addressable, this is a reference to the current container, and the index of
/// the current piece of content within that container. This scheme makes it as
/// fast and efficient as possible to increment the pointer (move the story
/// forwards) in a way that's as native to the internal engine as possible.
class Pointer {
  //----------------------------
  // INSTANCE VARIABLES

  Container? container;
  int index;

  //----------------------------
  // GETTERS & SETTERS

  bool get isNull => container == null;

  Path? get path {
    if (isNull) return null;

    if (index >= 0) {
      return container!.path.pathByAppendingComponent(
        PathComponent.fromIndex(index),
      );
    } else {
      return container!.path;
    }
  }

  //----------------------------
  // CONSTRUCTORS

  Pointer(this.container, this.index);

  //----------------------------
  // PUBLIC METHODS

  RuntimeObject? resolve() {
    if (index < 0) return container;
    if (container == null) return null;
    if (container!.content.isEmpty) return container;
    if (index >= container!.content.length) return null;
    return container!.content[index];
  }

  @override
  String toString() {
    if (container == null) {
      return "Ink Pointer (null)";
    }

    return "Ink Pointer -> ${container!.path.toString()} -- index $index";
  }

  //----------------------------
  // STATIC METHODS

  static Pointer startOf(Container container) {
    return Pointer(container, 0);
  }

  static final Pointer nullPointer = Pointer(null, -1);
}
