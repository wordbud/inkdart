import 'package:inkdart_runtime/src/misc_helpers.dart';
import 'package:inkdart_runtime/src/debug_metadata.dart';
import 'package:inkdart_runtime/src/error.dart';
import 'package:inkdart_runtime/src/glue.dart';
import '../i_file_handler.dart';
import '../file_handler/default_file_handler.dart';
import 'flow_decl.dart';
import 'infix_operator.dart';
import 'parsed_hierarchy/list/list.dart';
import 'statement_level.dart';
import 'character_range.dart';
import 'character_set.dart';
import 'comment_eliminator.dart';
import 'custom_flags.dart';
import 'parsed_hierarchy/argument.dart';
import 'parsed_hierarchy/author_warning.dart';
import 'parsed_hierarchy/choice.dart';
import 'parsed_hierarchy/conditional/conditional.dart';
import 'parsed_hierarchy/conditional/conditional_single_branch.dart';
import 'parsed_hierarchy/content_list.dart';
import 'parsed_hierarchy/declaration/constant_declaration.dart';
import 'parsed_hierarchy/declaration/external_declaration.dart';
import 'parsed_hierarchy/divert/divert.dart';
import 'parsed_hierarchy/divert/divert_target.dart';
import 'parsed_hierarchy/expression/binary_expression.dart';
import 'parsed_hierarchy/expression/expression.dart';
import 'parsed_hierarchy/expression/inc_dec_expression.dart';
import 'parsed_hierarchy/expression/multiple_condition_expression.dart';
import 'parsed_hierarchy/expression/number_expression.dart';
import 'parsed_hierarchy/expression/string_expression.dart';
import 'parsed_hierarchy/expression/unary_expression.dart';
import 'parsed_hierarchy/function_call.dart';
import 'parsed_hierarchy/gather/gather.dart';
import 'parsed_hierarchy/glue.dart';
import 'parsed_hierarchy/identifier.dart';
import 'parsed_hierarchy/included_file.dart';
import 'parsed_hierarchy/knot.dart';
import 'parsed_hierarchy/list/list_definition.dart';
import 'parsed_hierarchy/list/list_element_definition.dart';
import 'parsed_hierarchy/object.dart';
import 'parsed_hierarchy/path.dart';
import 'parsed_hierarchy/return_type.dart';
import 'parsed_hierarchy/sequence/sequence.dart';
import 'parsed_hierarchy/sequence/sequence_type.dart';
import 'parsed_hierarchy/stitch.dart';
import 'parsed_hierarchy/story.dart';
import 'parsed_hierarchy/tag.dart';
import 'parsed_hierarchy/text.dart';
import 'parsed_hierarchy/tunnel_onwards.dart';
import 'parsed_hierarchy/variable/variable_assignment.dart';
import 'parsed_hierarchy/variable/variable_reference.dart';
import 'string_parser/string_parser.dart';
import 'string_parser/string_parser_element.dart';

class CompilerInkParser extends CompilerStringParser {
  //----------------------------
  // STATIC VARIABLES

  static final CompilerCharacterRange _latinBasic =
      CompilerCharacterRange.define(
        "\u0041",
        "\u007A",
        CompilerCharacterSet()..addRange("\u005B", "\u0060"),
      );

  static final CompilerCharacterRange _latinExtendedA =
      CompilerCharacterRange.define(
        "\u0100",
        "\u017F",
        // no excludes here
      );

  static final CompilerCharacterRange _latinExtendedB =
      CompilerCharacterRange.define(
        "\u0180",
        "\u024F",
        // no excludes here
      );

  static final CompilerCharacterRange _greek = CompilerCharacterRange.define(
    "\u0370",
    "\u03FF",
    CompilerCharacterSet()
      ..addRange("\u0378", "\u0385")
      ..addCharacters("\u0374\u0375\u0378\u0387\u038B\u038D\u03A2"),
  );

  static final CompilerCharacterRange _cyrillic = CompilerCharacterRange.define(
    "\u0400",
    "\u04FF",
    CompilerCharacterSet()..addRange("\u0482", "\u0489"),
  );

  static final CompilerCharacterRange _armenian = CompilerCharacterRange.define(
    "\u0530",
    "\u058F",
    CompilerCharacterSet()
      ..addCharacters("\u0530")
      ..addRange("\u0557", "\u0560")
      ..addRange("\u0588", "\u058E"),
  );

  static final CompilerCharacterRange _hebrew = CompilerCharacterRange.define(
    "\u0590",
    "\u05FF",
    CompilerCharacterSet(),
  );

  static final CompilerCharacterRange _arabic = CompilerCharacterRange.define(
    "\u0600",
    "\u06FF",
    CompilerCharacterSet(),
  );

  static final CompilerCharacterRange _korean = CompilerCharacterRange.define(
    "\uAC00",
    "\uD7AF",
    CompilerCharacterSet(),
  );

  static final CompilerCharacterRange _latin1Supplement =
      CompilerCharacterRange.define("\u0080", "\u00FF", CompilerCharacterSet());

  static final CompilerCharacterRange _cjkUnifiedIdeographs =
      CompilerCharacterRange.define("\u4E00", "\u9FFF", CompilerCharacterSet());

  /// Subset of Unicode Hiragana block, excluding sound marks.
  /// https://unicodeplus.com/block/3040
  static final CompilerCharacterRange _hiragana = CompilerCharacterRange.define(
    "\u3041",
    "\u3096",
  );

  /// Subset of Unicode Katakana block, excluding the last 3 characters.
  /// https://unicodeplus.com/block/30A0
  static final CompilerCharacterRange _katakana = CompilerCharacterRange.define(
    "\u30A0",
    "\u30FC",
  );

  /// Gets an array of CharacterRange representing all of the currently
  /// supported non-ASCII character ranges that can be used in identifier
  /// names. Returns an array of CharacterRange representing all of the
  /// currently supported non-ASCII character ranges that can be used in
  /// identifier names.
  ///
  /// (Public API so it can be used in tests)
  static List<CompilerCharacterRange> listAllCharacterRanges() => [
    _latinBasic,
    _latinExtendedA,
    _latinExtendedB,
    _arabic,
    _armenian,
    _cyrillic,
    _greek,
    _hebrew,
    _korean,
    _latin1Supplement,
    _cjkUnifiedIdeographs,
    _hiragana,
    _katakana,
  ];

  //----------------------------
  // INSTANCE VARIABLES

  final String? _filename;
  final InkErrorHandler? _externalErrorHandler;
  CompilerIFileHandler? _fileHandler;
  late CompilerInkParser _rootParser;
  List<String> _openFilenames = [];

  bool _parsingChoice = false;

  CompilerCharacterSet? _nonTextPauseCharacters;
  CompilerCharacterSet? _nonTextEndCharacters;
  CompilerCharacterSet? _notTextEndCharactersChoice;
  CompilerCharacterSet? _notTextEndCharactersString;

  final List<CompilerInfixOperator> _binaryOperators = [];
  int _maxBinaryOpLength = 0;

  CompilerCharacterSet? _identifierCharSet;

  final CompilerCharacterSet _sequenceTypeSymbols = CompilerCharacterSet(
    "!&~\$",
  );

  List<List<CompilerParseRule>> _statementRulesAtLevel = [];
  List<List<CompilerParseRule>> _statementBreakRulesAtLevel = [];

  final CompilerCharacterSet _inlineWhitespaceChars = CompilerCharacterSet(
    " \t",
  );

  //----------------------------
  // GETTERS & SETTERS

  CompilerIFileHandler get fileHandler {
    if (_fileHandler == null) {
      throw StateError("No FileHandler defined");
    }
    return _fileHandler!;
  }

  set fileHandler(CompilerIFileHandler value) {
    _fileHandler = value;
  }

  bool get parsingStringExpression =>
      getFlag(CompilerCustomFlags.parsingString.value);

  set parsingStringExpression(bool value) {
    setFlag(CompilerCustomFlags.parsingString.value, value);
  }

  bool get tagActive => getFlag(CompilerCustomFlags.tagActive.value);

  set tagActive(bool value) {
    setFlag(CompilerCustomFlags.tagActive.value, value);
  }

  CompilerCharacterSet get identifierCharSet {
    if (_identifierCharSet == null) {
      _identifierCharSet = CompilerCharacterSet()
        ..addRange("A", "Z")
        ..addRange("a", "z")
        ..addRange("0", "9")
        ..add("_");

      // Enable non-ASCII characters for story identifiers.
      _extendIdentifierCharacterRanges(_identifierCharSet!);
    }

    return _identifierCharSet!;
  }

  //----------------------------
  // CONSTRUCTORS

  CompilerInkParser(
    super.str, [
    String? filename,
    InkErrorHandler? externalErrorHandler,
    CompilerInkParser? rootParser,
    CompilerIFileHandler? fileHandler,
  ]) : _filename = filename,
       _externalErrorHandler = externalErrorHandler {
    _registerExpressionOperators();
    _generateStatementLevelRules();

    errorHandler = _onStringParserError;
    ruleDidSucceed = _ruleDidSucceed;
    ruleDidSucceed = _ruleDidSucceed;

    if (fileHandler == null) {
      _fileHandler = DefaultFileHandler();
    } else {
      _fileHandler = fileHandler;
    }

    if (rootParser == null) {
      _rootParser = this;
      _openFilenames = [];

      if (_filename != null) {
        final fullRootInkPath = this.fileHandler.resolveInkFilename(_filename);
        _openFilenames.add(fullRootInkPath);
      }
    } else {
      _rootParser = rootParser;
    }
  }

  //----------------------------
  // PUBLIC METHODS

  /// Main entry point
  /// NOTE: This method is named Parse() in upstream.
  ParsedStory parseStory() {
    final topLevelContent = _statementsAtLevel(CompilerStatementLevel.top);

    // Note we used to return null if there were any errors, but this would
    // mean that include files would return completely empty rather than
    // attempting to continue with errors. Returning an empty include files
    // meant that anything that *did* compile successfully would otherwise
    // be ignored, generating way more errors than necessary.
    return ParsedStory(topLevelContent, _rootParser != this);
  }

  @override
  String preProcessInputString(String str) {
    final commentEliminator = CompilerCommentEliminator(str);
    return commentEliminator.process();
  }

  // Helper method for error reporting
  @override
  void errorWithParsedObject(
    String message,
    ParsedObject result, [
    bool isWarning = false,
  ]) {
    result.error(message, null, isWarning);
  }

  //----------------------------
  // PRIVATE METHODS

  RuntimeDebugMetadata _createDebugMetadata(
    CompilerStringParserElement? stateAtStart,
    CompilerStringParserElement stateAtEnd,
  ) {
    final md = RuntimeDebugMetadata();
    md.startLineNumber = (stateAtStart?.lineIndex ?? 0) + 1;
    md.endLineNumber = stateAtEnd.lineIndex + 1;
    md.startCharacterNumber = (stateAtStart?.characterInLineIndex ?? 0) + 1;
    md.endCharacterNumber = stateAtEnd.characterInLineIndex + 1;
    md.fileName = _filename;

    return md;
  }

