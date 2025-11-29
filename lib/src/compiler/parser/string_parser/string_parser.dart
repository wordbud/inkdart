import '../character_set.dart';
import '../parsed_hierarchy/object.dart';
import 'string_parser_state.dart';
import 'string_parser_element.dart';

// Special object to represent parse success (replaces TypeScript Symbol)
class _ParseSuccess {
  const _ParseSuccess();
}

const _parseSuccess = _ParseSuccess();

typedef CompilerParseRule = dynamic Function();
typedef CompilerParseRuleReturn = dynamic;

class CompilerStringParser {
  CompilerParseRule? parseRule;

  static const parseSuccess = _parseSuccess;
  static final numbersCharacterSet = CompilerCharacterSet('0123456789');

  final List<String> _chars;

  void Function(String message, int index, [int? lineIndex, bool? isWarning])?
  errorHandler;
  late final CompilerStringParserState state;
  bool hadError = false;

  late final String inputString;

  CompilerStringParser(String str) : _chars = [] {
    final strPreProc = preProcessInputString(str);
    state = CompilerStringParserState();

    if (str.isNotEmpty) {
      _chars.addAll(strPreProc.split(''));
    }

    inputString = strPreProc;
  }

  String get currentCharacter {
    if (index >= 0 && remainingLength > 0) {
      return _chars[index];
    }

    return '0';
  }

  // Don't do anything by default, but provide ability for subclasses
  // to manipulate the string before it's used as input (converted to a char array)
  String preProcessInputString(String str) {
    return str;
  }

  //--------------------------------
  // Parse state
  //--------------------------------

  int beginRule() => state.push();

  CompilerParseRuleReturn failRule(int expectedRuleId) {
    state.pop(expectedRuleId);
    return null;
  }

  void cancelRule(int expectedRuleId) {
    state.pop(expectedRuleId);
  }

  CompilerParseRuleReturn succeedRule(
    int expectedRuleId, [
    CompilerParseRuleReturn? result,
  ]) {
    // Get state at point where this rule stared evaluating
    final stateAtSucceedRule = state.peek(expectedRuleId);
    final stateAtBeginRule = state.peekPenultimate();

    // Allow subclass to receive callback
    if (ruleDidSucceed != null) {
      ruleDidSucceed!(result, stateAtBeginRule, stateAtSucceedRule);
    }

    // Flatten state stack so that we maintain the same values,
    // but remove one level in the stack.
    state.squash();

    var finalResult = result;
    finalResult ??= parseSuccess;

    return finalResult;
  }

  void Function(
    CompilerParseRuleReturn? result,
    CompilerStringParserElement? startState,
    CompilerStringParserElement endState,
  )?
  ruleDidSucceed;

  CompilerParseRuleReturn expect(
    CompilerParseRule rule, [
    String? message,
    CompilerParseRule? recoveryRule,
  ]) {
    var result = parseObject(rule);
    if (result == null) {
      message ??= rule.toString();

      String butSaw;
      final lineRemainder = lineRemainderMethod();
      if (lineRemainder == null || lineRemainder.isEmpty) {
        butSaw = 'end of line';
      } else {
        butSaw = "'$lineRemainder'";
      }

      error('Expected $message but saw $butSaw');

      if (recoveryRule != null) {
        result = recoveryRule();
      }
    }

    return result;
  }

  void error(String message, [bool isWarning = false]) {
    errorOnLine(message, lineIndex + 1, isWarning);
  }

  void errorWithParsedObject(
    String message,
    ParsedObject result, [
    bool isWarning = false,
  ]) {
    errorOnLine(
      message,
      result.debugMetadata?.startLineNumber ?? -1,
      isWarning,
    );
  }

  void errorOnLine(String message, int lineNumber, bool isWarning) {
    if (!state.errorReportedAlreadyInScope) {
      final errorType = isWarning ? 'Warning' : 'Error';

      if (errorHandler == null) {
        throw Exception('$errorType on line $lineNumber: $message');
      } else {
        errorHandler!(message, index, lineNumber - 1, isWarning);
      }

      state.noteErrorReported();
    }

    if (!isWarning) {
      hadError = true;
    }
  }

