import 'character_set.dart';
import 'string_parser/string_parser.dart';

/// Pre-pass before main ink parser runs. It actually performs two main
/// tasks:
///  - comment elimination to simplify the parse rules in the main parser
///  - Conversion of Windows line endings (\r\n) to the simpler Unix style
///    (\n), so we don't have to worry about them later.
class CompilerCommentEliminator extends CompilerStringParser {
  //----------------------------
  // INSTANCE VARIABLES

  final CompilerCharacterSet _commentOrNewlineStartCharacter =
      CompilerCharacterSet("/\r\n");
  final CompilerCharacterSet _commentBlockEndCharacter = CompilerCharacterSet(
    "*",
  );
  final CompilerCharacterSet _newlineCharacters = CompilerCharacterSet("\n\r");

  //----------------------------
  // CONSTRUCTORS

  CompilerCommentEliminator(super.str);

  //----------------------------
  // PUBLIC METHODS

  String process() {
    // Make both comments and non-comments optional to handle trivial empty
    // file case (or *only* comments)
    final stringList = interleave<String>(
      optional(_commentsAndNewlines),
      optional(_mainInk),
    );

    return stringList?.join("") ?? "";
  }

  @override
  String preProcessInputString(String str) {
    return str;
  }

  //----------------------------
  // PRIVATE METHODS

  String? _mainInk() =>
      parseUntil(_commentsAndNewlines, _commentOrNewlineStartCharacter, null);

  String? _commentsAndNewlines() {
    final newLines = interleave<String>(
      optional(parseNewline),
      optional(_parseSingleComment),
    );

    return newLines?.join("");
  }

  // Valid comments always return either an empty string or pure newlines,
  // which we want to keep so that line numbers stay the same
  String? _parseSingleComment() => oneOf([_endOfLineComment, _blockComment]);

  String? _endOfLineComment() {
    if (parseString("//") == null) {
      return null;
    }

    parseUntilCharactersFromCharSet(_newlineCharacters);

    return "";
  }

  String? _blockComment() {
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

    // Count the number of lines that were inside the block, and replicate
    // them as newlines so that the line indexing still works from the
    // original source
    if (commentResult != null) {
      return "\n" * (lineIndex - startLineIndex);
    }

    // No comment at all
    return null;
  }
}