  List<CompilerParseRuleReturn>? _separatedList(
    CompilerParseRule mainRule,
    CompilerParseRule separatorRule,
  ) {
    final firstElement = parse(mainRule);
    if (firstElement == null) {
      return null;
    }

    final allElements = <CompilerParseRuleReturn>[];
    allElements.add(firstElement);

    do {
      final nextElementRuleId = beginRule();
      final sep = separatorRule();
      if (sep == null) {
        failRule(nextElementRuleId);
        break;
      }

      final nextElement = parse(mainRule);
      if (nextElement == null) {
        failRule(nextElementRuleId);
        break;
      }

      succeedRule(nextElementRuleId);
      allElements.add(nextElement);
    } while (true);

    return allElements;
  }

  void _ruleDidSucceed(
    CompilerParseRuleReturn? result,
    CompilerStringParserElement? stateAtStart,
    CompilerStringParserElement stateAtEnd,
  ) {
    // Apply DebugMetadata based on the state at the start of the rule
    // (i.e. use line number as it was at the start of the rule)
    final parsedObj = castOrNull<ParsedObject>(result);
    if (parsedObj != null) {
      parsedObj.debugMetadata = _createDebugMetadata(stateAtStart, stateAtEnd);
      return;
    }

    // A list of objects that doesn't already have metadata?
    // Use is check instead of cast<> to avoid throwing when list contains
    // non-ParsedObject items (like ParsedIdentifier)
    if (result is List<ParsedObject>) {
      for (final parsedListObj in result) {
        if (!parsedListObj.hasOwnDebugMetadata) {
          parsedListObj.debugMetadata = _createDebugMetadata(
            stateAtStart,
            stateAtEnd,
          );
        }
      }
    }

    final id = castOrNull<ParsedIdentifier>(result);
    if (id != null) {
      id.debugMetadata = _createDebugMetadata(stateAtStart, stateAtEnd);
    }
  }

  void _onStringParserError(
    String message,
    int index, [
    int? lineIndex,
    bool? isWarning,
  ]) {
    final actualLineIndex = lineIndex ?? 0;
    final actualIsWarning = isWarning ?? false;
    final warningType = actualIsWarning ? "WARNING:" : "ERROR:";
    var fullMessage = warningType;

    if (_filename != null) {
      fullMessage += " '$_filename'";
    }

    fullMessage += " line ${actualLineIndex + 1}: $message";

    if (_externalErrorHandler != null) {
      _externalErrorHandler(
        fullMessage,
        actualIsWarning ? InkErrorType.warning : InkErrorType.error,
      );
    } else {
      throw Exception(fullMessage);
    }
  }

  ParsedAuthorWarning? _authorWarning() {
    _whitespace();

    final identifier = parse(_identifierWithMetadata) as ParsedIdentifier?;
    if (identifier == null || identifier.name != "TODO") {
      return null;
    }

    _whitespace();
    parseString(":");
    _whitespace();

    final message = parseUntilCharactersFromString("\n\r");

    if (message != null) {
      return ParsedAuthorWarning(message);
    }

    return null;
  }

  void _extendIdentifierCharacterRanges(
    CompilerCharacterSet identifierCharSet,
  ) {
    final characterRanges = listAllCharacterRanges();
    for (final charRange in characterRanges) {
      identifierCharSet.addCharacters(charRange.toCharacterSet());
    }
  }

  ParsedChoice? _choice() {
    var onceOnlyChoice = true;
    var bullets = interleave<String>(optionalExclude(_whitespace), string("*"));
    if (bullets == null) {
      bullets = interleave<String>(optionalExclude(_whitespace), string("+"));
      if (bullets == null) {
        return null;
      }
      onceOnlyChoice = false;
    }

    // Optional name for the choice
    final optionalName = parse(_bracketedName) as ParsedIdentifier?;

    _whitespace();

    // Allow optional newline right after a choice name
    if (optionalName != null) _newline();

    // Optional condition for whether the choice should be shown to the player
    final conditionExpr = parse(_choiceCondition) as ParsedExpression?;

    _whitespace();

    // Ordinarily we avoid parser state variables like these, since
    // nesting would require us to store them in a stack. But since you should
    // never be able to nest choices within choice content, it's fine here.
    if (_parsingChoice) {
      throw StateError(
        "Already parsing a choice - shouldn't have nested choices",
      );
    }

    _parsingChoice = true;

    ParsedContentList? startContent;
    final startTextAndLogic = parse(_mixedTextAndLogic) as List<ParsedObject>?;
    if (startTextAndLogic != null) {
      startContent = ParsedContentList(startTextAndLogic);
    }

    ParsedContentList? optionOnlyContent;
    ParsedContentList? innerContent;

    // Check for a the weave style format:
    //   * "Hello[."]," he said.
    final hasWeaveStyleInlineBrackets = parseString("[") != null;
    if (hasWeaveStyleInlineBrackets) {
      _endTagIfNecessary(startContent);

      final optionOnlyTextAndLogic =
          parse(_mixedTextAndLogic) as List<ParsedObject>?;

      if (optionOnlyTextAndLogic != null) {
        optionOnlyContent = ParsedContentList(optionOnlyTextAndLogic);
      }

      expect(string("]"), "closing ']' for weave-style option");

      _endTagIfNecessary(optionOnlyContent);

      final innerTextAndLogic =
          parse(_mixedTextAndLogic) as List<ParsedObject>?;
      if (innerTextAndLogic != null) {
        innerContent = ParsedContentList(innerTextAndLogic);
      }
    }

    _whitespace();

    _endTagIfNecessary(innerContent ?? startContent);

    // Finally, now we know we're at the end of the main choice body, parse
    // any diverts separately.
    final diverts = parse(_multiDivert) as List<ParsedObject>?;

    _parsingChoice = false;

    _whitespace();

    // Completely empty choice without even an empty divert?
    final emptyContent =
        startContent == null &&
        innerContent == null &&
        optionOnlyContent == null;

    if (emptyContent && diverts == null) {
      warning(
        "Choice is completely empty. Interpretting as a default fallback "
        "choice. Add a divert arrow to remove this warning: * ->",
      );
    }

    if (startContent == null &&
        hasWeaveStyleInlineBrackets &&
        optionOnlyContent == null) {
      // * [] some text
      warning(
        "Blank choice - if you intended a default fallback choice, use "
        "the `* ->` syntax",
      );
    }

    innerContent ??= ParsedContentList();

    _endTagIfNecessary(innerContent);

    // Normal diverts on the end of a choice - simply add to the normal content
    if (diverts != null) {
      for (final divObj in diverts) {
        // may be TunnelOnwards
        final div = castOrNull<ParsedDivert>(divObj);

        // Empty divert serves no purpose other than to say
        // "this choice is intentionally left blank"
        // (as an invisible default choice)
        if (div != null && div.isEmpty) {
          continue;
        }

        innerContent.addContent(divObj);
      }
    }

    // Terminate main content with a newline since this is the end of the line
    // Note that this will be redundant if the diverts above definitely take
    // the flow away permanently.
    innerContent.addContent(ParsedText("\n"));

    // Ensure non-null ContentLists
    final finalStartContent = startContent ?? ParsedContentList();
    final finalOptionOnlyContent = optionOnlyContent ?? ParsedContentList();
    final finalInnerContent = innerContent;

    final choice = ParsedChoice(
      finalStartContent,
      finalOptionOnlyContent,
      finalInnerContent,
      bullets.length,
    );
    if (optionalName != null) choice.identifier = optionalName;
    choice.hasWeaveStyleInlineBrackets = hasWeaveStyleInlineBrackets;
    choice.condition = conditionExpr;
    choice.onceOnly = onceOnlyChoice;
    choice.isInvisibleDefault = emptyContent;
    return choice;
  }

  ParsedExpression? _choiceCondition() {
    final conditions = interleave<ParsedExpression>(
      _choiceSingleCondition,
      _choiceConditionsSpace,
    );

    if (conditions == null || conditions.isEmpty) {
      return null;
    }

    if (conditions.length == 1) {
      return conditions[0];
    }

    return ParsedMultipleConditionExpression(conditions);
  }

  CompilerParseRuleReturn _choiceConditionsSpace() {
    // Both optional
    // Newline includes initial end of line whitespace
    _newline();
    _whitespace();

    return CompilerStringParser.parseSuccess;
  }

  ParsedExpression? _choiceSingleCondition() {
    if (parseString("{") == null) {
      return null;
    }

    final condExpr =
        expect(_expression, "choice condition inside { }") as ParsedExpression;

    _disallowIncrement(condExpr);
    expect(string("}"), "closing '}' for choice condition");

    return condExpr;
  }

  ParsedGather? _gather() {
    final gatherDashCountObj = parse(_gatherDashes) as int?;
    if (gatherDashCountObj == null) {
      return null;
    }

    final gatherDashCount = gatherDashCountObj;

    // Optional name for the gather
    final optionalName = parse(_bracketedName) as ParsedIdentifier?;

    final gather = ParsedGather(optionalName, gatherDashCount);

    // Optional newline before gather's content begins
    _newline();

    return gather;
  }

  int? _gatherDashes() {
    _whitespace();

    var gatherDashCount = 0;
    while (_parseDashNotArrow() != null) {
      gatherDashCount += 1;
      _whitespace();
    }

    if (gatherDashCount == 0) {
      return null;
    }

    return gatherDashCount;
  }

  CompilerParseRuleReturn? _parseDashNotArrow() {
    final ruleId = beginRule();

    if (parseString("->") == null && parseSingleCharacter() == "-") {
      return succeedRule(ruleId);
    }

    return failRule(ruleId);
  }

  ParsedIdentifier? _bracketedName() {
    if (parseString("(") == null) {
      return null;
    }

    _whitespace();

    final name = parse(_identifierWithMetadata) as ParsedIdentifier?;
    if (name == null) {
      return null;
    }

    _whitespace();

    expect(string(")"), "closing ')' for bracketed name");

    return name;
  }

  /// Entry point - parses the condition expression and then calls
  /// [_innerConditionalContentWithExpression]
  ParsedConditional? _innerConditionalContent() {
    final initialQueryExpr = parse(_conditionExpression) as ParsedExpression?;
    final conditional =
        parse(() => _innerConditionalContentWithExpression(initialQueryExpr))
            as ParsedConditional?;

    if (conditional == null) {
      return null;
    }

    return conditional;
  }

