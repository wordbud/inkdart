import 'object.dart';

/// New version of tags is dynamic - it constructs the tags
/// at runtime based on BeginTag and EndTag control commands.
/// Plain text that's in the output stream is turned into tags
/// when you do story.currentTags.
/// The only place this is used is when flattening tags down
/// to string in advance, during dynamic string generation if
/// there's a tag embedded in it.
/// See how RuntimeControlCommandType.endString
/// is implemented in story.dart for more details + comment
class RuntimeTag extends RuntimeObject {
  final String text;

  RuntimeTag(this.text);

  @override
  String toString() {
    return '# $text';
  }
}