  void warning(String message) => error(message, true);

  bool get endOfInput => index >= _chars.length;

  String get remainingString {
    return _chars.sublist(index, index + remainingLength).join('');
  }

  String? lineRemainderMethod() =>
      peek(() => parseUntilCharactersFromString('\n\r')) as String?;

  int get remainingLength => _chars.length - index;

  int get lineIndex => state.lineIndex;

  set lineIndex(int value) {
    state.lineIndex = value;
  }

  set characterInLineIndex(int value) {
    state.characterInLineIndex = value;
  }

  int get characterInLineIndex => state.characterInLineIndex;

  int get index => state.characterIndex;

  set index(int value) {
    state.characterIndex = value;
  }

  void setFlag(int flag, bool trueOrFalse) {
    if (trueOrFalse) {
      state.customFlags |= flag;
    } else {
      state.customFlags &= ~flag;
    }
  }

  bool getFlag(int flag) => (state.customFlags & flag) != 0;

  //--------------------------------
  // Structuring
  //--------------------------------

  CompilerParseRuleReturn parseObject(CompilerParseRule rule) {
    final ruleId = beginRule();
    final stackHeightBefore = state.stackHeight;
    final result = rule();

    if (stackHeightBefore != state.stackHeight) {
      throw Exception('Mismatched Begin/Fail/Succeed rules');
    }

    if (result == null) {
      return failRule(ruleId);
    }

    succeedRule(ruleId, result);

    return result;
  }

  CompilerParseRuleReturn parse(CompilerParseRule rule) {
    final ruleId = beginRule();

    final result = rule();
    if (result == null) {
      failRule(ruleId);
      return null;
    }

    succeedRule(ruleId, result);

    return result;
  }

  CompilerParseRuleReturn? oneOf(List<CompilerParseRule> array) {
    for (final rule in array) {
      final result = parseObject(rule);
      if (result != null) {
        return result;
      }
    }

    return null;
  }

  List<CompilerParseRuleReturn>? oneOrMore(CompilerParseRule rule) {
    final results = <CompilerParseRuleReturn>[];
    CompilerParseRuleReturn? result;

    do {
      result = parseObject(rule);
      if (result != null) {
        results.add(result);
      }
    } while (result != null);

    if (results.isNotEmpty) {
      return results;
    }

    return null;
  }

  CompilerParseRule optional(CompilerParseRule rule) {
    return () {
      final result = parseObject(rule);
      if (result == null) return parseSuccess;
      return result;
    };
  }

  // Return ParseSuccess instead the real result so that it gets excluded
  // from result arrays (e.g. Interleave)
  CompilerParseRule exclude(CompilerParseRule rule) {
    return () => parseObject(rule) != null ? parseSuccess : null;
  }

  // Combination of both of the above
  CompilerParseRule optionalExclude(CompilerParseRule rule) {
    return () {
      parseObject(rule);
      return parseSuccess;
    };
  }

  // Convenience method for creating more readable ParseString rules that can be combined
  // in other structuring rules (like OneOf etc)
  // e.g. OneOf(String("one"), String("two"))
  CompilerParseRule string(String str) {
    return () => parseString(str);
  }

  void tryAddResultToList<T>(
    CompilerParseRuleReturn? result,
    List<T> list, [
    bool flatten = true,
  ]) {
    if (identical(result, parseSuccess)) {
      return;
    }

    if (flatten && result is List) {
      final resultCollection = result;
      if (resultCollection.isNotEmpty) {
        for (final obj in resultCollection) {
          list.add(obj as T);
        }

        return;
      }
    }

    list.add(result as T);
  }