  /// Worker method - processes the conditional content with the given
  /// expression (which may be null)
  ParsedConditional? _innerConditionalContentWithExpression(
    ParsedExpression? initialQueryExpression,
  ) {
    List<ParsedConditionalSingleBranch>? alternatives;
    final canBeInline = initialQueryExpression != null;
    final isInline = parse(_newline) == null;

    if (isInline && !canBeInline) {
      return null;
    }

    if (isInline) {
      // Inline innards
      alternatives = _inlineConditionalBranches();
    } else {
      // Multiline innards
      alternatives = _multilineConditionalBranches();

      if (alternatives == null) {
        // Allow single piece of content within multi-line expression, e.g.:
        // { true:
        //    Some content that isn't preceded by '-'
        // }
        final soleContent =
            _statementsAtLevel(CompilerStatementLevel.innerBlock)
                as List<ParsedObject>?;
        if (soleContent != null) {
          final soleBranch = ParsedConditionalSingleBranch(soleContent);
          alternatives = [soleBranch];

          // Also allow a final "- else:" clause
          final elseBranch =
              parse(_singleMultilineCondition)
                  as ParsedConditionalSingleBranch?;
          if (elseBranch != null) {
            if (!elseBranch.isElse) {
              errorWithParsedObject(
                "Expected an '- else:' clause here rather than an extra "
                "condition",
                elseBranch,
              );

              elseBranch.isElse = true;
            }

            alternatives.add(elseBranch);
          }
        }

        // Still null?
        if (alternatives == null) {
          return null;
        }
      } else if (alternatives.length == 1 && alternatives[0].isElse) {
        // Empty true branch - didn't get parsed, but should insert one
        // for semantic correctness,
        // and to make sure that any evaluation stack values get tidied up
        // correctly.
        final emptyTrueBranch = ParsedConditionalSingleBranch(null);
        emptyTrueBranch.isTrueBranch = true;
        alternatives.insert(0, emptyTrueBranch);
      }

      // Like a switch statement
      // { initialQueryExpression:
      //    ... match the expression
      // }
      if (initialQueryExpression != null) {
        var earlierBranchesHaveOwnExpression = false;
        for (var ii = 0; ii < alternatives.length; ++ii) {
          final branch = alternatives[ii];
          final isLast = ii == alternatives.length - 1;

          // Matching equality with initial query expression
          // We set this flag even for the "else" clause so that
          // it knows to tidy up the evaluation stack at the end

          // Match query
          if (branch.ownExpression != null) {
            branch.matchingEquality = true;
            earlierBranchesHaveOwnExpression = true;
          } else if (earlierBranchesHaveOwnExpression && isLast) {
            // Else (final branch)
            branch.matchingEquality = true;
            branch.isElse = true;
          } else {
            // Binary condition:
            // { trueOrFalse:
            //    - when true
            //    - when false
            // }
            if (!isLast && alternatives.length > 2) {
              errorWithParsedObject(
                "Only final branch can be an 'else'. Did you miss a ':'?",
                branch,
              );
            } else {
              if (ii == 0) {
                branch.isTrueBranch = true;
              } else {
                branch.isElse = true;
              }
            }
          }
        }
      } else {
        // No initial query, so just a multi-line conditional. e.g.:
        // {
        //   - x > 3:  greater than three
        //   - x == 3: equal to three
        //   - x < 3:  less than three
        // }
        for (var ii = 0; ii < alternatives.length; ++ii) {
          final alt = alternatives[ii];
          final isLast = ii == alternatives.length - 1;
          if (alt.ownExpression == null) {
            if (isLast) {
              alt.isElse = true;
            } else {
              if (alt.isElse) {
                // Do we ALSO have a valid "else" at the end? Let's report
                // the error there.
                final finalClause = alternatives[alternatives.length - 1];
                if (finalClause.isElse) {
                  errorWithParsedObject(
                    "Multiple 'else' cases. Can have a maximum of one, at "
                    "the end.",
                    finalClause,
                  );
                } else {
                  errorWithParsedObject(
                    "'else' case in conditional should always be the final "
                    "one",
                    alt,
                  );
                }
              } else {
                errorWithParsedObject(
                  "Branch doesn't have condition. Are you missing a ':'? ",
                  alt,
                );
              }
            }
          }
        }

        if (alternatives.length == 1 && alternatives[0].ownExpression == null) {
          errorWithParsedObject(
            "Condition block with no conditions",
            alternatives[0],
          );
        }
      }
    }

    // INK-TODO: Come up with water-tight error conditions... it's quite
    // a flexible system!
    // e.g.
    //   - inline conditionals must have exactly 1 or 2 alternatives
    //   - multiline expression shouldn't have mixed existence of
    //     branch-conditions?
    if (alternatives == null) {
      return null;
    }

    for (final branch in alternatives) {
      branch.isInline = isInline;
    }

    final cond = ParsedConditional(initialQueryExpression, alternatives);

    return cond;
  }

  List<ParsedConditionalSingleBranch>? _inlineConditionalBranches() {
    final listOfLists = interleave<List<ParsedObject>>(
      _mixedTextAndLogic,
      exclude(string("|")),
      null,
      false,
    );

    if (listOfLists == null || listOfLists.isEmpty) {
      return null;
    }

    final result = <ParsedConditionalSingleBranch>[];

    if (listOfLists.length > 2) {
      error(
        "Expected one or two alternatives separated by '|' in inline "
        "conditional",
      );
    } else {
      final trueBranch = ParsedConditionalSingleBranch(listOfLists[0]);
      trueBranch.isTrueBranch = true;
      result.add(trueBranch);

      if (listOfLists.length > 1) {
        final elseBranch = ParsedConditionalSingleBranch(listOfLists[1]);
        elseBranch.isElse = true;
        result.add(elseBranch);
      }
    }

    return result;
  }

  List<ParsedConditionalSingleBranch>? _multilineConditionalBranches() {
    _multilineWhitespace();

    final multipleConditions = oneOrMore(_singleMultilineCondition);
    if (multipleConditions == null) {
      return null;
    }

    _multilineWhitespace();

    return multipleConditions.cast<ParsedConditionalSingleBranch>();
  }

  ParsedConditionalSingleBranch? _singleMultilineCondition() {
    _whitespace();

    if (parseString("->") != null || parseString("-") == null) {
      return null;
    }

    _whitespace();

    ParsedExpression? expr;
    final isElse = parse(_elseExpression) != null;

    if (!isElse) {
      expr = parse(_conditionExpression) as ParsedExpression?;
    }

    var content =
        _statementsAtLevel(CompilerStatementLevel.innerBlock)
            as List<ParsedObject>?;
    if (expr == null && content == null) {
      error("expected content for the conditional branch following '-'");

      // Recover
      content = [ParsedText("")];
    }

    // Allow additional multiline whitespace, if the statements were empty
    // (valid) then their surrounding multiline whitespacce needs to be handled
    // manually.
    // e.g.
    // { x:
    //   - 1:    // intentionally left blank, but newline needs to be parsed
    //   - 2: etc
    // }
    _multilineWhitespace();

    final branch = ParsedConditionalSingleBranch(content);
    branch.ownExpression = expr;
    branch.isElse = isElse;

    return branch;
  }

  ParsedObject? _conditionExpression() {
    final expr = parse(_expression) as ParsedObject?;
    if (expr == null) {
      return null;
    }

    _disallowIncrement(expr);

    _whitespace();

    if (parseString(":") == null) {
      return null;
    }

    return expr;
  }

  CompilerParseRuleReturn? _elseExpression() {
    if (parseString("else") == null) {
      return null;
    }

    _whitespace();

    if (parseString(":") == null) {
      return null;
    }

    return CompilerStringParser.parseSuccess;
  }

  void _trimEndWhitespace(
    List<ParsedObject> mixedTextAndLogicResults,
    bool terminateWithSpace,
  ) {
    // Trim whitespace from end
    if (mixedTextAndLogicResults.isNotEmpty) {
      final lastObjIdx = mixedTextAndLogicResults.length - 1;
      final lastObj = mixedTextAndLogicResults[lastObjIdx];
      if (lastObj is ParsedText) {
        final textObj = lastObj;
        textObj.text = textObj.text.replaceAll(RegExp(r'[ \t]+$'), "");

        if (terminateWithSpace) {
          textObj.text += " ";
        } else if (textObj.text.isEmpty) {
          // No content left at all? trim the whole object
          mixedTextAndLogicResults.removeAt(lastObjIdx);

          // Recurse in case there's more whitespace
          _trimEndWhitespace(mixedTextAndLogicResults, false);
        }
      }
    }
  }

  List<ParsedObject>? _lineOfMixedTextAndLogic() {
    // Consume any whitespace at the start of the line
    // (Except for escaped whitespace)
    parse(_whitespace);

    var result = parse(_mixedTextAndLogic) as List<ParsedObject>?;

    if (result == null || result.isEmpty) {
      return null;
    }

    // Warn about accidentally writing "return" without "~"
    final firstText = castOrNull<ParsedText>(result[0]);
    if (firstText != null &&
        firstText.text.isNotEmpty &&
        firstText.text.startsWith("return")) {
      warning(
        "Do you need a '~' before 'return'? If not, perhaps use a glue: <> "
        "(since it's lowercase) or rewrite somehow?",
      );
    }

    if (result.isEmpty) {
      return null;
    }

    final lastObj = result[result.length - 1];
    if (lastObj is! ParsedDivert) {
      _trimEndWhitespace(result, false);
    }

    _endTagIfNecessary(result);

    // If the line doens't actually contain any normal text content
    // but is in fact entirely a tag, then let's not append
    // a newline, since we want the tag (or tags) to be associated
    // with the line below rather than being completely independent.
    final lineIsPureTag =
        result.isNotEmpty &&
        result[0] is ParsedTag &&
        (result[0] as ParsedTag).isStart;

    if (!lineIsPureTag) {
      result.add(ParsedText("\n"));
    }

    expect(_endOfLine, "end of line", _skipToNextLine);
    return result;
  }

  List<ParsedObject>? _mixedTextAndLogic() {
    // Check for disallowed "~" within this context
    final disallowedTilde = parseObject(_spaced(string("~")));
    if (disallowedTilde != null) {
      error(
        "You shouldn't use a '~' here - tildas are for logic that's on its own "
        "line. To do inline logic, use { curly braces } instead",
      );
    }

    // Either, or both interleaved
    var results = interleave<ParsedObject>(
      optional(_contentText),
      optional(_inlineLogicOrGlueOrStartTag),
    );

    // Terminating divert?
    // (When parsing content for the text of a choice, diverts aren't allowed.
    //  The divert on the end of the body of a choice is handled specially.)
    if (!_parsingChoice) {
      final diverts = parse(_multiDivert) as List<ParsedObject>?;
      if (diverts != null) {
        // May not have had any results at all if there's *only* a divert!
        results ??= [];

        // End previously active tag if necessary
        _endTagIfNecessary(results);

        _trimEndWhitespace(results, true);

        results.addAll(diverts);
      }
    }

    if (results == null) {
      return null;
    }

    return results;
  }

