import 'path.dart';
import 'thread.dart';

/// A generated Choice from the story.
/// A single ChoicePoint in the Story could potentially generate
/// different Choices dynamically dependent on state, so they're
/// separated.
class Choice {
  /// The main text to presented to the player for this Choice.
  String? text;

  /// The target path that the Story should be diverted to if
  /// this Choice is chosen.
  String get pathStringOnChoice => targetPath.toString();
  set pathStringOnChoice(String value) {
    targetPath = Path.fromString(value);
  }

  /// Get the path to the original choice point - where was this choice defined in the story?
  /// A dot separated path into the story data.
  String? sourcePath;

  /// The original index into currentChoices list on the Story when
  /// this Choice was generated, for convenience.
  int? index;

  Path? targetPath;

  Thread? threadAtGeneration;
  int? originalThreadIndex;

  bool isInvisibleDefault = false;

  List<String>? tags;

  Choice();

  Choice clone() {
    final copy = Choice();
    copy.text = text;
    copy.sourcePath = sourcePath;
    copy.index = index;
    copy.targetPath = targetPath;
    copy.originalThreadIndex = originalThreadIndex;
    copy.isInvisibleDefault = isInvisibleDefault;
    if (threadAtGeneration != null) {
      copy.threadAtGeneration = threadAtGeneration!.copy();
    }
    return copy;
  }
}
