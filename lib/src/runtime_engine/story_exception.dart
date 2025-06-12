class StoryException implements Exception {
  final String message;

  StoryException(this.message);

  @override
  String toString() => message;
}
