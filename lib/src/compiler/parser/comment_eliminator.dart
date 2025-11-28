import 'character_set.dart';
import 'string_parser/string_parser.dart';

/// Pre-pass before main ink parser runs. It actually performs two main tasks:
///  - comment elimination to simplify the parse rules in the main parser
///  - Conversion of Windows line endings (\r\n) to the simpler Unix style (\n), so
///    we don't have to worry about them later.
class CommentEliminator extends StringParser {
  final CharacterSet _commentOrNewlineStartCharacter = CharacterSet("/\r\n");
  final CharacterSet _commentBlockEndCharacter = CharacterSet("*");
  final CharacterSet _newlineCharacters = CharacterSet("\n\r");

  CommentEliminator(String str) : super(str);

  String process() {
    // Make both comments and non-comments optional to handle trivial empty file case (or *only* comments)
    final stringList = interleave<String>(
      optional(commentsAndNewlines),
      optional(mainInk),
    );

    if (stringList != null) {
      return stringList.join("");
    } else {
      return "";
    }
  }

  String? mainInk() =>
      parseUntil(commentsAndNewlines, _commentOrNewlineStartCharacter, null);

  String? commentsAndNewlines() {
    final newLines = interleave<String>(
      optional(parseNewline),
      optional(parseSingleComment),
    );

    if (newLines != null) {
      return newLines.join("");
    }

    return null;
  }

  // Valid comments always return either an empty string or pure newlines,
  // which we want to keep so that line numbers stay the same
  String? parseSingleComment() => oneOf([endOfLineComment, blockComment]);

  String? endOfLineComment() {
    if (parseString("//") == null) {
      return null;
    }

    parseUntilCharactersFromCharSet(_newlineCharacters);

    return "";
  }

  String? blockComment() {
    if (parseString("/*") == null) {
      return null;
    }

    final startLineIndex = lineIndex;
    final commentResult = parseUntil(
      string("*/"),
      _commentBlockEndCharacter,
      null,
    );

    if (!endOfInput) {
      parseString("*/");
    }

    // Count the number of lines that were inside the block, and replicate them as newlines
    // so that the line indexing still works from the original source
    if (commentResult != null) {
      return "\n" * (lineIndex - startLineIndex);
    }

    // No comment at all
    return null;
  }

  @override
  String preProcessInputString(String str) {
    return str;
  }
}