  ParsedText? _contentText() => _contentTextAllowingEscapeChar();

  ParsedText? _contentTextAllowingEscapeChar() {
    String? sb;

    do {
      final str = parse(_contentTextNoEscape) as String?;
      final gotEscapeChar = parseString("\\") != null;

      if (gotEscapeChar || str != null) {
        sb ??= "";

        if (str != null) {
          sb += str;
        }

        if (gotEscapeChar) {
          final c = parseSingleCharacter();
          sb += c;
        }
      } else {
        break;
      }
    } while (true);

    if (sb != null) {
      return ParsedText(sb);
    }

    return null;
  }

  // Content text is an unusual parse rule compared with most since it's
  // less about saying "this is is the small selection of stuff that we parse"
  // and more "we parse ANYTHING except this small selection of stuff".
  String? _contentTextNoEscape() {
    // Eat through text, pausing at the following characters, and
    // attempt to parse the nonTextRule.
    // "-": possible start of divert or start of gather
    // "<": possible start of glue
    _nonTextPauseCharacters ??= CompilerCharacterSet("-<");

    // If we hit any of these characters, we stop *immediately* without
    // bothering to even check the nonTextRule
    // "{" for start of logic
    // "|" for mid logic branch
    if (_nonTextEndCharacters == null) {
      _nonTextEndCharacters = CompilerCharacterSet("{}|\n\r\\#");
      _notTextEndCharactersChoice = CompilerCharacterSet(_nonTextEndCharacters);
      _notTextEndCharactersChoice!.addCharacters("[]");
      _notTextEndCharactersString = CompilerCharacterSet(_nonTextEndCharacters);
      _notTextEndCharactersString!.addCharacters('"');
    }

    // When the ParseUntil pauses, check these rules in case they evaluate
    // successfully
    nonTextRule() =>
        oneOf([_parseDivertArrow, _parseThreadArrow, _endOfLine, _glue]);

    CompilerCharacterSet? endChars;
    if (parsingStringExpression) {
      endChars = _notTextEndCharactersString;
    } else if (_parsingChoice) {
      endChars = _notTextEndCharactersChoice;
    } else {
      endChars = _nonTextEndCharacters;
    }

    final pureTextContent = parseUntil(
      nonTextRule,
      _nonTextPauseCharacters,
      endChars,
    );

    if (pureTextContent != null) {
      return pureTextContent;
    }

    return null;
  }

  List<ParsedObject>? _multiDivert() {
    _whitespace();

    // Try single thread first
    final threadDivert = parse(_startThread) as ParsedObject?;
    if (threadDivert != null) {
      final diverts = <ParsedObject>[];
      diverts.add(threadDivert);

      return diverts;
    }

    // Normal diverts and tunnels
    final arrowsAndDiverts = interleave<dynamic>(
      _parseDivertArrowOrTunnelOnwards,
      _divertIdentifierWithArguments,
    );

    if (arrowsAndDiverts == null) {
      return null;
    }

    final diverts = <ParsedObject>[];

    _endTagIfNecessary(diverts);

    // Possible patterns:
    //  ->                   -- explicit gather
    //  ->->                 -- tunnel onwards
    //  -> div               -- normal divert
    //  ->-> div             -- tunnel onwards, followed by override divert
    //  -> div ->            -- normal tunnel
    //  -> div ->->          -- tunnel then tunnel continue
    //  -> div -> div        -- tunnel then divert
    //  -> div -> div ->     -- tunnel then tunnel
    //  -> div -> div ->->
    //  -> div -> div ->-> div    (etc)

    // Look at the arrows and diverts
    for (var ii = 0; ii < arrowsAndDiverts.length; ++ii) {
      final isArrow = ii % 2 == 0;

      // Arrow string
      if (isArrow) {
        // Tunnel onwards
        final arrowStr = arrowsAndDiverts[ii];
        if (arrowStr is String && arrowStr == "->->") {
          final tunnelOnwardsPlacementValid =
              ii == 0 ||
              ii == arrowsAndDiverts.length - 1 ||
              ii == arrowsAndDiverts.length - 2;

          if (!tunnelOnwardsPlacementValid) {
            error(
              "Tunnel onwards '->->' must only come at the begining or the "
              "start of a divert",
            );
          }

          final tunnelOnwards = ParsedTunnelOnwards();
          if (ii < arrowsAndDiverts.length - 1) {
            final tunnelOnwardDivert = castOrNull<ParsedDivert>(
              arrowsAndDiverts[ii + 1],
            );
            tunnelOnwards.divertAfter = tunnelOnwardDivert;
          }

          diverts.add(tunnelOnwards);

          // Not allowed to do anything after a tunnel onwards.
          // If we had anything left it would be caused in the above Error for
          // the positioning of a ->->
          break;
        }
      } else {
        // Divert
        final divert = arrowsAndDiverts[ii] as ParsedDivert;
        // More to come? (further arrows) Must be tunnelling.
        if (ii < arrowsAndDiverts.length - 1) {
          divert.isTunnel = true;
        }

        diverts.add(divert);
      }
    }

    // Single -> (used for default choices)
    if (diverts.isEmpty && arrowsAndDiverts.length == 1) {
      final gatherDivert = ParsedDivert(null);
      gatherDivert.isEmpty = true;
      diverts.add(gatherDivert);

      if (!_parsingChoice) {
        error("Empty diverts (->) are only valid on choices");
      }
    }

    return diverts;
  }

  ParsedDivert? _startThread() {
    _whitespace();

    if (_parseThreadArrow() == null) {
      return null;
    }

    _whitespace();

    final divert =
        expect(
              _divertIdentifierWithArguments,
              "target for new thread",
              () => ParsedDivert(null),
            )
            as ParsedDivert;

    divert.isThread = true;

    return divert;
  }

  ParsedDivert? _divertIdentifierWithArguments() {
    _whitespace();

    final targetComponents =
        parse(_dotSeparatedDivertPathComponents) as List<ParsedIdentifier>?;

    if (targetComponents == null) {
      return null;
    }

    _whitespace();

    final optionalArguments =
        parse(_expressionFunctionCallArguments) as List<ParsedExpression>?;

    _whitespace();

    final targetPath = ParsedPath(targetComponents);

    return ParsedDivert(targetPath, optionalArguments);
  }

  ParsedDivert? _singleDivert() {
    final diverts = parse(_multiDivert) as List<ParsedObject>?;
    if (diverts == null) {
      return null;
    }

    // Ideally we'd report errors if we get the
    // wrong kind of divert, but unfortunately we
    // have to hack around the fact that sequences use
    // a very similar syntax.
    // i.e. if you have a multi-divert at the start
    // of a sequence, it initially tries to parse it
    // as a divert target (part of an expression of
    // a conditional) and gives errors. So instead
    // we just have to blindly reject it as a single
    // divert, and give a slightly less nice error
    // when you DO use a multi divert as a divert taret.

    if (diverts.length != 1) {
      return null;
    }

    final singleDivert = diverts[0];
    if (singleDivert is ParsedTunnelOnwards) {
      return null;
    }

    final divert = diverts[0] as ParsedDivert;
    if (divert.isTunnel) {
      return null;
    }

    return divert;
  }

  List<ParsedIdentifier>? _dotSeparatedDivertPathComponents() =>
      interleave<ParsedIdentifier>(
        _spaced(_identifierWithMetadata),
        exclude(string(".")),
      );

  String? _parseDivertArrowOrTunnelOnwards() {
    var numArrows = 0;
    while (parseString("->") != null) {
      numArrows += 1;
    }

    if (numArrows == 0) {
      return null;
    } else if (numArrows == 1) {
      return "->";
    } else if (numArrows == 2) {
      return "->->";
    }

    error(
      "Unexpected number of arrows in divert. Should only have '->' or '->->'",
    );

    return "->->";
  }

  String? _parseDivertArrow() => parseString("->");

  String? _parseThreadArrow() => parseString("<-");

  ParsedObject? _tempDeclarationOrAssignment() {
    _whitespace();

    final isNewDeclaration = _parseTempKeyword();

    _whitespace();

    ParsedIdentifier? varIdentifier;
    if (isNewDeclaration) {
      varIdentifier =
          expect(_identifierWithMetadata, "variable name") as ParsedIdentifier;
    } else {
      varIdentifier = parse(_identifierWithMetadata) as ParsedIdentifier?;
    }

    if (varIdentifier == null) {
      return null;
    }

    _whitespace();

    // += -=
    final isIncrement = parseString("+") != null;
    final isDecrement = parseString("-") != null;

    if (isIncrement && isDecrement) {
      error("Unexpected sequence '+-'");
    }

    if (parseString("=") == null) {
      // Definitely in an assignment expression?
      if (isNewDeclaration) {
        error("Expected '='");
      }

      return null;
    }

    final assignedExpression =
        expect(_expression, "value expression to be assigned")
            as ParsedExpression;

    if (isIncrement || isDecrement) {
      final result = ParsedIncDecExpression(
        varIdentifier,
        assignedExpression,
        isIncrement,
      );
      return result;
    }

    final result = ParsedVariableAssignment(
      variableIdentifier: varIdentifier,
      assignedExpression: assignedExpression,
      isTemporaryNewDeclaration: isNewDeclaration,
    );

    return result;
  }

  void _disallowIncrement(ParsedObject expr) {
    if (expr is ParsedIncDecExpression) {
      error(
        "Can't use increment/decrement here. It can only be used on a ~ line",
      );
    }
  }

  bool _parseTempKeyword() {
    final ruleId = beginRule();

    if (parse(_identifier) == "temp") {
      succeedRule(ruleId);
      return true;
    }

    failRule(ruleId);
    return false;
  }

  ParsedReturnType? _returnStatement() {
    _whitespace();

    final returnOrDone = parse(_identifier) as String?;
    if (returnOrDone != "return") {
      return null;
    }

    _whitespace();

    final expr = parse(_expression) as ParsedExpression?;

    final returnObj = ParsedReturnType(expr);

    return returnObj;
  }