  List<T> interleave<T>(
    CompilerParseRule ruleA,
    CompilerParseRule ruleB, [
    CompilerParseRule? untilTerminator,
    bool flatten = true,
  ]) {
    final ruleId = beginRule();
    final results = <T>[];

    // First outer padding
    final firstA = parseObject(ruleA);
    if (firstA == null) {
      return failRule(ruleId) as List<T>;
    } else {
      tryAddResultToList(firstA, results, flatten);
    }

    CompilerParseRuleReturn? lastMainResult;
    CompilerParseRuleReturn? outerResult;
    do {
      // "until" condition hit?
      if (untilTerminator != null && peek(untilTerminator) != null) {
        break;
      }

      // Main inner
      lastMainResult = parseObject(ruleB);
      if (lastMainResult == null) {
        break;
      } else {
        tryAddResultToList(lastMainResult, results, flatten);
      }

      // Outer result (i.e. last A in ABA)
      outerResult = null;
      if (lastMainResult != null) {
        outerResult = parseObject(ruleA);

        if (outerResult == null) {
          break;
        } else {
          tryAddResultToList(outerResult, results, flatten);
        }
      }

      // Stop if there are no results, or if both are the placeholder "ParseSuccess" (i.e. Optional success rather than a true value)
    } while ((lastMainResult != null || outerResult != null) &&
        !(identical(lastMainResult, parseSuccess) &&
            identical(outerResult, parseSuccess)) &&
        remainingLength > 0);

    if (results.isEmpty) {
      return failRule(ruleId) as List<T>;
    }

    return succeedRule(ruleId, results) as List<T>;
  }

  //--------------------------------
  // Basic string parsing
  //--------------------------------

  String? parseString(String str) {
    if (str.length > remainingLength) {
      return null;
    }

    final ruleId = beginRule();

    // Optimisation from profiling:
    // Store in temporary local variables
    // since they're properties that would have to access
    // the rule stack every time otherwise.
    var i = index;
    var cli = characterInLineIndex;
    var li = lineIndex;

    var success = true;
    for (var tempIdx = 0; tempIdx < str.length; tempIdx += 1) {
      final c = str[tempIdx];

      if (_chars[i] != c) {
        success = false;
        break;
      }
      if (c == '\n') {
        li++;
        cli = -1;
      }

      i++;
      cli++;
    }

    index = i;
    characterInLineIndex = cli;
    lineIndex = li;

    if (success) {
      return succeedRule(ruleId, str) as String?;
    }

    return failRule(ruleId) as String?;
  }

  String parseSingleCharacter() {
    if (remainingLength > 0) {
      final c = _chars[index];
      if (c == '\n') {
        lineIndex += 1;
        characterInLineIndex = -1;
      }

      index += 1;
      characterInLineIndex += 1;

      return c;
    }

    return '0';
  }

  String? parseUntilCharactersFromString(String str, [int maxCount = -1]) =>
      parseCharactersFromString(str, false, maxCount);

  String? parseUntilCharactersFromCharSet(
    CompilerCharacterSet charSet, [
    int maxCount = -1,
  ]) => parseCharactersFromCharSet(charSet, false, maxCount);

  String? parseCharactersFromString(
    String str, [
    Object? maxCountOrShouldIncludeStrChars,
    int maxCount = -1,
  ]) {
    final charSet = CompilerCharacterSet(str);
    if (maxCountOrShouldIncludeStrChars is int) {
      return parseCharactersFromCharSet(
        charSet,
        true,
        maxCountOrShouldIncludeStrChars,
      );
    }

    return parseCharactersFromCharSet(
      charSet,
      maxCountOrShouldIncludeStrChars as bool? ?? true,
      maxCount,
    );
  }

  String? parseCharactersFromCharSet(
    CompilerCharacterSet charSet, [
    bool shouldIncludeChars = true,
    int maxCount = -1,
  ]) {
    if (maxCount == -1) {
      maxCount = 9007199254740991; // Number.MAX_SAFE_INTEGER
    }

    final startIndex = index;

    // Optimisation from profiling:
    // Store in temporary local variables
    // since they're properties that would have to access
    // the rule stack every time otherwise.
    var ii = index;
    var cli = characterInLineIndex;
    var li = lineIndex;
    var count = 0;
    while (ii < _chars.length &&
        charSet.set.contains(_chars[ii]) == shouldIncludeChars &&
        count < maxCount) {
      if (_chars[ii] == '\n') {
        li += 1;
        cli = -1;
      }

      ii += 1;
      cli += 1;
      count += 1;
    }

    index = ii;
    characterInLineIndex = cli;
    lineIndex = li;

    final lastCharIndex = index;
    if (lastCharIndex > startIndex) {
      return _chars.sublist(startIndex, index).join('');
    }

    return null;
  }

