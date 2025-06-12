/// Exception that represents an error when running a Story at runtime.
/// An exception being thrown of this type is typically when there's
/// a bug in your ink, rather than in the ink engine itself!
class StoryException implements Exception {
  bool useEndLineNumber = false;

  /// Constructs a default instance of a StoryException without a message.
  StoryException();

  /// Constructs an instance of a StoryException with a message.
  /// [message] The error message.
  StoryException.withMessage(String message) : super();
}
