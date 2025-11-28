import 'call_stack.dart';
import 'object.dart';
import 'path.dart';

/// A generated Choice from the story.
/// A single ChoicePoint in the Story could potentially generate
/// different Choices dynamically dependent on state, so they're
/// separated.
class RuntimeChoice extends RuntimeObject {
  //----------------------------
  // INSTANCE VARIABLES

  /// The main text to presented to the player for this Choice.
  String? text;

  /// Get the path to the original choice point - where was this choice defined
  /// in the story?
  /// A dot separated path into the story data.
  String? sourcePath;

  /// The original index into currentChoices list on the Story when
  /// this Choice was generated, for convenience.
  int? index;

  RuntimePath? targetPath;

  RuntimeCallStackThread? threadAtGeneration;
  int? originalThreadIndex;

  bool isInvisibleDefault = false;

  List<String>? tags;

  //----------------------------
  // GETTERS & SETTERS

  /// The target path that the Story should be diverted to if
  /// this Choice is chosen.
  String get pathStringOnChoice => targetPath.toString();
  set pathStringOnChoice(String value) {
    targetPath = RuntimePath.fromComponentsString(value);
  }

  //----------------------------
  // PUBLIC METHODS

  RuntimeChoice clone() {
    final copy = RuntimeChoice();
    copy.text = text;
    copy.sourcePath = sourcePath;
    copy.index = index;
    copy.targetPath = targetPath;
    copy.originalThreadIndex = originalThreadIndex;
    copy.isInvisibleDefault = isInvisibleDefault;
    // TODO: in the C# and typescript implementations, the tags are not
    //  copied at all...is this an oversight in the original implementation, or
    //  is it a deliberate decision and it's in fact wrong here?
    copy.tags = tags != null ? List<String>.from(tags!) : null;

    if (threadAtGeneration != null) {
      copy.threadAtGeneration = threadAtGeneration!.copy();
    }
    return copy;
  }
}
