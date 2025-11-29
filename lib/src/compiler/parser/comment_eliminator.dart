import 'character_set.dart';
import 'string_parser/string_parser.dart';

/// Pre-pass before main ink parser runs. It actually performs two main tasks:
///  - comment elimination to simplify the parse rules in the main parser
///  - Conversion of Windows line endings (\r\n) to the simpler Unix style (\n), so
///    we don't have to worry about them later.
class CompilerCommentEliminator extends CompilerStringParser {
  final CompilerCharacterSet _commentOrNewlineStartCharacter =
      CompilerCharacterSet("/\r\n");
  final CompilerCharacterSet _newlineCharacters = CompilerCharacterSet("\n\r");

  CompilerCommentEliminator(super.str);

  String process() {
    // Make both comments and non-comments optional to handle trivial empty file case (or *only* comments)
    final stringList = interleave<String>(
      optional(commentsAndNewlines),
      optional(mainInk),
    );

    return stringList.join("");
  }

  String? mainInk() =>
      parseUntil(commentsAndNewlines, _commentOrNewlineStartCharacter, null);

  String? commentsAndNewlines() {
    final newLines = interleave<String>(
      optional(parseNewline),
      optional(parseSingleComment),
    );

    return newLines.join("");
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

    if (!endOfInput) {
      parseString("*/");
    }

    // Count the number of lines that were inside the block, and replicate them as newlines
    // so that the line indexing still works from the original source
    return "\n" * (lineIndex - startLineIndex);
  }

  @override
  String preProcessInputString(String str) {
    return str;
  }
}
