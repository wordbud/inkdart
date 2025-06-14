extension StringExt on String {
  /// Joins a list of objects into a string using this string as the separator.
  /// Similar to the C# implementation in Ink's StringJoinExtension.
  static String join<T>(String separator, List<T> objects) {
    //TODO: is this needed?
    final buffer = StringBuffer();
    var isFirst = true;

    for (final obj in objects) {
      if (!isFirst) {
        buffer.write(separator);
      }
      buffer.write(obj.toString());
      isFirst = false;
    }

    return buffer.toString();
  }
}
