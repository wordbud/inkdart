import 'path.dart';
import 'pointer.dart';
import 'container.dart';

class Story {
  Container rootContentContainer;

  Story(this.rootContentContainer);

  SearchResult contentAtPath(Path path) {
    return rootContentContainer.contentAtPath(path);
  }

  Pointer pointerAtPath(Path path) {
    if (path.components.isEmpty) {
      return Pointer.null_;
    }

    var p = Pointer();

    var pathLengthToUse = path.components.length;

    SearchResult result;
    if (path.components.last.isIndex) {
      pathLengthToUse = path.components.length - 1;
      result = rootContentContainer.contentAtPath(
        path,
        partialPathLength: pathLengthToUse,
      );
      p.container = result.container;
      p.index = path.components.last.index!;
    } else {
      result = rootContentContainer.contentAtPath(path);
      p.container = result.container;
      p.index = -1;
    }

    if (result.obj == null ||
        (result.obj == rootContentContainer && pathLengthToUse > 0)) {
      throw Exception(
        "Failed to find content at path '${path.toString()}', and no approximation of it was possible.",
      );
    } else if (result.approximate) {
      print(
        "Warning: Failed to find content at path '${path.toString()}', so it was approximated to: '${result.obj.path}'.",
      );
    }

    return p;
  }
}
