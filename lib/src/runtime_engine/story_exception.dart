/// Exception that represents an error when running a Story at runtime.
/// An exception being thrown of this type is typically when there's
/// a bug in your ink, rather than in the ink engine itself!
class RuntimeStoryException implements Exception {
  final String message;
  bool useEndLineNumber = false;

  RuntimeStoryException([this.message = ""]);

  @override
  String toString() => "StoryException: $message";
}