  // Pratt Parser
  // aka "Top down operator precedence parser"
  // http://journal.stuffwithstuff.com/2011/03/19/pratt-parsers-expression-parsing-made-easy/
  // Algorithm overview:
  // The two types of precedence are handled in two different ways:
  //   ((((a . b) . c) . d) . e)			#1
  //   (a . (b . (c . (d . e))))			#2
  // Where #1 is automatically handled by successive loops within the main
  // 'while' in this function, so long as continuing operators have lower (or
  // equal) precedence (e.g. imagine some series of "*"s then "+" above.
  // ...and #2 is handled by recursion of the right hand term in the binary
  // expression parser.
  // (see link for advice on how to extend for postfix and mixfix operators)
  ParsedExpression? _expression([int minimumPrecedence = 0]) {
    _whitespace();

    // First parse a unary expression e.g. "-a" or parethensised "(1 + 2)"
    var expr = _expressionUnary();
    if (expr == null) {
      return null;
    }

    _whitespace();

    // Attempt to parse (possibly multiple) continuing infix expressions
    // (e.g. 1 + 2 + 3)
    while (true) {
      final ruleId = beginRule();

      // Operator
      final infixOp = _parseInfixOperator();
      if (infixOp != null && infixOp.precedence > minimumPrecedence) {
        // Expect right hand side of operator
        final expectationMessage = "right side of '${infixOp.type}' expression";
        final multiaryExpr =
            expect(
                  () => _expressionInfixRight(expr, infixOp),
                  expectationMessage,
                )
                as ParsedExpression?;

        if (multiaryExpr == null) {
          // Fail for operator and right-hand side of multiary expression
          failRule(ruleId);

          return null;
        }

        expr = succeedRule(ruleId, multiaryExpr) as ParsedExpression;

        continue;
      }

      failRule(ruleId);
      break;
    }

    _whitespace();

    return expr;
  }

  ParsedExpression? _expressionUnary() {
    // Divert target is a special case - it can't have any other operators
    // applied to it, and we also want to check for it first so that we don't
    // confuse "->" for subtraction.
    final divertTarget = parse(_expressionDivertTarget) as ParsedExpression?;
    if (divertTarget != null) {
      return divertTarget;
    }

    String? prefixOp = oneOf([string("-"), string("!")]) as String?;

    // Don't parse like the string rules above, in case its actually
    // a variable that simply starts with "not", e.g. "notable".
    // This rule uses the Identifier rule, which will scan as much text
    // as possible before returning.
    prefixOp ??= parse(_expressionNot) as String?;

    _whitespace();

    // - Since we allow numbers at the start of variable names, variable
    // names are checked before literals
    // - Function calls before variable names in case we see parentheses
    var expr =
        oneOf([
              _expressionList,
              _expressionParen,
              _expressionFunctionCall,
              _expressionVariableName,
              _expressionLiteral,
            ])
            as ParsedExpression?;

    // Only recurse immediately if we have one of the (usually optional) unary
    // ops
    if (expr == null && prefixOp != null) {
      expr = _expressionUnary();
    }

    if (expr == null) {
      return null;
    } else if (prefixOp != null) {
      expr = ParsedUnaryExpression.withInner(expr, prefixOp);
    }

    _whitespace();

    final postfixOp = oneOf([string("++"), string("--")]) as String?;

    if (postfixOp != null) {
      final isInc = postfixOp == "++";

      if (expr is! ParsedVariableReference) {
        error("can only increment and decrement variables, but saw '$expr'.");

        // Drop down and succeed without the increment after reporting error
      } else {
        final varRef = expr;
        expr = ParsedIncDecExpression(varRef.identifier, isInc);
      }
    }

    return expr;
  }

  String? _expressionNot() {
    final id = _identifier();
    if (id == "not") {
      return id;
    }

    return null;
  }

  ParsedExpression? _expressionLiteral() =>
      oneOf([
            _expressionFloat,
            _expressionInt,
            _expressionBool,
            _expressionString,
          ])
          as ParsedExpression?;

  ParsedExpression? _expressionDivertTarget() {
    _whitespace();

    final divert = parse(_singleDivert) as ParsedDivert?;
    if (divert == null || (divert.isThread)) {
      return null;
    }

    _whitespace();

    return ParsedDivertTarget(divert);
  }

  ParsedNumberExpression? _expressionInt() {
    final intOrNull = parseInt();
    if (intOrNull == null) {
      return null;
    }

    return ParsedNumberExpression(intOrNull, "int");
  }

  ParsedNumberExpression? _expressionFloat() {
    final floatOrNull = parseFloat();
    if (floatOrNull == null) {
      return null;
    }

    return ParsedNumberExpression(floatOrNull, "float");
  }

  ParsedStringExpression? _expressionString() {
    final openQuote = parseString('"');
    if (openQuote == null) {
      return null;
    }

    // Set custom parser state flag so that within the text parser,
    // it knows to treat the quote character (") as an end character
    parsingStringExpression = true;

    var textAndLogic = parse(_mixedTextAndLogic) as List<ParsedObject>?;

    expect(string('"'), "close quote for string expression");

    parsingStringExpression = false;

    if (textAndLogic == null) {
      textAndLogic = [ParsedText("")];
    } else if (textAndLogic.any((c) => c is ParsedDivert)) {
      error("String expressions cannot contain diverts (->)");
    }

    return ParsedStringExpression(textAndLogic);
  }

  ParsedNumberExpression? _expressionBool() {
    final id = parse(_identifier) as String?;
    if (id == "true") {
      return ParsedNumberExpression(true, "bool");
    } else if (id == "false") {
      return ParsedNumberExpression(false, "bool");
    }

    return null;
  }

  ParsedExpression? _expressionFunctionCall() {
    final iden = parse(_identifierWithMetadata) as ParsedIdentifier?;
    if (iden == null) {
      return null;
    }

    _whitespace();

    final args =
        parse(_expressionFunctionCallArguments) as List<ParsedExpression>?;
    if (args == null) {
      return null;
    }

    return ParsedFunctionCall(iden, args);
  }

  List<ParsedExpression>? _expressionFunctionCallArguments() {
    if (parseString("(") == null) {
      return null;
    }

    // "Exclude" requires the rule to succeed, but causes actual comma
    // string to be excluded from the list of results
    final commas = exclude(string(","));
    var args = interleave<ParsedExpression>(_expression, commas);
    args ??= [];

    _whitespace();

    expect(string(")"), "closing ')' for function call");

    return args;
  }

  ParsedExpression? _expressionVariableName() {
    final path = interleave<ParsedIdentifier>(
      _identifierWithMetadata,
      exclude(_spaced(string("."))),
    );

    if (path == null || path.isEmpty) {
      return null;
    }

    if (ParsedStory.isReservedKeyword(path[0].name)) {
      return null;
    }

    return ParsedVariableReference(path);
  }

  ParsedExpression? _expressionParen() {
    if (parseString("(") == null) {
      return null;
    }

    final innerExpr = parse(_expression) as ParsedExpression?;
    if (innerExpr == null) {
      return null;
    }

    _whitespace();

    expect(string(")"), "closing parenthesis ')' for expression");

    return innerExpr;
  }

  ParsedExpression? _expressionInfixRight(
    ParsedExpression? left,
    CompilerInfixOperator op,
  ) {
    if (left == null) {
      return null;
    }

    _whitespace();

    final right = parse(() => _expression(op.precedence)) as ParsedExpression?;
    if (right != null) {
      // We assume that the character we use for the operator's type is the same
      // as that used internally by e.g. Runtime.Expression.Add,
      // Runtime.Expression.Multiply etc
      final expr = ParsedBinaryExpression(left, right, op.type);
      return expr;
    }

    return null;
  }

  CompilerInfixOperator? _parseInfixOperator() {
    for (final op in _binaryOperators) {
      final ruleId = beginRule();

      if (parseString(op.type) != null) {
        if (op.requireWhitespace) {
          if (_whitespace() == null) {
            failRule(ruleId);

            continue;
          }
        }

        return succeedRule(ruleId, op) as CompilerInfixOperator;
      }

      failRule(ruleId);
    }

    return null;
  }

  ParsedList? _expressionList() {
    _whitespace();

    if (parseString("(") == null) {
      return null;
    }

    _whitespace();

    // When list has:
    //  - 0 elements (null list) - this is okay, it's an empty list: "()"
    //  - 1 element - it could be confused for a single non-list related
    //    identifier expression in brackets, but this is a useless thing
    //    to do, so we reserve that syntax for a list with one item.
    //  - 2 or more elements - normal!
    final memberNamesRaw = _separatedList(_listMember, _spaced(string(",")));
    final memberNames = memberNamesRaw != null
        ? memberNamesRaw.cast<ParsedIdentifier>()
        : <ParsedIdentifier>[];

    _whitespace();

    // May have failed to parse the inner list - the parentheses may
    // be for a normal expression
    if (parseString(")") == null) {
      return null;
    }
    return ParsedList(memberNames);
  }

  ParsedIdentifier? _listMember() {
    _whitespace();

    var identifier = parse(_identifierWithMetadata) as ParsedIdentifier?;
    if (identifier == null) {
      return null;
    }

    final dot = parseString(".");
    if (dot != null) {
      final identifier2 =
          expect(
                _identifierWithMetadata,
                "element name within the set $identifier",
              )
              as ParsedIdentifier;

      identifier.name += ".${identifier2.name}";
    }

    _whitespace();

    return identifier;
  }

  void _registerExpressionOperators() {
    // These will be tried in order, so we need "<=" before "<"
    // for correctness

    _registerBinaryOperator("&&", 1);
    _registerBinaryOperator("||", 1);
    _registerBinaryOperator("and", 1, true);
    _registerBinaryOperator("or", 1, true);
    _registerBinaryOperator("==", 2);
    _registerBinaryOperator(">=", 2);
    _registerBinaryOperator("<=", 2);
    _registerBinaryOperator("<", 2);
    _registerBinaryOperator(">", 2);
    _registerBinaryOperator("!=", 2);

    // (apples, oranges) + cabbages has (oranges, cabbages) === true
    _registerBinaryOperator("?", 3);
    _registerBinaryOperator("has", 3, true);
    _registerBinaryOperator("!?", 3);
    _registerBinaryOperator("hasnt", 3, true);
    _registerBinaryOperator("^", 3);

    _registerBinaryOperator("+", 4);
    _registerBinaryOperator("-", 5);
    _registerBinaryOperator("*", 6);
    _registerBinaryOperator("/", 7);

    _registerBinaryOperator("%", 8);
    _registerBinaryOperator("mod", 8, true);
  }

  void _registerBinaryOperator(
    String op,
    int precedence, [
    bool requireWhitespace = false,
  ]) {
    final infix = CompilerInfixOperator(
      type: op,
      precedence: precedence,
      requireWhitespace: requireWhitespace,
    );
    _binaryOperators.add(infix);
    _maxBinaryOpLength = _maxBinaryOpLength > op.length
        ? _maxBinaryOpLength
        : op.length;
  }

