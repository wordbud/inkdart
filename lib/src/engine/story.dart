import 'path.dart';
import 'pointer.dart';
import 'container.dart';
import 'list_definitions.dart';
import 'search_result.dart';

class Story {
  Container rootContentContainer;
  final ListDefinitions listDefinitions;

  Story(this.rootContentContainer, this.listDefinitions);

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
      p.container = result.obj as Container?;
      p.index = path.components.last.index!;
    } else {
      result = rootContentContainer.contentAtPath(path);
      p.container = result.obj as Container?;
      p.index = -1;
    }

    if (result.obj == null ||
        (result.obj == rootContentContainer && pathLengthToUse > 0)) {
      throw Exception(
        "Failed to find content at path '${path.toString()}', and no approximation of it was possible.",
      );
    } else if (result.approximate) {
      print(
        "Warning: Failed to find content at path '${path.toString()}', so it was approximated to: '${(result.obj as Container).path}'.",
      );
    }

    return p;
  }
}