  CompilerParseRuleReturn? peek(CompilerParseRule rule) {
    final ruleId = beginRule();
    final result = rule();
    cancelRule(ruleId);

    return result;
  }

  String parseUntil(
    CompilerParseRule stopRule, [
    CompilerCharacterSet? pauseCharacters,
    CompilerCharacterSet? endCharacters,
  ]) {
    final ruleId = beginRule();
    final pauseAndEnd = CompilerCharacterSet();
    if (pauseCharacters != null) {
      pauseAndEnd.set.addAll(pauseCharacters.set);
    }

    if (endCharacters != null) {
      pauseAndEnd.set.addAll(endCharacters.set);
    }

    var parsedString = '';
    CompilerParseRuleReturn? ruleResultAtPause;

    // Keep attempting to parse strings up to the pause (and end) points.
    //  - At each of the pause points, attempt to parse according to the rule
    //  - When the end point is reached (or EOF), we're done
    do {
      // INK-TODO: Perhaps if no pause or end characters are passed, we should check *every* character for stopRule?
      final partialParsedString = parseUntilCharactersFromCharSet(pauseAndEnd);

      if (partialParsedString != null) {
        parsedString += partialParsedString;
      }

      // Attempt to run the parse rule at this pause point
      ruleResultAtPause = peek(stopRule);

      // Rule completed - we're done
      if (ruleResultAtPause != null) {
        break;
      } else {
        if (endOfInput) {
          break;
        }

        // Reached a pause point, but rule failed. Step past and continue parsing string
        final pauseCharacter = currentCharacter;
        if (pauseCharacters != null &&
            pauseCharacters.set.contains(pauseCharacter)) {
          parsedString += pauseCharacter;
          if (pauseCharacter == '\n') {
            lineIndex += 1;
            characterInLineIndex = -1;
          }

          index += 1;
          characterInLineIndex += 1;

          continue;
        } else {
          break;
        }
      }
    } while (true);

    if (parsedString.isNotEmpty) {
      return succeedRule(ruleId, parsedString) as String;
    }

    return failRule(ruleId) as String;
  }

  // No need to Begin/End rule since we never parse a newline, so keeping oldIndex is good enough
  int? parseInt() {
    final oldIndex = index;
    final oldCharacterInLineIndex = characterInLineIndex;
    final negative = parseString('-') != null;

    // Optional whitespace
    parseCharactersFromString(' \t');

    final parsedString = parseCharactersFromCharSet(numbersCharacterSet);
    if (parsedString == null) {
      // Roll back and fail
      index = oldIndex;
      characterInLineIndex = oldCharacterInLineIndex;

      return null;
    }

    final parsedInt = int.tryParse(parsedString);
    if (parsedInt != null) {
      return negative ? -parsedInt : parsedInt;
    }

    error(
      'Failed to read integer value: $parsedString. Perhaps it\'s out of the range of acceptable numbers ink supports? (${-9007199254740991} to ${9007199254740991})',
    );

    return null;
  }

  // No need to Begin/End rule since we never parse a newline, so keeping oldIndex is good enough
  double? parseFloat() {
    final oldIndex = index;
    final oldCharacterInLineIndex = characterInLineIndex;

    final leadingInt = parseInt();
    if (leadingInt != null) {
      if (parseString('.') != null) {
        final afterDecimalPointStr = parseCharactersFromCharSet(
          numbersCharacterSet,
        );

        return double.tryParse('$leadingInt.$afterDecimalPointStr');
      }
    }

    // Roll back and fail
    index = oldIndex;
    characterInLineIndex = oldCharacterInLineIndex;

    return null;
  }

  String? parseNewline() {
    final ruleId = beginRule();

    // Optional \r, definite \n to support Windows (\r\n) and Mac/Unix (\n)
    // 2nd May 2016: Always collapse \r\n to just \n
    parseString('\r');

    if (parseString('\n') == null) {
      return failRule(ruleId) as String?;
    }

    return succeedRule(ruleId, '\n') as String?;
  }
}