  ParsedIncludedFile? _includeStatement() {
    _whitespace();

    if (parseString("INCLUDE") == null) {
      return null;
    }

    _whitespace();

    var filename =
        expect(
              () => parseUntilCharactersFromString("\n\r"),
              "filename for include statement",
            )
            as String;

    filename = filename.replaceAll(RegExp(r'[ \t]+$'), "");

    // Working directory should already have been set up relative to the
    // root ink file.
    final fullFilename = fileHandler.resolveInkFilename(filename, _filename);

    if (_filenameIsAlreadyOpen(fullFilename)) {
      error("Recursive INCLUDE detected: '$fullFilename' is already open.");
      parseUntilCharactersFromString("\r\n");
      return ParsedIncludedFile(null);
    } else {
      _addOpenFilename(fullFilename);
    }

    ParsedStory? includedStory;
    var includedString = "";
    try {
      includedString = _rootParser.fileHandler.loadInkFileContents(
        fullFilename,
        _filename,
      );
    } catch (err) {
      error("Failed to load: '$filename'.\nError:$err");
    }

    if (includedString.isNotEmpty) {
      final parser = CompilerInkParser(
        includedString,
        filename,
        _externalErrorHandler,
        _rootParser,
        fileHandler,
      );

      includedStory = parser.parseStory();
    }

    _removeOpenFilename(fullFilename);

    // Return valid IncludedFile object even if there were errors when parsing.
    // We don't want to attempt to re-parse the include line as something else,
    // and we want to include the bits that *are* valid, so we don't generate
    // more errors than necessary.
    return ParsedIncludedFile(includedStory);
  }

  bool _filenameIsAlreadyOpen(String fullFilename) =>
      _rootParser._openFilenames.contains(fullFilename);

  void _addOpenFilename(String fullFilename) {
    _rootParser._openFilenames.add(fullFilename);
  }

  void _removeOpenFilename(String fullFilename) {
    _rootParser._openFilenames.remove(fullFilename);
  }

  ParsedKnot? _knotDefinition() {
    final knotDecl = parse(_knotDeclaration) as CompilerFlowDecl?;
    if (knotDecl == null) {
      return null;
    }

    expect(
      _endOfLine,
      "end of line after knot name definition",
      _skipToNextLine,
    );

    List<ParsedObject> innerKnotStatements() =>
        _statementsAtLevel(CompilerStatementLevel.knot);

    final content =
        expect(
              innerKnotStatements,
              "at least one line within the knot",
              _knotStitchNoContentRecoveryRule,
            )
            as List<ParsedObject>;

    return ParsedKnot(
      knotDecl.name,
      content,
      knotDecl.args,
      knotDecl.isFunction,
    );
  }

  CompilerFlowDecl? _knotDeclaration() {
    _whitespace();

    if (_knotTitleEquals() == null) {
      return null;
    }

    _whitespace();

    final identifier = parse(_identifierWithMetadata) as ParsedIdentifier?;
    ParsedIdentifier? knotName;

    final isFunc = identifier?.name == "function";
    if (isFunc) {
      expect(_whitespace, "whitespace after the 'function' keyword");

      knotName = parse(_identifierWithMetadata) as ParsedIdentifier?;
    } else {
      knotName = identifier;
    }

    if (knotName == null) {
      error("Expected the name of the ${isFunc ? "function" : "knot"}");
      knotName = ParsedIdentifier(""); // prevent later null ref
    }

    _whitespace();

    final parameterNames =
        parse(_bracketedKnotDeclArguments) as List<ParsedArgument>?;

    _whitespace();

    // Optional equals after name
    parse(_knotTitleEquals);

    return CompilerFlowDecl(
      name: knotName,
      args: parameterNames ?? [],
      isFunction: isFunc,
    );
  }

  String? _knotTitleEquals() {
    // 2+ "=" starts a knot
    final multiEquals = parseCharactersFromString("=");
    if (multiEquals == null || multiEquals.length <= 1) {
      return null;
    }

    return multiEquals;
  }

  CompilerParseRuleReturn _stitchDefinition() {
    final decl = parse(_stitchDeclaration) as CompilerFlowDecl?;
    if (decl == null) {
      return null;
    }

    expect(_endOfLine, "end of line after stitch name", _skipToNextLine);

    List<ParsedObject> innerStitchStatements() =>
        _statementsAtLevel(CompilerStatementLevel.stitch);

    final content =
        expect(
              innerStitchStatements,
              "at least one line within the stitch",
              _knotStitchNoContentRecoveryRule,
            )
            as List<ParsedObject>;

    return ParsedStitch(decl.name, content, decl.args, decl.isFunction);
  }

  CompilerFlowDecl? _stitchDeclaration() {
    _whitespace();

    // Single "=" to define a stitch
    if (parseString("=") == null) {
      return null;
    }

    // If there's more than one "=", that's actually a knot definition
    // (or divert), so this rule should fail
    if (parseString("=") != null) {
      return null;
    }

    _whitespace();

    // Stitches aren't allowed to be functions, but we parse it anyway
    // and report the error later
    final isFunc = parseString("function") != null;
    if (isFunc) {
      _whitespace();
    }

    final stitchName = parse(_identifierWithMetadata) as ParsedIdentifier?;
    if (stitchName == null) {
      return null;
    }

    _whitespace();

    final flowArgs =
        parse(_bracketedKnotDeclArguments) as List<ParsedArgument>?;

    _whitespace();

    return CompilerFlowDecl(
      name: stitchName,
      args: flowArgs ?? [],
      isFunction: isFunc,
    );
  }

  CompilerParseRuleReturn _knotStitchNoContentRecoveryRule() {
    // Jump ahead to the next knot or the end of the file
    parseUntil(_knotDeclaration, CompilerCharacterSet("="), null);

    final recoveredFlowContent = [ParsedText("<ERROR IN FLOW>")];

    return recoveredFlowContent;
  }

  List<ParsedArgument>? _bracketedKnotDeclArguments() {
    if (parseString("(") == null) {
      return null;
    }

    var flowArguments = interleave<ParsedArgument>(
      _spaced(_flowDeclArgument),
      exclude(string(",")),
    );

    expect(string(")"), "closing ')' for parameter list");

    // If no parameters, create an empty list so that this method is type safe
    // and doesn't attempt to return the ParseSuccess object
    flowArguments ??= [];

    return flowArguments;
  }

  ParsedArgument? _flowDeclArgument() {
    // Possible forms:
    //  name
    //  -> name      (variable divert target argument
    //  ref name
    //  ref -> name  (variable divert target by reference)
    final firstIden = parse(_identifierWithMetadata) as ParsedIdentifier?;
    _whitespace();

    final divertArrow = _parseDivertArrow();

    _whitespace();

    final secondIden = parse(_identifierWithMetadata) as ParsedIdentifier?;

    if (firstIden == null && secondIden == null) {
      return null;
    }

    final flowArg = ParsedArgument();
    if (divertArrow != null) {
      flowArg.isDivertTarget = true;
    }

    // Passing by reference
    if (firstIden != null && firstIden.name == "ref") {
      if (secondIden == null) {
        error("Expected an parameter name after 'ref'");
      }

      flowArg.identifier = secondIden;
      flowArg.isByReference = true;
    } else {
      // Simple argument name
      if (flowArg.isDivertTarget == true) {
        flowArg.identifier = secondIden;
      } else {
        flowArg.identifier = firstIden;
      }

      if (flowArg.identifier == null) {
        error("Expected an parameter name");
      }

      flowArg.isByReference = false;
    }

    return flowArg;
  }

  ParsedExternalDeclaration? _externalDeclaration() {
    _whitespace();

    final external = parse(_identifierWithMetadata) as ParsedIdentifier?;
    if (external == null || external.name != "EXTERNAL") {
      return null;
    }

    _whitespace();

    final funcIdentifier =
        (expect(_identifierWithMetadata, "name of external function")
            as ParsedIdentifier?) ??
        ParsedIdentifier("");

    _whitespace();

    var parameterNames =
        expect(
              _bracketedKnotDeclArguments,
              "declaration of arguments for EXTERNAL, even if empty, "
              "i.e. 'EXTERNAL ${funcIdentifier.name}()'",
            )
            as List<ParsedArgument>?;

    parameterNames ??= [];

    final argNames = parameterNames
        .map((arg) => arg.identifier?.name)
        .where((name) => name != null)
        .cast<String>()
        .toList();

    return ParsedExternalDeclaration(funcIdentifier, argNames);
  }

  ParsedObject? _logicLine() {
    _whitespace();

    if (parseString("~") == null) {
      return null;
    }

    _whitespace();

    // Some example lines we need to be able to distinguish between:
    // ~ temp x = 5  -- var decl + assign
    // ~ temp x      -- var decl
    // ~ x = 5       -- var assign
    // ~ x           -- expr (not var decl or assign)
    // ~ f()         -- expr
    // We don't treat variable decl/assign as an expression since we don't
    // want an assignment
    // to have a return value, or to be used in compound expressions.
    CompilerParseRuleReturn afterTilde() =>
        oneOf([_returnStatement, _tempDeclarationOrAssignment, _expression])!;

    var result =
        expect(afterTilde, "expression after '~'", _skipToNextLine)
            as ParsedObject?;

    // Prevent further errors, already reported expected expression and
    // have skipped to next line.
    if (result == null) {
      return ParsedContentList();
    }

    // Parse all expressions, but tell the writer off if they did
    // something useless like:
    //  ~ 5 + 4
    // And even:
    //  ~ false && myFunction()
    // ...since it's bad practice, and won't do what they expect if
    // they're expecting C's lazy evaluation.
    if (result is ParsedExpression &&
        !(result is ParsedFunctionCall || result is ParsedIncDecExpression)) {
      error(
        "Logic following a '~' can't be that type of expression. It can "
        "only be something like:\n\t~ return\n\t~ var x = blah\n\t~ x++\n\t~ "
        "myFunction()",
      );
    }

    // Line is pure function call? e.g.
    //  ~ f()
    // Add extra pop to make sure we tidy up after ourselves.
    // We no longer need anything on the evaluation stack.
    final funCall = castOrNull<ParsedFunctionCall>(result);
    if (funCall != null) {
      funCall.shouldPopReturnedValue = true;
    }

    // If the expression contains a function call, then it could produce
    // a text side effect,
    // in which case it needs a newline on the end. e.g.
    //  ~ printMyName()
    //  ~ x = 1 + returnAValueAndAlsoPrintStuff()
    // If no text gets printed, then the extra newline will have to be culled
    // later.
    // Multiple newlines on the output will be removed, so there will be
    // no "leak" for long running calculations. It's disappointingly messy
    // though :-/
    if (result.find<ParsedFunctionCall>(ParsedFunctionCall) != null) {
      result = ParsedContentList([result], [ParsedText("\n")]);
    }

    expect(_endOfLine, "end of line", _skipToNextLine);
    return result;
  }

