/// Exception that represents an error when running a Story at runtime.
/// An exception being thrown of this type is typically when there's
/// a bug in your ink, rather than in the ink engine itself!
class RuntimeStoryException implements Exception {
  /// Human-readable description of the runtime error.
  final String message;

  /// When `true`, this error logically belongs at the end of the
  /// originating source span rather than its start — affects which
  /// line number is reported in [RuntimeStory.currentErrors].
  bool useEndLineNumber = false;

  /// Creates a runtime exception with an optional [message].
  RuntimeStoryException([this.message = ""]);

  @override
  String toString() => "StoryException: $message";
}
