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

  /// The compiled path that the story will divert to if this choice
  /// is picked via [RuntimeStory.chooseChoiceIndex].
  RuntimePath? targetPath;

  /// Snapshot of the thread/callstack state at the moment this choice
  /// was generated. Restored when the choice is taken so the story
  /// resumes in the correct context.
  RuntimeCallStackThread? threadAtGeneration;

  /// Index of the thread in which this choice originated. Used
  /// internally to disambiguate choices forked from different threads.
  int? originalThreadIndex;

  /// `true` if this is a fallback / default invisible choice — one
  /// the engine takes automatically when no visible choices remain.
  /// Invisible choices are filtered out of
  /// [RuntimeStory.currentChoices].
  bool isInvisibleDefault = false;

  /// Hashtags attached to this choice in the Ink source, or `null` if
  /// the choice had none.
  List<String>? tags;

  //----------------------------
  // GETTERS & SETTERS

  /// The target path that the Story should be diverted to if
  /// this Choice is chosen.
  String get pathStringOnChoice => targetPath.toString();

  /// Sets [targetPath] from a dot-separated path string.
  set pathStringOnChoice(String value) {
    targetPath = RuntimePath.fromComponentsString(value);
  }

  //----------------------------
  // PUBLIC METHODS

  /// Returns a deep-enough copy of this choice that can be safely
  /// stored without aliasing the engine's mutable state. The
  /// `threadAtGeneration` is cloned; `tags` is duplicated when present.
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