  ParsedObject? _variableDeclaration() {
    _whitespace();

    final id = parse(_identifier) as String?;
    if (id != "VAR") {
      return null;
    }

    _whitespace();

    final varName =
        expect(_identifierWithMetadata, "variable name") as ParsedIdentifier;

    _whitespace();

    expect(
      string("="),
      "the '=' for an assignment of a value, e.g. '= 5' (initial values are "
      "mandatory)",
    );

    _whitespace();

    final definition =
        expect(_expression, "initial value for ") as ParsedExpression;

    final expr = definition;

    final check =
        expr is ParsedNumberExpression ||
        expr is ParsedStringExpression ||
        expr is ParsedDivertTarget ||
        expr is ParsedVariableReference ||
        expr is ParsedList;

    if (!check) {
      error(
        "initial value for a variable must be a number, constant, list or "
        "divert target",
      );
    }

    if (parse(_listElementDefinitionSeparator) != null) {
      error(
        "Unexpected ','. If you're trying to declare a new list, use the LIST "
        "keyword, not VAR",
      );
    } else if (expr is ParsedStringExpression) {
      // Ensure string expressions are simple
      final strExpr = expr;
      if (!strExpr.isSingleString) {
        error("Constant strings cannot contain any logic.");
      }
    }

    final result = ParsedVariableAssignment(
      assignedExpression: expr,
      isGlobalDeclaration: true,
      variableIdentifier: varName,
    );

    return result;
  }

  ParsedVariableAssignment? _listDeclaration() {
    _whitespace();

    final id = parse(_identifier) as String?;
    if (id != "LIST") {
      return null;
    }

    _whitespace();

    final varName =
        expect(_identifierWithMetadata, "list name") as ParsedIdentifier;

    _whitespace();

    expect(string("="), "the '=' for an assignment of the list definition");

    _whitespace();

    final definition =
        expect(_listDefinition, "list item names") as ParsedListDefinition;

    definition.identifier = ParsedIdentifier(varName.name);
    return ParsedVariableAssignment(
      variableIdentifier: varName,
      listDef: definition,
      isGlobalDeclaration: true, // List definitions are always global
    );
  }

  ParsedListDefinition? _listDefinition() {
    _anyWhitespace();

    final elementsList = _separatedList(
      _listElementDefinition,
      _listElementDefinitionSeparator,
    );

    if (elementsList == null) {
      return null;
    }

    return ParsedListDefinition(
      elementsList.cast<ParsedListElementDefinition>(),
    );
  }

  String? _listElementDefinitionSeparator() {
    _anyWhitespace();

    if (parseString(",") == null) {
      return null;
    }

    _anyWhitespace();

    return ",";
  }

  ParsedListElementDefinition? _listElementDefinition() {
    final inInitialList = parseString("(") != null;
    var needsToCloseParen = inInitialList;

    _whitespace();

    final name = parse(_identifierWithMetadata) as ParsedIdentifier?;
    if (name == null) {
      return null;
    }

    _whitespace();

    if (inInitialList) {
      if (parseString(")") != null) {
        needsToCloseParen = false;
        _whitespace();
      }
    }

    int? elementValue;
    if (parseString("=") != null) {
      _whitespace();

      final elementValueNum =
          expect(_expressionInt, "value to be assigned to list item")
              as ParsedNumberExpression;

      elementValue = elementValueNum.value as int;

      if (needsToCloseParen) {
        _whitespace();

        if (parseString(")") != null) {
          needsToCloseParen = false;
        }
      }
    }

    if (needsToCloseParen) {
      error("Expected closing ')'");
    }

    return ParsedListElementDefinition(name, inInitialList, elementValue);
  }

  ParsedObject? _constDeclaration() {
    _whitespace();

    final id = parse(_identifier) as String?;
    if (id != "CONST") {
      return null;
    }

    _whitespace();

    final varName =
        expect(_identifierWithMetadata, "constant name") as ParsedIdentifier;

    _whitespace();

    expect(
      string("="),
      "the '=' for an assignment of a value, e.g. '= 5' (initial values are "
      "mandatory)",
    );

    _whitespace();

    final expr = expect(_expression, "initial value for ") as ParsedExpression;

    final check =
        expr is ParsedNumberExpression ||
        expr is ParsedDivertTarget ||
        expr is ParsedStringExpression;

    if (!check) {
      error("initial value for a constant must be a number or divert target");
    } else if (expr is ParsedStringExpression) {
      // Ensure string expressions are simple
      final strExpr = expr;
      if (!strExpr.isSingleString) {
        error("Constant strings cannot contain any logic.");
      }
    }

    final result = ParsedConstantDeclaration(varName, expr);

    return result;
  }

  ParsedObject? _inlineLogicOrGlueOrStartTag() =>
      oneOf([_inlineLogic, _glue, _startTag]) as ParsedObject?;

  ParsedGlue? _glue() {
    // Don't want to parse whitespace, since it might be important
    // surrounding the glue.
    final glueStr = parseString("<>");
    if (glueStr != null) {
      return ParsedGlue(RuntimeGlue());
    }

    return null;
  }

  ParsedObject? _inlineLogic() {
    if (parseString("{") == null) {
      return null;
    }

    final wasParsingString = parsingStringExpression;
    final wasTagActive = tagActive;

    _whitespace();

    final logic =
        expect(
              _innerLogic,
              "some kind of logic, conditional or sequence within "
              "braces: { ... }",
            )
            as ParsedObject?;

    if (logic == null) {
      parsingStringExpression = wasParsingString;
      return null;
    }

    _disallowIncrement(logic);

    var contentList = castOrNull<ParsedContentList>(logic);
    contentList ??= ParsedContentList([logic]);

    _whitespace();

    expect(string("}"), "closing brace '}' for inline logic");

    // Allow nested strings and logic
    parsingStringExpression = wasParsingString;

    // Difference between:
    //
    //     1) A thing # {image}.jpg
    //     2) A {red #red|blue #blue} sequence.
    //
    //  When logic ends in (1) we still want tag to continue.
    //  When logic ends in (2) we want to auto-end the tag.
    //  Side note: we simply disallow tags within strings.
    if (!wasTagActive) _endTagIfNecessary(contentList);

    return contentList;
  }

  ParsedObject? _innerLogic() {
    _whitespace();

    // Explicitly try the combinations of inner logic
    // that could potentially have conflicts first.

    // Explicit sequence annotation?
    final explicitSeqType = parseObject(_sequenceTypeAnnotation) as int?;

    if (explicitSeqType != null) {
      final contentLists =
          expect(
                _innerSequenceObjects,
                "sequence elements (for cycle/stoping etc)",
              )
              as List<ParsedContentList>?;

      if (contentLists == null) {
        return null;
      }

      return ParsedSequence(contentLists, explicitSeqType);
    }

    // Conditional with expression?
    final initialQueryExpression =
        parse(_conditionExpression) as ParsedExpression?;
    if (initialQueryExpression != null) {
      final conditional =
          expect(
                () => _innerConditionalContentWithExpression(
                  initialQueryExpression,
                ),
                "conditional content following query",
              )
              as ParsedConditional?;

      return conditional;
    }

    // Now try to evaluate each of the "full" rules in turn
    final rules = <CompilerParseRule>[
      // Conditional still necessary, since you can have a multi-line
      // conditional without an initial query expression:
      // {
      //   - true:  this is true
      //   - false: this is false
      // }
      () => _innerConditionalContent(),
      _innerSequence,
      _innerExpression,
    ];

    //let wasTagActiveAtStartOfScope = this.tagActive;

    // Adapted from "OneOf" structuring rule except that in
    // order for the rule to succeed, it has to maximally
    // cover the entire string within the { }. Used to
    // differentiate between:
    //  {myVar}                 -- Expression (try first)
    //  {my content is jolly}   -- sequence with single element
    for (final rule in rules) {
      final ruleId = beginRule();

      final result = parseObject(rule) as ParsedObject?;
      if (result != null) {
        // Not yet at end?
        if (peek(_spaced(string("}"))) == null) {
          failRule(ruleId);
        } else {
          // Full parse of content within braces
          return succeedRule(ruleId, result) as ParsedObject;
        }
      } else {
        failRule(ruleId);
      }
    }

    return null;
  }

  ParsedObject _innerExpression() {
    final expr = parse(_expression) as ParsedExpression?;
    if (expr != null) {
      expr.outputWhenComplete = true;
    }

    return expr!;
  }

  ParsedIdentifier? _identifierWithMetadata() {
    final id = _identifier();
    if (id == null) {
      return null;
    }
    return ParsedIdentifier(id);
  }

  // Note: we allow identifiers that start with a number,
  // but not if they *only* comprise numbers
  String? _identifier() {
    // Parse remaining characters (if any)
    final name = parseCharactersFromCharSet(identifierCharSet);
    if (name == null) {
      return null;
    }

    // Reject if it's just a number
    var isNumberCharsOnly = true;
    for (final c in name.split('')) {
      if (!(c.compareTo("0") >= 0 && c.compareTo("9") <= 0)) {
        isNumberCharsOnly = false;
        break;
      }
    }

    if (isNumberCharsOnly) {
      return null;
    }

    return name;
  }

  ParsedSequence? _innerSequence() {
    _whitespace();

    // Default sequence type
    var seqType = ParsedSequenceType.stopping.value;

    // Optional explicit sequence type
    final parsedSeqType = parse(_sequenceTypeAnnotation) as int?;

    if (parsedSeqType != null) {
      seqType = parsedSeqType;
    }

    final contentLists =
        parse(_innerSequenceObjects) as List<ParsedContentList>?;
    if (contentLists == null || contentLists.length <= 1) {
      return null;
    }

    return ParsedSequence(contentLists, seqType);
  }

  CompilerParseRuleReturn? _sequenceTypeAnnotation() {
    // Returns int (combined bit flags) for sequence type
    var annotation = parse(_sequenceTypeSymbolAnnotation) as int?;

    annotation ??= parse(_sequenceTypeWordAnnotation) as int?;

    if (annotation == null) {
      return null;
    }

    return annotation;
  }

  CompilerParseRuleReturn? _sequenceTypeSymbolAnnotation() {
    var sequenceType = 0;
    final sequenceAnnotations = parseCharactersFromCharSet(
      _sequenceTypeSymbols,
    );

    if (sequenceAnnotations == null) {
      return null;
    }

    for (final symbolChar in sequenceAnnotations.split('')) {
      switch (symbolChar) {
        case "!":
          sequenceType |= ParsedSequenceType.once.value;
          break;
        case "&":
          sequenceType |= ParsedSequenceType.cycle.value;
          break;
        case "~":
          sequenceType |= ParsedSequenceType.shuffle.value;
          break;
        case "\$":
          sequenceType |= ParsedSequenceType.stopping.value;
          break;
      }
    }

    if (sequenceType == 0) {
      return null;
    }

    // Return the combined int value (supports combinations like shuffle | once)
    return sequenceType;
  }

  CompilerParseRuleReturn? _sequenceTypeWordAnnotation() {
    final sequenceTypes = interleave<ParsedSequenceType?>(
      _sequenceTypeSingleWord,
      exclude(_whitespace),
    );

    if (sequenceTypes == null || sequenceTypes.isEmpty) {
      return null;
    }

    if (parseString(":") == null) {
      return null;
    }

    var combinedSequenceType = 0;
    for (final seqType in sequenceTypes) {
      if (seqType != null) {
        combinedSequenceType |= seqType.value;
      }
    }

    // Return the combined int value (supports combinations like shuffle | once)
    return combinedSequenceType;
  }

  ParsedSequenceType? _sequenceTypeSingleWord() {
    ParsedSequenceType? seqType;

    final word = parse(_identifierWithMetadata) as ParsedIdentifier?;

    if (word != null) {
      switch (word.name) {
        case "once":
          seqType = ParsedSequenceType.once;
          break;
        case "cycle":
          seqType = ParsedSequenceType.cycle;
          break;
        case "shuffle":
          seqType = ParsedSequenceType.shuffle;
          break;
        case "stopping":
          seqType = ParsedSequenceType.stopping;
          break;
      }
    }

    if (seqType == null) {
      return null;
    }

    return seqType;
  }

  List<ParsedContentList>? _innerSequenceObjects() {
    final multiline = parse(_newline) != null;

    List<ParsedContentList>? result;
    if (multiline) {
      result =
          parse(_innerMultilineSequenceObjects) as List<ParsedContentList>?;
    } else {
      result = parse(_innerInlineSequenceObjects) as List<ParsedContentList>?;
    }

    return result;
  }

  List<ParsedContentList>? _innerInlineSequenceObjects() {
    final interleavedContentAndPipes = interleave<dynamic>(
      optional(_mixedTextAndLogic),
      string("|"),
      null,
      false,
    );

    if (interleavedContentAndPipes == null) {
      return null;
    }

    final result = <ParsedContentList>[];

    // The content and pipes won't necessarily be perfectly interleaved
    // in the sense that the content can be missing, but in that case it's
    // intended that there's blank content.
    var justHadContent = false;
    for (final contentOrPipe in interleavedContentAndPipes) {
      // Pipe/separator
      if (contentOrPipe is String && contentOrPipe == "|") {
        // Expected content, saw pipe - need blank content now
        if (!justHadContent) {
          // Add blank content
          result.add(ParsedContentList());
        }

        justHadContent = false;
      } else {
        // Real content
        final content = contentOrPipe as List<ParsedObject>?;
        if (content == null) {
          error(
            "Expected content, but got $contentOrPipe "
            "(this is an ink compiler bug!)",
          );
        } else {
          result.add(ParsedContentList(content));
        }

        justHadContent = true;
      }
    }

    // Ended in a pipe? Need to insert final blank content
    if (!justHadContent) {
      result.add(ParsedContentList());
    }

    return result;
  }

  List<ParsedContentList>? _innerMultilineSequenceObjects() {
    _multilineWhitespace();

    final contentLists = oneOrMore(_singleMultilineSequenceElement);
    if (contentLists == null) {
      return null;
    }

    return contentLists.cast<ParsedContentList>();
  }

  ParsedContentList? _singleMultilineSequenceElement() {
    _whitespace();

    // Make sure we're not accidentally parsing a divert
    if (parseString("->") != null) {
      return null;
    }

    if (parseString("-") == null) {
      return null;
    }

    _whitespace();

    var content =
        _statementsAtLevel(CompilerStatementLevel.innerBlock)
            as List<ParsedObject>?;

    // Note: In Dart, _statementsAtLevel returns [] instead of null for empty
    // content, so we need to check for empty list as well as null
    if (content == null || content.isEmpty) {
      _multilineWhitespace();
    } else {
      // Add newline at the start of each branch
      content.insert(0, ParsedText("\n"));
    }

    return ParsedContentList(content);
  }

  List<ParsedObject> _statementsAtLevel(CompilerStatementLevel level) {
    // Check for error: Should not be allowed gather dashes within an inner
    // block
    if (level == CompilerStatementLevel.innerBlock) {
      final badGatherDashCount = parse(_gatherDashes) as ParsedObject?;
      if (badGatherDashCount != null) {
        error(
          "You can't use a gather (the dashes) within the { curly braces } "
          "context. For multi-line sequences and conditions, you should only "
          "use one dash.",
        );
      }
    }

    return interleave<ParsedObject>(
          optional(_multilineWhitespace),
          () => _statementAtLevel(level),
          () => _statementsBreakForLevel(level),
        ) ??
        [];
  }

  /// Returns [Object] (not [ParsedObject]) to match C# - the result can be
  /// either a single ParsedObject or a `List<ParsedObject>`. The Interleave
  /// method will flatten lists when adding to results.
  Object? _statementAtLevel(CompilerStatementLevel level) {
    final rulesAtLevel = _statementRulesAtLevel[level.index];
    final statement = oneOf(rulesAtLevel);

    // For some statements, allow them to parse, but create errors, since
    // writers may think they can use the statement, so it's useful to have
    // the error message.
    if (level == CompilerStatementLevel.top) {
      if (statement is ParsedReturnType) {
        error("should not have return statement outside of a knot");
      }
    }

    return statement;
  }

  CompilerParseRuleReturn? _statementsBreakForLevel(
    CompilerStatementLevel level,
  ) {
    _whitespace();

    final breakRules = _statementBreakRulesAtLevel[level.index];
    final breakRuleResult = oneOf(breakRules);
    if (breakRuleResult == null) {
      return null;
    }

    return breakRuleResult;
  }

  void _generateStatementLevelRules() {
    final levels = CompilerStatementLevel.values;

    _statementRulesAtLevel = List.generate(levels.length, (_) => []);
    _statementBreakRulesAtLevel = List.generate(levels.length, (_) => []);

    for (final level in levels) {
      final rulesAtLevel = <CompilerParseRule>[];
      final breakingRules = <CompilerParseRule>[];

      // Diverts can go anywhere
      rulesAtLevel.add(_line(_multiDivert));

      // Knots can only be parsed at Top/Global scope
      if (level.index >= CompilerStatementLevel.top.index) {
        rulesAtLevel.add(_knotDefinition);
      }

      rulesAtLevel.add(_line(_choice));
      rulesAtLevel.add(_line(_authorWarning));

      // Gather lines would be confused with multi-line block separators, like
      // within a multi-line if statement
      if (level.index > CompilerStatementLevel.innerBlock.index) {
        rulesAtLevel.add(_gather);
      }

      // Stitches (and gathers) can (currently) only go in Knots and top level
      if (level.index >= CompilerStatementLevel.knot.index) {
        rulesAtLevel.add(_stitchDefinition);
      }

      // Global variable declarations can go anywhere
      rulesAtLevel.add(_line(_listDeclaration));
      rulesAtLevel.add(_line(_variableDeclaration));
      rulesAtLevel.add(_line(_constDeclaration));
      rulesAtLevel.add(_line(_externalDeclaration));

      // Global include can go anywhere
      rulesAtLevel.add(_line(_includeStatement));

      // Normal logic / text can go anywhere
      rulesAtLevel.add(_logicLine);
      rulesAtLevel.add(_lineOfMixedTextAndLogic);

      // --------
      // Breaking rules

      // Break current knot with a new knot
      if (level.index <= CompilerStatementLevel.knot.index) {
        breakingRules.add(_knotDeclaration);
      }

      // Break current stitch with a new stitch
      if (level.index <= CompilerStatementLevel.stitch.index) {
        breakingRules.add(_stitchDeclaration);
      }

      // Breaking an inner block (like a multi-line condition statement)
      if (level.index <= CompilerStatementLevel.innerBlock.index) {
        breakingRules.add(_parseDashNotArrow);
        breakingRules.add(string("}"));
      }

      _statementRulesAtLevel[level.index] = rulesAtLevel;
      _statementBreakRulesAtLevel[level.index] = breakingRules;
    }
  }

  CompilerParseRuleReturn _skipToNextLine() {
    parseUntilCharactersFromString("\n\r");
    parseNewline();

    return CompilerStringParser.parseSuccess;
  }

  // Modifier to turn a rule into one that expects a newline on the end.
  // e.g. anywhere you can use "MixedTextAndLogic" as a rule, you can use
  // "Line(MixedTextAndLogic)" to specify that it expects a newline afterwards.
  CompilerParseRule _line(CompilerParseRule inlineRule) {
    return () {
      final result = parseObject(inlineRule);
      if (result == null) {
        return null;
      }

      expect(_endOfLine, "end of line", _skipToNextLine);

      return result;
    };
  }

  ParsedObject? _startTag() {
    _whitespace();

    if (parseString("#") == null) {
      return null;
    }

    if (parsingStringExpression) {
      error(
        "Tags aren't allowed inside of strings. Please use \\# if you want a "
        "hash symbol.",
      );
    }

    ParsedObject? result;
    if (tagActive) {
      final contentList = ParsedContentList();
      contentList.addContent(ParsedTag(false));
      contentList.addContent(ParsedTag(true));
      result = contentList;
    } else {
      result = ParsedTag(true);
    }
    tagActive = true;

    _whitespace();

    return result;
  }

  void _endTagIfNecessary(dynamic outputContentList) {
    if (tagActive) {
      if (outputContentList != null) {
        if (outputContentList is ParsedContentList) {
          outputContentList.addContent(ParsedTag(false));
        } else if (outputContentList is List<ParsedObject>) {
          outputContentList.add(ParsedTag(false));
        }
      }
      tagActive = false;
    }
  }

  // Handles both newline and endOfFile
  CompilerParseRuleReturn? _endOfLine() => oneOf([_newline, _endOfFile]);

  // Allow whitespace before the actual newline
  CompilerParseRuleReturn? _newline() {
    _whitespace();

    final gotNewline = parseNewline() != null;

    // Optional \r, definite \n to support Windows (\r\n) and Mac/Unix (\n)

    if (!gotNewline) {
      return null;
    }

    return CompilerStringParser.parseSuccess;
  }

  CompilerParseRuleReturn? _endOfFile() {
    _whitespace();

    if (!endOfInput) return null;

    return CompilerStringParser.parseSuccess;
  }

  // General purpose space, returns N-count newlines (fails if no newlines)
  CompilerParseRuleReturn? _multilineWhitespace() {
    final newlines = oneOrMore(_newline);
    if (newlines == null) {
      return null;
    }

    // Use content field of Token to say how many newlines there were
    // (in most circumstances it's unimportant)
    final numNewlines = newlines.length;
    if (numNewlines >= 1) {
      return CompilerStringParser.parseSuccess;
    }

    return null;
  }

  CompilerParseRuleReturn? _whitespace() {
    final doneParsed = parseCharactersFromCharSet(_inlineWhitespaceChars);

    if (doneParsed != null) {
      return CompilerStringParser.parseSuccess;
    }

    return null;
  }

  CompilerParseRule _spaced(CompilerParseRule rule) {
    return () {
      _whitespace();

      final result = parseObject(rule);
      if (result == null) {
        return null;
      }

      _whitespace();

      return result;
    };
  }

  CompilerParseRuleReturn? _anyWhitespace() {
    var anyWhitespace = false;

    while (oneOf([_whitespace, _multilineWhitespace]) != null) {
      anyWhitespace = true;
    }

    return anyWhitespace ? CompilerStringParser.parseSuccess : null;
  }
}
