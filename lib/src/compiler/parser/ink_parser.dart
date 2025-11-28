import '../../misc_helpers.dart';
import '../../runtime_engine/debug_metadata.dart';
import '../../runtime_engine/error.dart';
import '../../runtime_engine/glue.dart';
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

class InkParser extends StringParser {
  /**
   * Begin base InkParser section.
   */

  IFileHandler get fileHandler {
    if (_fileHandler == null) {
      throw StateError("No FileHandler defined");
    }
    return _fileHandler!;
  }

  set fileHandler(IFileHandler value) {
    _fileHandler = value;
  }

  // Private fields
  String? _filename;
  InkErrorHandler? _externalErrorHandler;
  IFileHandler? _fileHandler;
  late InkParser _rootParser;
  List<String> _openFilenames = [];

  InkParser(
    String str, [
    String? filename,
    InkErrorHandler? externalErrorHandler,
    InkParser? rootParser,
    IFileHandler? fileHandler,
  ]) : _filename = filename,
       _externalErrorHandler = externalErrorHandler,
       super(str) {
    registerExpressionOperators();
    generateStatementLevelRules();

    errorHandler = onStringParserError;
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
        final fullRootInkPath = this.fileHandler.resolveInkFilename(_filename!);
        _openFilenames.add(fullRootInkPath);
      }
    } else {
      _rootParser = rootParser;
    }
  }

  // Main entry point
  // NOTE: This method is named Parse() in upstream.
  Story parseStory() {
    final topLevelContent =
        statementsAtLevel(StatementLevel.top) as List<ParsedObject>;

    // Note we used to return null if there were any errors, but this would mean
    // that include files would return completely empty rather than attempting to
    // continue with errors. Returning an empty include files meant that anything
    // that *did* compile successfully would otherwise be ignored, generating way
    // more errors than necessary.
    return Story(topLevelContent, _rootParser != this);
  }

  List<ParseRuleReturn>? separatedList(
    ParseRule mainRule,
    ParseRule separatorRule,
  ) {
    final firstElement = parse(mainRule);
    if (firstElement == null) {
      return null;
    }

    final allElements = <ParseRuleReturn>[];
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

  @override
  String preProcessInputString(String str) {
    final commentEliminator = CommentEliminator(str);
    return commentEliminator.process();
  }

  RuntimeDebugMetadata createDebugMetadata(
    StringParserElement? stateAtStart,
    StringParserElement stateAtEnd,
  ) {
    final md = RuntimeDebugMetadata();
    md.startLineNumber = (stateAtStart?.lineIndex ?? 0) + 1;
    md.endLineNumber = stateAtEnd.lineIndex + 1;
    md.startCharacterNumber = (stateAtStart?.characterInLineIndex ?? 0) + 1;
    md.endCharacterNumber = stateAtEnd.characterInLineIndex + 1;
    md.fileName = _filename;

    return md;
  }

  void _ruleDidSucceed(
    ParseRuleReturn? result,
    StringParserElement? stateAtStart,
    StringParserElement stateAtEnd,
  ) {
    // Apply DebugMetadata based on the state at the start of the rule
    // (i.e. use line number as it was at the start of the rule)
    final parsedObj = castOrNull<ParsedObject>(result);
    if (parsedObj != null) {
      parsedObj.debugMetadata = createDebugMetadata(stateAtStart, stateAtEnd);
    }

    // A list of objects that doesn't already have metadata?
    List<ParsedObject>? parsedListObjs;
    if (result is List) {
      parsedListObjs = result.cast<ParsedObject>();
    }
    if (parsedListObjs != null) {
      for (final parsedListObj in parsedListObjs) {
        final singleObj = castOrNull<ParsedObject>(parsedListObj);
        if (singleObj == null) continue;
        if (!parsedListObj.hasOwnDebugMetadata) {
          parsedListObj.debugMetadata = createDebugMetadata(
            stateAtStart,
            stateAtEnd,
          );
        }
      }
    }

    final id = castOrNull<Identifier>(result);
    if (id != null) {
      id.debugMetadata = createDebugMetadata(stateAtStart, stateAtEnd);
    }
  }

  bool get parsingStringExpression => getFlag(CustomFlags.parsingString.value);

  set parsingStringExpression(bool value) {
    setFlag(CustomFlags.parsingString.value, value);
  }

  bool get tagActive => getFlag(CustomFlags.tagActive.value);

  set tagActive(bool value) {
    setFlag(CustomFlags.tagActive.value, value);
  }

  void onStringParserError(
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
      _externalErrorHandler!(
        fullMessage,
        actualIsWarning ? InkErrorType.warning : InkErrorType.error,
      );
    } else {
      throw Exception(fullMessage);
    }
  }

  AuthorWarning? authorWarning() {
    whitespace();

    final identifier = parse(identifierWithMetadata) as Identifier?;
    if (identifier == null || identifier.name != "TODO") {
      return null;
    }

    whitespace();
    parseString(":");
    whitespace();

    final message = parseUntilCharactersFromString("\n\r");

    if (message != null) {
      return AuthorWarning(message);
    }

    return null;
  }

  /**
   * End base InkParser section.
   */

  /**
   * Begin CharacterRanges section.
   */

  static final CharacterRange latinBasic = CharacterRange.define(
    "\u0041",
    "\u007A",
    CharacterSet()..addRange("\u005B", "\u0060"),
  );

  static final CharacterRange latinExtendedA = CharacterRange.define(
    "\u0100",
    "\u017F",
    // no excludes here
  );

  static final CharacterRange latinExtendedB = CharacterRange.define(
    "\u0180",
    "\u024F",
    // no excludes here
  );

  static final CharacterRange greek = CharacterRange.define(
    "\u0370",
    "\u03FF",
    CharacterSet()
      ..addRange("\u0378", "\u0385")
      ..addCharacters("\u0374\u0375\u0378\u0387\u038B\u038D\u03A2"),
  );

  static final CharacterRange cyrillic = CharacterRange.define(
    "\u0400",
    "\u04FF",
    CharacterSet()..addRange("\u0482", "\u0489"),
  );

  static final CharacterRange armenian = CharacterRange.define(
    "\u0530",
    "\u058F",
    CharacterSet()
      ..addCharacters("\u0530")
      ..addRange("\u0557", "\u0560")
      ..addRange("\u0588", "\u058E"),
  );

  static final CharacterRange hebrew = CharacterRange.define(
    "\u0590",
    "\u05FF",
    CharacterSet(),
  );

  static final CharacterRange arabic = CharacterRange.define(
    "\u0600",
    "\u06FF",
    CharacterSet(),
  );

  static final CharacterRange korean = CharacterRange.define(
    "\uAC00",
    "\uD7AF",
    CharacterSet(),
  );

  static final CharacterRange latin1Supplement = CharacterRange.define(
    "\u0080",
    "\u00FF",
    CharacterSet(),
  );

  static final CharacterRange chinese = CharacterRange.define(
    "\u4E00",
    "\u9FFF",
    CharacterSet(),
  );

  void extendIdentifierCharacterRanges(CharacterSet identifierCharSet) {
    final characterRanges = listAllCharacterRanges();
    for (final charRange in characterRanges) {
      identifierCharSet.addCharacters(charRange.toCharacterSet());
    }
  }

  /// Gets an array of CharacterRange representing all of the currently supported
  /// non-ASCII character ranges that can be used in identifier names.
  /// Returns an array of CharacterRange representing all of the currently supported
  /// non-ASCII character ranges that can be used in identifier names.
  static List<CharacterRange> listAllCharacterRanges() => [
    latinBasic,
    latinExtendedA,
    latinExtendedB,
    arabic,
    armenian,
    cyrillic,
    greek,
    hebrew,
    korean,
    latin1Supplement,
    chinese,
  ];

  /**
   * End CharacterRanges section.
   */

  /**
   * Begin Choices section.
   */

  bool _parsingChoice = false;

  Choice? choice() {
    var onceOnlyChoice = true;
    var bullets = interleave<String>(optionalExclude(whitespace), string("*"));

    if (bullets == null) {
      bullets = interleave<String>(optionalExclude(whitespace), string("+"));

      if (bullets == null) {
        return null;
      }

      onceOnlyChoice = false;
    }

    // Optional name for the choice
    final optionalName = parse(bracketedName) as Identifier?;

    whitespace();

    // Allow optional newline right after a choice name
    if (optionalName != null) newline();

    // Optional condition for whether the choice should be shown to the player
    final conditionExpr = parse(choiceCondition) as Expression?;

    whitespace();

    // Ordinarily we avoid parser state variables like these, since
    // nesting would require us to store them in a stack. But since you should
    // never be able to nest choices within choice content, it's fine here.
    if (_parsingChoice) {
      throw StateError(
        "Already parsing a choice - shouldn't have nested choices",
      );
    }

    _parsingChoice = true;

    ContentList? startContent;
    final startTextAndLogic = parse(mixedTextAndLogic) as List<ParsedObject>?;
    if (startTextAndLogic != null) {
      startContent = ContentList(startTextAndLogic);
    }

    ContentList? optionOnlyContent;
    ContentList? innerContent;

    // Check for a the weave style format:
    //   * "Hello[."]," he said.
    final hasWeaveStyleInlineBrackets = parseString("[") != null;
    if (hasWeaveStyleInlineBrackets) {
      endTagIfNecessary(startContent);

      final optionOnlyTextAndLogic =
          parse(mixedTextAndLogic) as List<ParsedObject>?;

      if (optionOnlyTextAndLogic != null) {
        optionOnlyContent = ContentList(optionOnlyTextAndLogic);
      }

      expect(string("]"), "closing ']' for weave-style option");

      endTagIfNecessary(optionOnlyContent);

      final innerTextAndLogic = parse(mixedTextAndLogic) as List<ParsedObject>?;
      if (innerTextAndLogic != null) {
        innerContent = ContentList(innerTextAndLogic);
      }
    }

    whitespace();

    endTagIfNecessary(innerContent ?? startContent);

    // Finally, now we know we're at the end of the main choice body, parse
    // any diverts separately.
    final diverts = parse(multiDivert) as List<ParsedObject>?;

    _parsingChoice = false;

    whitespace();

    // Completely empty choice without even an empty divert?
    final emptyContent =
        startContent == null &&
        innerContent == null &&
        optionOnlyContent == null;

    if (emptyContent && diverts == null) {
      warning(
        "Choice is completely empty. Interpretting as a default fallback choice. Add a divert arrow to remove this warning: * ->",
      );
    }

    if (startContent == null &&
        hasWeaveStyleInlineBrackets &&
        optionOnlyContent == null) {
      // * [] some text
      warning(
        "Blank choice - if you intended a default fallback choice, use the `* ->` syntax",
      );
    }

    if (innerContent == null) {
      innerContent = ContentList();
    }

    endTagIfNecessary(innerContent);

    // Normal diverts on the end of a choice - simply add to the normal content
    if (diverts != null) {
      for (final divObj in diverts) {
        // may be TunnelOnwards
        final div = castOrNull<Divert>(divObj);

        // Empty divert serves no purpose other than to say
        // "this choice is intentionally left blank"
        // (as an invisible default choice)
        if (div != null && div.isEmpty) {
          continue;
        }

        innerContent!.addContent(divObj);
      }
    }

    // Terminate main content with a newline since this is the end of the line
    // Note that this will be redundant if the diverts above definitely take
    // the flow away permanently.
    innerContent!.addContent(Text("\n"));

    // Ensure non-null ContentLists
    final finalStartContent = startContent ?? ContentList();
    final finalOptionOnlyContent = optionOnlyContent ?? ContentList();
    final finalInnerContent = innerContent!;

    final choice = Choice(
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

  Expression? choiceCondition() {
    final conditions = interleave<Expression>(
      choiceSingleCondition,
      choiceConditionsSpace,
    );

    if (conditions == null) {
      return null;
    } else if (conditions.length == 1) {
      return conditions[0];
    }

    return MultipleConditionExpression(conditions);
  }

  ParseRuleReturn choiceConditionsSpace() {
    // Both optional
    // Newline includes initial end of line whitespace
    newline();
    whitespace();

    return StringParser.parseSuccess;
  }

  Expression? choiceSingleCondition() {
    if (parseString("{") == null) {
      return null;
    }

    final condExpr =
        expect(expression, "choice condition inside { }") as Expression;

    disallowIncrement(condExpr);
    expect(string("}"), "closing '}' for choice condition");

    return condExpr;
  }

  Gather? gather() {
    final gatherDashCountObj = parse(gatherDashes) as int?;
    if (gatherDashCountObj == null) {
      return null;
    }

    final gatherDashCount = gatherDashCountObj;

    // Optional name for the gather
    final optionalName = parse(bracketedName) as Identifier?;

    final gather = Gather(optionalName, gatherDashCount);

    // Optional newline before gather's content begins
    newline();

    return gather;
  }

  int? gatherDashes() {
    whitespace();

    var gatherDashCount = 0;
    while (parseDashNotArrow() != null) {
      gatherDashCount += 1;
      whitespace();
    }

    if (gatherDashCount == 0) {
      return null;
    }

    return gatherDashCount;
  }

  ParseRuleReturn? parseDashNotArrow() {
    final ruleId = beginRule();

    if (parseString("->") == null && parseSingleCharacter() == "-") {
      return succeedRule(ruleId);
    }

    return failRule(ruleId);
  }

  Identifier? bracketedName() {
    if (parseString("(") == null) {
      return null;
    }

    whitespace();

    final name = parse(identifierWithMetadata) as Identifier?;
    if (name == null) {
      return null;
    }

    whitespace();

    expect(string(")"), "closing ')' for bracketed name");

    return name;
  }

  /**
   * End Choices section.
   */

  /**
   * Begin Conditional section.
   */

  Conditional? innerConditionalContent([Expression? initialQueryExpression]) {
    if (initialQueryExpression == null) {
      final initialQueryExpr = parse(conditionExpression) as Expression?;
      final conditional =
          parse(() => innerConditionalContent(initialQueryExpr))
              as Conditional?;

      if (conditional == null) {
        return null;
      }

      return conditional;
    }

    List<ConditionalSingleBranch>? alternatives;
    final canBeInline = initialQueryExpression != null;
    final isInline = parse(newline) == null;

    if (isInline && !canBeInline) {
      return null;
    }

    if (isInline) {
      // Inline innards
      alternatives = inlineConditionalBranches();
    } else {
      // Multiline innards
      alternatives = multilineConditionalBranches();

      if (alternatives == null) {
        // Allow single piece of content within multi-line expression, e.g.:
        // { true:
        //    Some content that isn't preceded by '-'
        // }
        if (initialQueryExpression != null) {
          final soleContent =
              statementsAtLevel(StatementLevel.innerBlock)
                  as List<ParsedObject>?;
          if (soleContent != null) {
            final soleBranch = ConditionalSingleBranch(soleContent);
            alternatives = [soleBranch];

            // Also allow a final "- else:" clause
            final elseBranch =
                parse(singleMultilineCondition) as ConditionalSingleBranch?;
            if (elseBranch != null) {
              if (!elseBranch.isElse) {
                errorWithParsedObject(
                  "Expected an '- else:' clause here rather than an extra condition",
                  elseBranch,
                );

                elseBranch.isElse = true;
              }

              alternatives.add(elseBranch);
            }
          }
        }

        // Still null?
        if (alternatives == null) {
          return null;
        }
      } else if (alternatives.length == 1 &&
          alternatives[0].isElse &&
          initialQueryExpression != null) {
        // Empty true branch - didn't get parsed, but should insert one for semantic correctness,
        // and to make sure that any evaluation stack values get tidied up correctly.
        final emptyTrueBranch = ConditionalSingleBranch(null);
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
                // Do we ALSO have a valid "else" at the end? Let's report the error there.
                final finalClause = alternatives[alternatives.length - 1];
                if (finalClause.isElse) {
                  errorWithParsedObject(
                    "Multiple 'else' cases. Can have a maximum of one, at the end.",
                    finalClause,
                  );
                } else {
                  errorWithParsedObject(
                    "'else' case in conditional should always be the final one",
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

    // TODO: Come up with water-tight error conditions... it's quite a flexible system!
    // e.g.
    //   - inline conditionals must have exactly 1 or 2 alternatives
    //   - multiline expression shouldn't have mixed existence of branch-conditions?
    if (alternatives == null) {
      return null;
    }

    for (final branch in alternatives) {
      branch.isInline = isInline;
    }

    final cond = Conditional(initialQueryExpression, alternatives);

    return cond;
  }

  List<ConditionalSingleBranch>? inlineConditionalBranches() {
    final listOfLists = interleave<List<ParsedObject>>(
      mixedTextAndLogic,
      exclude(string("|")),
      null,
      false,
    );

    if (listOfLists == null || listOfLists.isEmpty) {
      return null;
    }

    final result = <ConditionalSingleBranch>[];

    if (listOfLists.length > 2) {
      error(
        "Expected one or two alternatives separated by '|' in inline conditional",
      );
    } else {
      final trueBranch = ConditionalSingleBranch(listOfLists[0]);
      trueBranch.isTrueBranch = true;
      result.add(trueBranch);

      if (listOfLists.length > 1) {
        final elseBranch = ConditionalSingleBranch(listOfLists[1]);
        elseBranch.isElse = true;
        result.add(elseBranch);
      }
    }

    return result;
  }

  List<ConditionalSingleBranch>? multilineConditionalBranches() {
    multilineWhitespace();

    final multipleConditions =
        oneOrMore(singleMultilineCondition) as List<ConditionalSingleBranch>?;
    if (multipleConditions == null) {
      return null;
    }

    multilineWhitespace();

    return multipleConditions;
  }

  ConditionalSingleBranch? singleMultilineCondition() {
    whitespace();

    if (parseString("->") != null || parseString("-") == null) {
      return null;
    }

    whitespace();

    Expression? expr;
    final isElse = parse(elseExpression) != null;

    if (!isElse) {
      expr = parse(conditionExpression) as Expression?;
    }

    var content =
        statementsAtLevel(StatementLevel.innerBlock) as List<ParsedObject>?;
    if (expr == null && content == null) {
      error("expected content for the conditional branch following '-'");

      // Recover
      content = [Text("")];
    }

    // Allow additional multiline whitespace, if the statements were empty (valid)
    // then their surrounding multiline whitespacce needs to be handled manually.
    // e.g.
    // { x:
    //   - 1:    // intentionally left blank, but newline needs to be parsed
    //   - 2: etc
    // }
    multilineWhitespace();

    final branch = ConditionalSingleBranch(content);
    branch.ownExpression = expr;
    branch.isElse = isElse;

    return branch;
  }

  ParsedObject? conditionExpression() {
    final expr = parse(expression) as ParsedObject?;
    if (expr == null) {
      return null;
    }

    disallowIncrement(expr);

    whitespace();

    if (parseString(":") == null) {
      return null;
    }

    return expr;
  }

  ParseRuleReturn? elseExpression() {
    if (parseString("else") == null) {
      return null;
    }

    whitespace();

    if (parseString(":") == null) {
      return null;
    }

    return StringParser.parseSuccess;
  }

  /**
   * End Conditional section.
   */

  /**
   * Begin Content section.
   */

  CharacterSet? _nonTextPauseCharacters;
  CharacterSet? _nonTextEndCharacters;
  CharacterSet? _notTextEndCharactersChoice;
  CharacterSet? _notTextEndCharactersString;

  void trimEndWhitespace(
    List<ParsedObject> mixedTextAndLogicResults,
    bool terminateWithSpace,
  ) {
    // Trim whitespace from end
    if (mixedTextAndLogicResults.isNotEmpty) {
      final lastObjIdx = mixedTextAndLogicResults.length - 1;
      final lastObj = mixedTextAndLogicResults[lastObjIdx];
      if (lastObj is Text) {
        final textObj = lastObj;
        textObj.text = textObj.text.replaceAll(RegExp(r'[ \t]+$'), "");

        if (terminateWithSpace) {
          textObj.text += " ";
        } else if (textObj.text.isEmpty) {
          // No content left at all? trim the whole object
          mixedTextAndLogicResults.removeAt(lastObjIdx);

          // Recurse in case there's more whitespace
          trimEndWhitespace(mixedTextAndLogicResults, false);
        }
      }
    }
  }

  List<ParsedObject>? lineOfMixedTextAndLogic() {
    // Consume any whitespace at the start of the line
    // (Except for escaped whitespace)
    parse(whitespace);

    var result = parse(mixedTextAndLogic) as List<ParsedObject>?;

    if (result == null || result.isEmpty) {
      return null;
    }

    // Warn about accidentally writing "return" without "~"
    final firstText = result[0] as Text?;
    if (firstText != null &&
        firstText.text.isNotEmpty &&
        firstText.text.startsWith("return")) {
      warning(
        "Do you need a '~' before 'return'? If not, perhaps use a glue: <> (since it's lowercase) or rewrite somehow?",
      );
    }

    if (result.isEmpty) {
      return null;
    }

    final lastObj = result[result.length - 1];
    if (lastObj is! Divert) {
      trimEndWhitespace(result, false);
    }

    endTagIfNecessary(result);

    // If the line doens't actually contain any normal text content
    // but is in fact entirely a tag, then let's not append
    // a newline, since we want the tag (or tags) to be associated
    // with the line below rather than being completely independent.
    final lineIsPureTag =
        result.isNotEmpty && result[0] is Tag && (result[0] as Tag).isStart;

    if (!lineIsPureTag) {
      result.add(Text("\n"));
    }

    expect(endOfLine, "end of line", skipToNextLine);
    return result;
  }

  List<ParsedObject>? mixedTextAndLogic() {
    // Check for disallowed "~" within this context
    final disallowedTilde = parseObject(spaced(string("~")));
    if (disallowedTilde != null) {
      error(
        "You shouldn't use a '~' here - tildas are for logic that's on its own line. To do inline logic, use { curly braces } instead",
      );
    }

    // Either, or both interleaved
    var results =
        interleave<ParsedObject>(
              optional(contentText),
              optional(inlineLogicOrGlueOrStartTag),
            )
            as List<ParsedObject>?;

    // Terminating divert?
    // (When parsing content for the text of a choice, diverts aren't allowed.
    //  The divert on the end of the body of a choice is handled specially.)
    if (!_parsingChoice) {
      final diverts = parse(multiDivert) as List<ParsedObject>?;
      if (diverts != null) {
        // May not have had any results at all if there's *only* a divert!
        if (results == null) {
          results = [];
        }

        // End previously active tag if necessary
        endTagIfNecessary(results);

        trimEndWhitespace(results, true);

        results.addAll(diverts);
      }
    }

    if (results == null) {
      return null;
    }

    return results;
  }

  Text? contentText() => contentTextAllowingEscapeChar();

  Text? contentTextAllowingEscapeChar() {
    String? sb;

    do {
      final str = parse(contentTextNoEscape) as String?;
      final gotEscapeChar = parseString("\\") != null;

      if (gotEscapeChar || str != null) {
        if (sb == null) {
          sb = "";
        }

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
      return Text(sb);
    }

    return null;
  }

  // Content text is an unusual parse rule compared with most since it's
  // less about saying "this is is the small selection of stuff that we parse"
  // and more "we parse ANYTHING except this small selection of stuff".
  String? contentTextNoEscape() {
    // Eat through text, pausing at the following characters, and
    // attempt to parse the nonTextRule.
    // "-": possible start of divert or start of gather
    // "<": possible start of glue
    if (_nonTextPauseCharacters == null) {
      _nonTextPauseCharacters = CharacterSet("-<");
    }

    // If we hit any of these characters, we stop *immediately* without bothering to even check the nonTextRule
    // "{" for start of logic
    // "|" for mid logic branch
    if (_nonTextEndCharacters == null) {
      _nonTextEndCharacters = CharacterSet("{}|\n\r\\#");
      _notTextEndCharactersChoice = CharacterSet(_nonTextEndCharacters);
      _notTextEndCharactersChoice!.addCharacters("[]");
      _notTextEndCharactersString = CharacterSet(_nonTextEndCharacters);
      _notTextEndCharactersString!.addCharacters('"');
    }

    // When the ParseUntil pauses, check these rules in case they evaluate successfully
    ParseRule nonTextRule() =>
        oneOf([parseDivertArrow, parseThreadArrow, endOfLine, glue])!;

    CharacterSet? endChars;
    if (parsingStringExpression) {
      endChars = _notTextEndCharactersString;
    } else if (_parsingChoice) {
      endChars = _notTextEndCharactersChoice;
    } else {
      endChars = _nonTextEndCharacters;
    }

    final pureTextContent =
        parseUntil(nonTextRule, _nonTextPauseCharacters, endChars) as String?;

    if (pureTextContent != null) {
      return pureTextContent;
    }

    return null;
  }

  /**
   * End Content section.
   */

  /**
   * Begin Divert section.
   */

  List<ParsedObject>? multiDivert() {
    whitespace();

    final diverts = <ParsedObject>[];

    // Try single thread first
    final threadDivert = parse(startThread) as ParsedObject?;
    if (threadDivert != null) {
      diverts.add(threadDivert);

      return diverts;
    }

    // Normal diverts and tunnels
    final arrowsAndDiverts = interleave<ParsedObject>(
      parseDivertArrowOrTunnelOnwards,
      divertIdentifierWithArguments,
    );

    if (arrowsAndDiverts == null) {
      return null;
    }

    endTagIfNecessary(diverts);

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
        if (arrowsAndDiverts[ii] == "->->") {
          final tunnelOnwardsPlacementValid =
              ii == 0 ||
              ii == arrowsAndDiverts.length - 1 ||
              ii == arrowsAndDiverts.length - 2;

          if (!tunnelOnwardsPlacementValid) {
            error(
              "Tunnel onwards '->->' must only come at the begining or the start of a divert",
            );
          }

          final tunnelOnwards = TunnelOnwards();
          if (ii < arrowsAndDiverts.length - 1) {
            final tunnelOnwardDivert = castOrNull<Divert>(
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
        final divert = arrowsAndDiverts[ii] as Divert;
        // More to come? (further arrows) Must be tunnelling.
        if (ii < arrowsAndDiverts.length - 1) {
          divert.isTunnel = true;
        }

        diverts.add(divert);
      }
    }

    // Single -> (used for default choices)
    if (diverts.isEmpty && arrowsAndDiverts.length == 1) {
      final gatherDivert = Divert(null);
      gatherDivert.isEmpty = true;
      diverts.add(gatherDivert);

      if (!_parsingChoice) {
        error("Empty diverts (->) are only valid on choices");
      }
    }

    return diverts;
  }

  Divert? startThread() {
    whitespace();

    if (parseThreadArrow() == null) {
      return null;
    }

    whitespace();

    final divert =
        expect(
              divertIdentifierWithArguments,
              "target for new thread",
              () => Divert(null),
            )
            as Divert;

    divert.isThread = true;

    return divert;
  }

  Divert? divertIdentifierWithArguments() {
    whitespace();

    final targetComponents =
        parse(dotSeparatedDivertPathComponents) as List<Identifier>?;

    if (targetComponents == null) {
      return null;
    }

    whitespace();

    final optionalArguments =
        parse(expressionFunctionCallArguments) as List<Expression>?;

    whitespace();

    final targetPath = Path(targetComponents);

    return Divert(targetPath, optionalArguments);
  }

  Divert? singleDivert() {
    final diverts = parse(multiDivert) as List<ParsedObject>?;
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
    if (singleDivert is TunnelOnwards) {
      return null;
    }

    final divert = diverts[0] as Divert;
    if (divert.isTunnel) {
      return null;
    }

    return divert;
  }

  List<Identifier>? dotSeparatedDivertPathComponents() =>
      interleave<Identifier>(
        spaced(identifierWithMetadata),
        exclude(string(".")),
      );

  String? parseDivertArrowOrTunnelOnwards() {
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

  String? parseDivertArrow() => parseString("->");

  String? parseThreadArrow() => parseString("<-");

  /**
   * End Divert section.
   */

  /**
   * Begin Expressions section.
   */

  final List<InfixOperator> _binaryOperators = [];
  int _maxBinaryOpLength = 0;

  ParsedObject? tempDeclarationOrAssignment() {
    whitespace();

    final isNewDeclaration = parseTempKeyword();

    whitespace();

    Identifier? varIdentifier;
    if (isNewDeclaration) {
      varIdentifier =
          expect(identifierWithMetadata, "variable name") as Identifier;
    } else {
      varIdentifier = parse(identifierWithMetadata) as Identifier?;
    }

    if (varIdentifier == null) {
      return null;
    }

    whitespace();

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
        expect(expression, "value expression to be assigned") as Expression;

    if (isIncrement || isDecrement) {
      final result = IncDecExpression(
        varIdentifier,
        assignedExpression,
        isIncrement,
      );
      return result;
    }

    final result = VariableAssignment(
      variableIdentifier: varIdentifier,
      assignedExpression: assignedExpression,
      isTemporaryNewDeclaration: isNewDeclaration,
    );

    return result;
  }

  void disallowIncrement(ParsedObject expr) {
    if (expr is IncDecExpression) {
      error(
        "Can't use increment/decrement here. It can only be used on a ~ line",
      );
    }
  }

  bool parseTempKeyword() {
    final ruleId = beginRule();

    if (parse(identifier) == "temp") {
      succeedRule(ruleId);
      return true;
    }

    failRule(ruleId);
    return false;
  }

  ReturnType? returnStatement() {
    whitespace();

    final returnOrDone = parse(identifier) as String?;
    if (returnOrDone != "return") {
      return null;
    }

    whitespace();

    final expr = parse(expression) as Expression?;

    final returnObj = ReturnType(expr);

    return returnObj;
  }

  // Pratt Parser
  // aka "Top down operator precedence parser"
  // http://journal.stuffwithstuff.com/2011/03/19/pratt-parsers-expression-parsing-made-easy/
  // Algorithm overview:
  // The two types of precedence are handled in two different ways:
  //   ((((a . b) . c) . d) . e)			#1
  //   (a . (b . (c . (d . e))))			#2
  // Where #1 is automatically handled by successive loops within the main 'while' in this function,
  // so long as continuing operators have lower (or equal) precedence (e.g. imagine some series of "*"s then "+" above.
  // ...and #2 is handled by recursion of the right hand term in the binary expression parser.
  // (see link for advice on how to extend for postfix and mixfix operators)
  Expression? expression([int minimumPrecedence = 0]) {
    whitespace();

    // First parse a unary expression e.g. "-a" or parethensised "(1 + 2)"
    var expr = expressionUnary();
    if (expr == null) {
      return null;
    }

    whitespace();

    // Attempt to parse (possibly multiple) continuing infix expressions (e.g. 1 + 2 + 3)
    while (true) {
      final ruleId = beginRule();

      // Operator
      final infixOp = parseInfixOperator();
      if (infixOp != null && infixOp.precedence > minimumPrecedence) {
        // Expect right hand side of operator
        final expectationMessage = "right side of '${infixOp.type}' expression";
        final multiaryExpr =
            expect(
                  () => expressionInfixRight(expr, infixOp),
                  expectationMessage,
                )
                as Expression?;

        if (multiaryExpr == null) {
          // Fail for operator and right-hand side of multiary expression
          failRule(ruleId);

          return null;
        }

        expr = succeedRule(ruleId, multiaryExpr) as Expression;

        continue;
      }

      failRule(ruleId);
      break;
    }

    whitespace();

    return expr;
  }

  Expression? expressionUnary() {
    // Divert target is a special case - it can't have any other operators
    // applied to it, and we also want to check for it first so that we don't
    // confuse "->" for subtraction.
    final divertTarget = parse(expressionDivertTarget) as Expression?;
    if (divertTarget != null) {
      return divertTarget;
    }

    String? prefixOp = oneOf([string("-"), string("!")]) as String?;

    // Don't parse like the string rules above, in case its actually
    // a variable that simply starts with "not", e.g. "notable".
    // This rule uses the Identifier rule, which will scan as much text
    // as possible before returning.
    if (prefixOp == null) {
      prefixOp = parse(expressionNot) as String?;
    }

    whitespace();

    // - Since we allow numbers at the start of variable names, variable names are checked before literals
    // - Function calls before variable names in case we see parentheses
    var expr =
        oneOf([
              expressionList,
              expressionParen,
              expressionFunctionCall,
              expressionVariableName,
              expressionLiteral,
            ])
            as Expression?;

    // Only recurse immediately if we have one of the (usually optional) unary ops
    if (expr == null && prefixOp != null) {
      expr = expressionUnary();
    }

    if (expr == null) {
      return null;
    } else if (prefixOp != null) {
      expr = UnaryExpression.withInner(expr, prefixOp) as Expression;
    }

    whitespace();

    final postfixOp = oneOf([string("++"), string("--")]) as String?;

    if (postfixOp != null) {
      final isInc = postfixOp == "++";

      if (expr is! VariableReference) {
        error("can only increment and decrement variables, but saw '$expr'.");

        // Drop down and succeed without the increment after reporting error
      } else {
        final varRef = expr as VariableReference;
        expr = IncDecExpression(varRef.identifier, isInc);
      }
    }

    return expr;
  }

  String? expressionNot() {
    final id = identifier() as String?;
    if (id == "not") {
      return id;
    }

    return null;
  }

  Expression expressionLiteral() =>
      oneOf([expressionFloat, expressionInt, expressionBool, expressionString])
          as Expression;

  Expression? expressionDivertTarget() {
    whitespace();

    final divert = parse(singleDivert) as Divert?;
    if (divert == null || (divert != null && divert.isThread)) {
      return null;
    }

    whitespace();

    return DivertTarget(divert);
  }

  NumberExpression? expressionInt() {
    final intOrNull = parseInt() as int?;
    if (intOrNull == null) {
      return null;
    }

    return NumberExpression(intOrNull, "int");
  }

  NumberExpression? expressionFloat() {
    final floatOrNull = parseFloat() as double?;
    if (floatOrNull == null) {
      return null;
    }

    return NumberExpression(floatOrNull, "float");
  }

  StringExpression? expressionString() {
    final openQuote = parseString('"');
    if (openQuote == null) {
      return null;
    }

    // Set custom parser state flag so that within the text parser,
    // it knows to treat the quote character (") as an end character
    parsingStringExpression = true;

    var textAndLogic = parse(mixedTextAndLogic) as List<ParsedObject>?;

    expect(string('"'), "close quote for string expression");

    parsingStringExpression = false;

    if (textAndLogic == null) {
      textAndLogic = [Text("")];
    } else if (textAndLogic.any((c) => c is Divert)) {
      error("String expressions cannot contain diverts (->)");
    }

    return StringExpression(textAndLogic);
  }

  NumberExpression? expressionBool() {
    final id = parse(identifier) as String?;
    if (id == "true") {
      return NumberExpression(true, "bool");
    } else if (id == "false") {
      return NumberExpression(false, "bool");
    }

    return null;
  }

  Expression? expressionFunctionCall() {
    final iden = parse(identifierWithMetadata) as Identifier?;
    if (iden == null) {
      return null;
    }

    whitespace();

    final args = parse(expressionFunctionCallArguments) as List<Expression>?;
    if (args == null) {
      return null;
    }

    return FunctionCall(iden, args);
  }

  List<Expression>? expressionFunctionCallArguments() {
    if (parseString("(") == null) {
      return null;
    }

    // "Exclude" requires the rule to succeed, but causes actual comma string to be excluded from the list of results
    final commas = exclude(string(","));
    var args = interleave<Expression>(expression, commas) as List<Expression>?;
    if (args == null) {
      args = [];
    }

    whitespace();

    expect(string(")"), "closing ')' for function call");

    return args;
  }

  Expression? expressionVariableName() {
    final path = interleave<Identifier>(
      identifierWithMetadata,
      exclude(spaced(string("."))),
    );

    if (path == null || Story.isReservedKeyword(path[0].name)) {
      return null;
    }

    return VariableReference(path);
  }

  Expression? expressionParen() {
    if (parseString("(") == null) {
      return null;
    }

    final innerExpr = parse(expression) as Expression?;
    if (innerExpr == null) {
      return null;
    }

    whitespace();

    expect(string(")"), "closing parenthesis ')' for expression");

    return innerExpr;
  }

  Expression? expressionInfixRight(Expression? left, InfixOperator op) {
    if (left == null) {
      return null;
    }

    whitespace();

    final right = parse(() => expression(op.precedence)) as Expression?;
    if (right != null) {
      // We assume that the character we use for the operator's type is the same
      // as that used internally by e.g. Runtime.Expression.Add, Runtime.Expression.Multiply etc
      final expr = BinaryExpression(left, right, op.type);
      return expr;
    }

    return null;
  }

  InfixOperator? parseInfixOperator() {
    for (final op in _binaryOperators) {
      final ruleId = beginRule();

      if (parseString(op.type) != null) {
        if (op.requireWhitespace) {
          if (whitespace() == null) {
            failRule(ruleId);

            continue;
          }
        }

        return succeedRule(ruleId, op) as InfixOperator;
      }

      failRule(ruleId);
    }

    return null;
  }

  ParsedList? expressionList() {
    whitespace();

    if (parseString("(") == null) {
      return null;
    }

    whitespace();

    // When list has:
    //  - 0 elements (null list) - this is okay, it's an empty list: "()"
    //  - 1 element - it could be confused for a single non-list related
    //    identifier expression in brackets, but this is a useless thing
    //    to do, so we reserve that syntax for a list with one item.
    //  - 2 or more elements - normal!
    final memberNamesRaw = separatedList(listMember, spaced(string(",")));
    final memberNames = memberNamesRaw != null
        ? memberNamesRaw.cast<Identifier>()
        : <Identifier>[];

    whitespace();

    // May have failed to parse the inner list - the parentheses may
    // be for a normal expression
    if (parseString(")") == null) {
      return null;
    }
    return ParsedList(memberNames);
  }

  Identifier? listMember() {
    whitespace();

    var identifier = parse(identifierWithMetadata) as Identifier?;
    if (identifier == null) {
      return null;
    }

    final dot = parseString(".");
    if (dot != null) {
      final identifier2 =
          expect(
                identifierWithMetadata,
                "element name within the set $identifier",
              )
              as Identifier;

      identifier.name += ".${identifier2.name}";
    }

    whitespace();

    return identifier;
  }

  void registerExpressionOperators() {
    // These will be tried in order, so we need "<=" before "<"
    // for correctness

    registerBinaryOperator("&&", 1);
    registerBinaryOperator("||", 1);
    registerBinaryOperator("and", 1, true);
    registerBinaryOperator("or", 1, true);
    registerBinaryOperator("==", 2);
    registerBinaryOperator(">=", 2);
    registerBinaryOperator("<=", 2);
    registerBinaryOperator("<", 2);
    registerBinaryOperator(">", 2);
    registerBinaryOperator("!=", 2);

    // (apples, oranges) + cabbages has (oranges, cabbages) === true
    registerBinaryOperator("?", 3);
    registerBinaryOperator("has", 3, true);
    registerBinaryOperator("!?", 3);
    registerBinaryOperator("hasnt", 3, true);
    registerBinaryOperator("^", 3);

    registerBinaryOperator("+", 4);
    registerBinaryOperator("-", 5);
    registerBinaryOperator("*", 6);
    registerBinaryOperator("/", 7);

    registerBinaryOperator("%", 8);
    registerBinaryOperator("mod", 8, true);
  }

  void registerBinaryOperator(
    String op,
    int precedence, [
    bool requireWhitespace = false,
  ]) {
    final infix = InfixOperator(
      type: op,
      precedence: precedence,
      requireWhitespace: requireWhitespace,
    );
    _binaryOperators.add(infix);
    _maxBinaryOpLength = _maxBinaryOpLength > op.length
        ? _maxBinaryOpLength
        : op.length;
  }

  /**
   * End Expressions section.
   */

  /**
   * Begin Include section.
   */

  IncludedFile? includeStatement() {
    whitespace();

    if (parseString("INCLUDE") == null) {
      return null;
    }

    whitespace();

    var filename =
        expect(
              () => parseUntilCharactersFromString("\n\r"),
              "filename for include statement",
            )
            as String;

    filename = filename.replaceAll(RegExp(r'[ \t]+$'), "");

    // Working directory should already have been set up relative to the root ink file.
    final fullFilename = fileHandler.resolveInkFilename(filename, _filename);

    if (filenameIsAlreadyOpen(fullFilename)) {
      error("Recursive INCLUDE detected: '$fullFilename' is already open.");
      parseUntilCharactersFromString("\r\n");
      return IncludedFile(null);
    } else {
      addOpenFilename(fullFilename);
    }

    Story? includedStory;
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
      final parser = InkParser(
        includedString,
        filename,
        _externalErrorHandler,
        _rootParser,
        fileHandler,
      );

      includedStory = parser.parseStory();
    }

    removeOpenFilename(fullFilename);

    // Return valid IncludedFile object even if there were errors when parsing.
    // We don't want to attempt to re-parse the include line as something else,
    // and we want to include the bits that *are* valid, so we don't generate
    // more errors than necessary.
    return IncludedFile(includedStory);
  }

  bool filenameIsAlreadyOpen(String fullFilename) =>
      _rootParser._openFilenames.contains(fullFilename);

  void addOpenFilename(String fullFilename) {
    _rootParser._openFilenames.add(fullFilename);
  }

  void removeOpenFilename(String fullFilename) {
    _rootParser._openFilenames.remove(fullFilename);
  }

  /**
   * End Include section.
   */

  /**
   * Begin Knot section.
   */

  Knot? knotDefinition() {
    final knotDecl = parse(knotDeclaration) as FlowDecl?;
    if (knotDecl == null) {
      return null;
    }

    expect(endOfLine, "end of line after knot name definition", skipToNextLine);

    List<ParsedObject> innerKnotStatements() =>
        statementsAtLevel(StatementLevel.knot) as List<ParsedObject>;

    final content =
        expect(
              innerKnotStatements,
              "at least one line within the knot",
              knotStitchNoContentRecoveryRule,
            )
            as List<ParsedObject>;

    return Knot(knotDecl.name, content, knotDecl.args, knotDecl.isFunction);
  }

  FlowDecl? knotDeclaration() {
    whitespace();

    if (knotTitleEquals() == null) {
      return null;
    }

    whitespace();

    final identifier = parse(identifierWithMetadata) as Identifier?;
    Identifier? knotName;

    final isFunc = identifier?.name == "function";
    if (isFunc) {
      expect(whitespace, "whitespace after the 'function' keyword");

      knotName = parse(identifierWithMetadata) as Identifier?;
    } else {
      knotName = identifier;
    }

    if (knotName == null) {
      error("Expected the name of the ${isFunc ? "function" : "knot"}");
      knotName = Identifier(""); // prevent later null ref
    }

    whitespace();

    final parameterNames = parse(bracketedKnotDeclArguments) as List<Argument>?;

    whitespace();

    // Optional equals after name
    parse(knotTitleEquals);

    return FlowDecl(
      name: knotName,
      args: parameterNames ?? [],
      isFunction: isFunc,
    );
  }

  String? knotTitleEquals() {
    // 2+ "=" starts a knot
    final multiEquals = parseCharactersFromString("=");
    if (multiEquals == null || multiEquals.length <= 1) {
      return null;
    }

    return multiEquals;
  }

  ParseRuleReturn stitchDefinition() {
    final decl = parse(stitchDeclaration) as FlowDecl?;
    if (decl == null) {
      return null;
    }

    expect(endOfLine, "end of line after stitch name", skipToNextLine);

    List<ParsedObject> innerStitchStatements() =>
        statementsAtLevel(StatementLevel.stitch) as List<ParsedObject>;

    final content =
        expect(
              innerStitchStatements,
              "at least one line within the stitch",
              knotStitchNoContentRecoveryRule,
            )
            as List<ParsedObject>;

    return Stitch(decl.name, content, decl.args, decl.isFunction);
  }

  FlowDecl? stitchDeclaration() {
    whitespace();

    // Single "=" to define a stitch
    if (parseString("=") == null) {
      return null;
    }

    // If there's more than one "=", that's actually a knot definition (or divert), so this rule should fail
    if (parseString("=") != null) {
      return null;
    }

    whitespace();

    // Stitches aren't allowed to be functions, but we parse it anyway and report the error later
    final isFunc = parseString("function") != null;
    if (isFunc) {
      whitespace();
    }

    final stitchName = parse(identifierWithMetadata) as Identifier?;
    if (stitchName == null) {
      return null;
    }

    whitespace();

    final flowArgs = parse(bracketedKnotDeclArguments) as List<Argument>?;

    whitespace();

    return FlowDecl(name: stitchName, args: flowArgs ?? [], isFunction: isFunc);
  }

  ParseRuleReturn knotStitchNoContentRecoveryRule() {
    // Jump ahead to the next knot or the end of the file
    parseUntil(knotDeclaration, CharacterSet("="), null);

    final recoveredFlowContent = [Text("<ERROR IN FLOW>")];

    return recoveredFlowContent;
  }

  List<Argument>? bracketedKnotDeclArguments() {
    if (parseString("(") == null) {
      return null;
    }

    var flowArguments = interleave<Argument>(
      spaced(flowDeclArgument),
      exclude(string(",")),
    );

    expect(string(")"), "closing ')' for parameter list");

    // If no parameters, create an empty list so that this method is type safe and
    // doesn't attempt to return the ParseSuccess object
    if (flowArguments == null) {
      flowArguments = [];
    }

    return flowArguments;
  }

  Argument? flowDeclArgument() {
    // Possible forms:
    //  name
    //  -> name      (variable divert target argument
    //  ref name
    //  ref -> name  (variable divert target by reference)
    final firstIden = parse(identifierWithMetadata) as Identifier?;
    whitespace();

    final divertArrow = parseDivertArrow();

    whitespace();

    final secondIden = parse(identifierWithMetadata) as Identifier?;

    if (firstIden == null && secondIden == null) {
      return null;
    }

    final flowArg = Argument();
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

  ExternalDeclaration? externalDeclaration() {
    whitespace();

    final external = parse(identifierWithMetadata) as Identifier?;
    if (external == null || external.name != "EXTERNAL") {
      return null;
    }

    whitespace();

    final funcIdentifier =
        (expect(identifierWithMetadata, "name of external function")
            as Identifier?) ??
        Identifier("");

    whitespace();

    var parameterNames =
        expect(
              bracketedKnotDeclArguments,
              "declaration of arguments for EXTERNAL, even if empty, i.e. 'EXTERNAL ${funcIdentifier.name}()'",
            )
            as List<Argument>?;

    if (parameterNames == null) {
      parameterNames = [];
    }

    final argNames = parameterNames
        .map((arg) => arg.identifier?.name)
        .where((name) => name != null)
        .cast<String>()
        .toList();

    return ExternalDeclaration(funcIdentifier, argNames);
  }

  /**
   * End Knot section.
   */

  /**
   * Start Logic section.
   */

  CharacterSet? _identifierCharSet;

  CharacterSet get identifierCharSet {
    if (_identifierCharSet == null) {
      _identifierCharSet = CharacterSet()
        ..addRange("A", "Z")
        ..addRange("a", "z")
        ..addRange("0", "9")
        ..add("_");

      // Enable non-ASCII characters for story identifiers.
      extendIdentifierCharacterRanges(_identifierCharSet!);
    }

    return _identifierCharSet!;
  }

  ParsedObject? logicLine() {
    whitespace();

    if (parseString("~") == null) {
      return null;
    }

    whitespace();

    // Some example lines we need to be able to distinguish between:
    // ~ temp x = 5  -- var decl + assign
    // ~ temp x      -- var decl
    // ~ x = 5       -- var assign
    // ~ x           -- expr (not var decl or assign)
    // ~ f()         -- expr
    // We don't treat variable decl/assign as an expression since we don't want an assignment
    // to have a return value, or to be used in compound expressions.
    ParseRuleReturn afterTilde() =>
        oneOf([returnStatement, tempDeclarationOrAssignment, expression])!;

    var result =
        expect(afterTilde, "expression after '~'", skipToNextLine)
            as ParsedObject?;

    // Prevent further errors, already reported expected expression and have skipped to next line.
    if (result == null) {
      return ContentList();
    }

    // Parse all expressions, but tell the writer off if they did something useless like:
    //  ~ 5 + 4
    // And even:
    //  ~ false && myFunction()
    // ...since it's bad practice, and won't do what they expect if
    // they're expecting C's lazy evaluation.
    if (result is Expression &&
        !(result is FunctionCall || result is IncDecExpression)) {
      error(
        "Logic following a '~' can't be that type of expression. It can only be something like:\n\t~ return\n\t~ var x = blah\n\t~ x++\n\t~ myFunction()",
      );
    }

    // Line is pure function call? e.g.
    //  ~ f()
    // Add extra pop to make sure we tidy up after ourselves.
    // We no longer need anything on the evaluation stack.
    final funCall = castOrNull<FunctionCall>(result);
    if (funCall != null) {
      funCall.shouldPopReturnedValue = true;
    }

    // If the expression contains a function call, then it could produce a text side effect,
    // in which case it needs a newline on the end. e.g.
    //  ~ printMyName()
    //  ~ x = 1 + returnAValueAndAlsoPrintStuff()
    // If no text gets printed, then the extra newline will have to be culled later.
    // Multiple newlines on the output will be removed, so there will be no "leak" for
    // long running calculations. It's disappointingly messy though :-/
    if (result.find<FunctionCall>(FunctionCall) != null) {
      result = ContentList([result], [Text("\n")]);
    }

    expect(endOfLine, "end of line", skipToNextLine);
    return result;
  }

  ParsedObject? variableDeclaration() {
    whitespace();

    final id = parse(identifier) as String?;
    if (id != "VAR") {
      return null;
    }

    whitespace();

    final varName =
        expect(identifierWithMetadata, "variable name") as Identifier;

    whitespace();

    expect(
      string("="),
      "the '=' for an assignment of a value, e.g. '= 5' (initial values are mandatory)",
    );

    whitespace();

    final definition = expect(expression, "initial value for ") as Expression;

    final expr = definition;

    if (expr != null) {
      final check =
          expr is NumberExpression ||
          expr is StringExpression ||
          expr is DivertTarget ||
          expr is VariableReference ||
          expr is ParsedList;

      if (!check) {
        error(
          "initial value for a variable must be a number, constant, list or divert target",
        );
      }

      if (parse(listElementDefinitionSeparator) != null) {
        error(
          "Unexpected ','. If you're trying to declare a new list, use the LIST keyword, not VAR",
        );
      } else if (expr is StringExpression) {
        // Ensure string expressions are simple
        final strExpr = expr as StringExpression;
        if (!strExpr.isSingleString) {
          error("Constant strings cannot contain any logic.");
        }
      }

      final result = VariableAssignment(
        assignedExpression: expr,
        isGlobalDeclaration: true,
        variableIdentifier: varName,
      );

      return result;
    }

    return null;
  }

  VariableAssignment? listDeclaration() {
    whitespace();

    final id = parse(identifier) as String?;
    if (id != "LIST") {
      return null;
    }

    whitespace();

    final varName = expect(identifierWithMetadata, "list name") as Identifier;

    whitespace();

    expect(string("="), "the '=' for an assignment of the list definition");

    whitespace();

    final definition =
        expect(listDefinition, "list item names") as ListDefinition;

    if (definition != null) {
      definition.identifier = Identifier(varName.name);
      return VariableAssignment(
        variableIdentifier: varName,
        listDef: definition,
      );
    }

    return null;
  }

  ListDefinition? listDefinition() {
    anyWhitespace();

    final allElements =
        separatedList(listElementDefinition, listElementDefinitionSeparator)
            as List<ListElementDefinition>?;

    if (allElements == null) {
      return null;
    }

    return ListDefinition(allElements);
  }

  String? listElementDefinitionSeparator() {
    anyWhitespace();

    if (parseString(",") == null) {
      return null;
    }

    anyWhitespace();

    return ",";
  }

  ListElementDefinition? listElementDefinition() {
    final inInitialList = parseString("(") != null;
    var needsToCloseParen = inInitialList;

    whitespace();

    final name = parse(identifierWithMetadata) as Identifier?;
    if (name == null) {
      return null;
    }

    whitespace();

    if (inInitialList) {
      if (parseString(")") != null) {
        needsToCloseParen = false;
        whitespace();
      }
    }

    int? elementValue;
    if (parseString("=") != null) {
      whitespace();

      final elementValueNum =
          expect(expressionInt, "value to be assigned to list item")
              as NumberExpression;

      if (elementValueNum != null) {
        elementValue = elementValueNum.value as int;
      }

      if (needsToCloseParen) {
        whitespace();

        if (parseString(")") != null) {
          needsToCloseParen = false;
        }
      }
    }

    if (needsToCloseParen) {
      error("Expected closing ')'");
    }

    return ListElementDefinition(name, inInitialList, elementValue);
  }

  ParsedObject? constDeclaration() {
    whitespace();

    final id = parse(identifier) as String?;
    if (id != "CONST") {
      return null;
    }

    whitespace();

    final varName =
        expect(identifierWithMetadata, "constant name") as Identifier;

    whitespace();

    expect(
      string("="),
      "the '=' for an assignment of a value, e.g. '= 5' (initial values are mandatory)",
    );

    whitespace();

    final expr = expect(expression, "initial value for ") as Expression;

    final check =
        expr is NumberExpression ||
        expr is DivertTarget ||
        expr is StringExpression;

    if (!check) {
      error("initial value for a constant must be a number or divert target");
    } else if (expr is StringExpression) {
      // Ensure string expressions are simple
      final strExpr = expr as StringExpression;
      if (!strExpr.isSingleString) {
        error("Constant strings cannot contain any logic.");
      }
    }

    final result = ConstantDeclaration(varName, expr);

    return result;
  }

  ParsedObject inlineLogicOrGlueOrStartTag() =>
      oneOf([inlineLogic, glue, startTag]) as ParsedObject;

  Glue? glue() {
    // Don't want to parse whitespace, since it might be important
    // surrounding the glue.
    final glueStr = parseString("<>");
    if (glueStr != null) {
      return Glue(RuntimeGlue());
    }

    return null;
  }

  ParsedObject? inlineLogic() {
    if (parseString("{") == null) {
      return null;
    }

    final wasParsingString = parsingStringExpression;
    final wasTagActive = tagActive;

    whitespace();

    final logic =
        expect(
              innerLogic,
              "some kind of logic, conditional or sequence within braces: { ... }",
            )
            as ParsedObject?;

    if (logic == null) {
      parsingStringExpression = wasParsingString;
      return null;
    }

    disallowIncrement(logic);

    var contentList = castOrNull<ContentList>(logic);
    if (contentList == null) {
      contentList = ContentList([logic]);
    }

    whitespace();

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
    if (!wasTagActive) endTagIfNecessary(contentList);

    return contentList;
  }

  ParsedObject? innerLogic() {
    whitespace();

    // Explicitly try the combinations of inner logic
    // that could potentially have conflicts first.

    // Explicit sequence annotation?
    final explicitSeqType =
        parseObject(sequenceTypeAnnotation) as SequenceType?;

    if (explicitSeqType != null) {
      final contentLists =
          expect(
                innerSequenceObjects,
                "sequence elements (for cycle/stoping etc)",
              )
              as List<ContentList>?;

      if (contentLists == null) {
        return null;
      }

      return Sequence(contentLists, explicitSeqType);
    }

    // Conditional with expression?
    final initialQueryExpression = parse(conditionExpression) as Expression?;
    if (initialQueryExpression != null) {
      final conditional =
          expect(
                () => innerConditionalContent(initialQueryExpression),
                "conditional content following query",
              )
              as Conditional?;

      return conditional;
    }

    // Now try to evaluate each of the "full" rules in turn
    final rules = <ParseRule>[
      // Conditional still necessary, since you can have a multi-line conditional
      // without an initial query expression:
      // {
      //   - true:  this is true
      //   - false: this is false
      // }
      () => innerConditionalContent(),
      innerSequence,
      innerExpression,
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
        if (peek(spaced(string("}"))) == null) {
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

  ParsedObject innerExpression() {
    final expr = parse(expression) as Expression?;
    if (expr != null) {
      expr.outputWhenComplete = true;
    }

    return expr!;
  }

  Identifier? identifierWithMetadata() {
    final id = identifier() as String?;
    if (id == null) {
      return null;
    }
    return Identifier(id);
  }

  // Note: we allow identifiers that start with a number,
  // but not if they *only* comprise numbers
  String? identifier() {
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

  /**
   * End Logic section.
   */

  /**
   * Begin Sequences section.
   */

  CharacterSet _sequenceTypeSymbols = CharacterSet("!&~\$");

  Sequence? innerSequence() {
    whitespace();

    // Default sequence type
    var seqType = SequenceType.stopping;

    // Optional explicit sequence type
    final parsedSeqType = parse(sequenceTypeAnnotation) as SequenceType?;

    if (parsedSeqType != null) {
      seqType = parsedSeqType;
    }

    final contentLists = parse(innerSequenceObjects) as List<ContentList>?;
    if (contentLists == null || contentLists.length <= 1) {
      return null;
    }

    return Sequence(contentLists, seqType);
  }

  ParseRuleReturn? sequenceTypeAnnotation() {
    var annotation = parse(sequenceTypeSymbolAnnotation) as SequenceType?;

    if (annotation == null) {
      annotation = parse(sequenceTypeWordAnnotation) as SequenceType?;
    }

    if (annotation == null) {
      return null;
    }

    switch (annotation) {
      case SequenceType.once:
      case SequenceType.cycle:
      case SequenceType.stopping:
      case SequenceType.shuffle:
        break;
      default:
        // Check for combined types
        if ((annotation.value & SequenceType.shuffle.value) != 0 &&
            (annotation.value & SequenceType.stopping.value) != 0) {
          break;
        } else if ((annotation.value & SequenceType.shuffle.value) != 0 &&
            (annotation.value & SequenceType.once.value) != 0) {
          break;
        } else {
          error("Sequence type combination not supported: $annotation");
          return SequenceType.stopping;
        }
    }

    return annotation;
  }

  ParseRuleReturn? sequenceTypeSymbolAnnotation() {
    if (_sequenceTypeSymbols == null) {
      _sequenceTypeSymbols = CharacterSet("!&~\$ ");
    }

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
          sequenceType |= SequenceType.once.value;
          break;
        case "&":
          sequenceType |= SequenceType.cycle.value;
          break;
        case "~":
          sequenceType |= SequenceType.shuffle.value;
          break;
        case "\$":
          sequenceType |= SequenceType.stopping.value;
          break;
      }
    }

    if (sequenceType == 0) {
      return null;
    }

    return SequenceType.values.firstWhere((e) => e.value == sequenceType);
  }

  ParseRuleReturn? sequenceTypeWordAnnotation() {
    final sequenceTypes = interleave<SequenceType?>(
      sequenceTypeSingleWord,
      exclude(whitespace),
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

    return SequenceType.values.firstWhere(
      (e) => e.value == combinedSequenceType,
    );
  }

  SequenceType? sequenceTypeSingleWord() {
    SequenceType? seqType;

    final word = parse(identifierWithMetadata) as Identifier?;

    if (word != null) {
      switch (word.name) {
        case "once":
          seqType = SequenceType.once;
          break;
        case "cycle":
          seqType = SequenceType.cycle;
          break;
        case "shuffle":
          seqType = SequenceType.shuffle;
          break;
        case "stopping":
          seqType = SequenceType.stopping;
          break;
      }
    }

    if (seqType == null) {
      return null;
    }

    return seqType;
  }

  List<ContentList>? innerSequenceObjects() {
    final multiline = parse(newline) != null;

    List<ContentList>? result;
    if (multiline) {
      result = parse(innerMultilineSequenceObjects) as List<ContentList>?;
    } else {
      result = parse(innerInlineSequenceObjects) as List<ContentList>?;
    }

    return result;
  }

  List<ContentList>? innerInlineSequenceObjects() {
    final interleavedContentAndPipes = interleave<ParsedObject>(
      optional(mixedTextAndLogic),
      string("|"),
      null,
      false,
    );

    if (interleavedContentAndPipes == null) {
      return null;
    }

    final result = <ContentList>[];

    // The content and pipes won't necessarily be perfectly interleaved in the sense that
    // the content can be missing, but in that case it's intended that there's blank content.
    var justHadContent = false;
    for (final contentOrPipe in interleavedContentAndPipes) {
      // Pipe/separator
      if (contentOrPipe == "|") {
        // Expected content, saw pipe - need blank content now
        if (!justHadContent) {
          // Add blank content
          result.add(ContentList());
        }

        justHadContent = false;
      } else {
        // Real content
        final content = contentOrPipe as List<ParsedObject>?;
        if (content == null) {
          error(
            "Expected content, but got $contentOrPipe (this is an ink compiler bug!)",
          );
        } else {
          result.add(ContentList(content));
        }

        justHadContent = true;
      }
    }

    // Ended in a pipe? Need to insert final blank content
    if (!justHadContent) {
      result.add(ContentList());
    }

    return result;
  }

  List<ContentList>? innerMultilineSequenceObjects() {
    multilineWhitespace();

    final contentLists =
        oneOrMore(singleMultilineSequenceElement) as List<ContentList>?;
    if (contentLists == null) {
      return null;
    }

    return contentLists;
  }

  ContentList? singleMultilineSequenceElement() {
    whitespace();

    // Make sure we're not accidentally parsing a divert
    if (parseString("->") != null) {
      return null;
    }

    if (parseString("-") == null) {
      return null;
    }

    whitespace();

    var content =
        statementsAtLevel(StatementLevel.innerBlock) as List<ParsedObject>?;

    if (content == null) {
      multilineWhitespace();
    } else {
      // Add newline at the start of each branch
      content.insert(0, Text("\n"));
    }

    return ContentList(content);
  }

  /**
   * End Sequences section.
   */

  /**
   * Begin Statements section.
   */

  List<List<ParseRule>> _statementRulesAtLevel = [];
  List<List<ParseRule>> _statementBreakRulesAtLevel = [];

  List<ParsedObject> statementsAtLevel(StatementLevel level) {
    // Check for error: Should not be allowed gather dashes within an inner block
    if (level == StatementLevel.innerBlock) {
      final badGatherDashCount = parse(gatherDashes) as ParsedObject?;
      if (badGatherDashCount != null) {
        error(
          "You can't use a gather (the dashes) within the { curly braces } context. For multi-line sequences and conditions, you should only use one dash.",
        );
      }
    }

    return interleave<ParsedObject>(
          optional(multilineWhitespace),
          () => statementAtLevel(level),
          () => statementsBreakForLevel(level),
        )
        as List<ParsedObject>;
  }

  ParsedObject statementAtLevel(StatementLevel level) {
    final rulesAtLevel = _statementRulesAtLevel[level.index];
    final statement = oneOf(rulesAtLevel) as ParsedObject;

    // For some statements, allow them to parse, but create errors, since
    // writers may think they can use the statement, so it's useful to have
    // the error message.
    if (level == StatementLevel.top) {
      if (statement is ReturnType) {
        error("should not have return statement outside of a knot");
      }
    }

    return statement;
  }

  ParseRuleReturn? statementsBreakForLevel(StatementLevel level) {
    whitespace();

    final breakRules = _statementBreakRulesAtLevel[level.index];
    final breakRuleResult = oneOf(breakRules);
    if (breakRuleResult == null) {
      return null;
    }

    return breakRuleResult;
  }

  void generateStatementLevelRules() {
    final levels = StatementLevel.values;

    _statementRulesAtLevel = List.generate(levels.length, (_) => []);
    _statementBreakRulesAtLevel = List.generate(levels.length, (_) => []);

    for (final level in levels) {
      final rulesAtLevel = <ParseRule>[];
      final breakingRules = <ParseRule>[];

      // Diverts can go anywhere
      rulesAtLevel.add(line(multiDivert));

      // Knots can only be parsed at Top/Global scope
      if (level.index >= StatementLevel.top.index) {
        rulesAtLevel.add(knotDefinition);
      }

      rulesAtLevel.add(line(choice));
      rulesAtLevel.add(line(authorWarning));

      // Gather lines would be confused with multi-line block separators, like
      // within a multi-line if statement
      if (level.index > StatementLevel.innerBlock.index) {
        rulesAtLevel.add(gather);
      }

      // Stitches (and gathers) can (currently) only go in Knots and top level
      if (level.index >= StatementLevel.knot.index) {
        rulesAtLevel.add(stitchDefinition);
      }

      // Global variable declarations can go anywhere
      rulesAtLevel.add(line(listDeclaration));
      rulesAtLevel.add(line(variableDeclaration));
      rulesAtLevel.add(line(constDeclaration));
      rulesAtLevel.add(line(externalDeclaration));

      // Global include can go anywhere
      rulesAtLevel.add(line(includeStatement));

      // Normal logic / text can go anywhere
      rulesAtLevel.add(logicLine);
      rulesAtLevel.add(lineOfMixedTextAndLogic);

      // --------
      // Breaking rules

      // Break current knot with a new knot
      if (level.index <= StatementLevel.knot.index) {
        breakingRules.add(knotDeclaration);
      }

      // Break current stitch with a new stitch
      if (level.index <= StatementLevel.stitch.index) {
        breakingRules.add(stitchDeclaration);
      }

      // Breaking an inner block (like a multi-line condition statement)
      if (level.index <= StatementLevel.innerBlock.index) {
        breakingRules.add(parseDashNotArrow);
        breakingRules.add(string("}"));
      }

      _statementRulesAtLevel[level.index] = rulesAtLevel;
      _statementBreakRulesAtLevel[level.index] = breakingRules;
    }
  }

  ParseRuleReturn skipToNextLine() {
    parseUntilCharactersFromString("\n\r");
    parseNewline();

    return StringParser.parseSuccess;
  }

  // Modifier to turn a rule into one that expects a newline on the end.
  // e.g. anywhere you can use "MixedTextAndLogic" as a rule, you can use
  // "Line(MixedTextAndLogic)" to specify that it expects a newline afterwards.
  ParseRule line(ParseRule inlineRule) {
    return () {
      final result = parseObject(inlineRule);
      if (result == null) {
        return null;
      }

      expect(endOfLine, "end of line", skipToNextLine);

      return result;
    };
  }

  /**
   * End Statements section.
   */

  /**
   * Begin Tags section.
   */

  ParsedObject? startTag() {
    whitespace();

    if (parseString("#") == null) {
      return null;
    }

    if (parsingStringExpression) {
      error(
        "Tags aren't allowed inside of strings. Please use \\# if you want a hash symbol.",
      );
    }

    ParsedObject? result;
    if (tagActive) {
      final contentList = ContentList();
      contentList.addContent(Tag(false));
      contentList.addContent(Tag(true));
      result = contentList;
    } else {
      result = Tag(true);
    }
    tagActive = true;

    whitespace();

    return result;
  }

  void endTagIfNecessary(dynamic outputContentList) {
    if (tagActive) {
      if (outputContentList != null) {
        if (outputContentList is ContentList) {
          outputContentList.addContent(Tag(false));
        } else if (outputContentList is List<ParsedObject>) {
          outputContentList.add(Tag(false));
        }
      }
      tagActive = false;
    }
  }

  /**
   * End Tags section.
   */

  /**
   * Begin Whitespace section.
   */

  final CharacterSet _inlineWhitespaceChars = CharacterSet(" \t");

  // Handles both newline and endOfFile
  ParseRuleReturn? endOfLine() => oneOf([newline, endOfFile]);

  // Allow whitespace before the actual newline
  ParseRuleReturn? newline() {
    whitespace();

    final gotNewline = parseNewline() != null;

    // Optional \r, definite \n to support Windows (\r\n) and Mac/Unix (\n)

    if (!gotNewline) {
      return null;
    }

    return StringParser.parseSuccess;
  }

  ParseRuleReturn? endOfFile() {
    whitespace();

    if (!endOfInput) return null;

    return StringParser.parseSuccess;
  }

  // General purpose space, returns N-count newlines (fails if no newlines)
  ParseRuleReturn? multilineWhitespace() {
    final newlines = oneOrMore(newline);
    if (newlines == null) {
      return null;
    }

    // Use content field of Token to say how many newlines there were
    // (in most circumstances it's unimportant)
    final numNewlines = newlines.length;
    if (numNewlines >= 1) {
      return StringParser.parseSuccess;
    }

    return null;
  }

  ParseRuleReturn? whitespace() {
    final doneParsed = parseCharactersFromCharSet(_inlineWhitespaceChars);

    if (doneParsed != null) {
      return StringParser.parseSuccess;
    }

    return null;
  }

  ParseRule spaced(ParseRule rule) {
    return () {
      whitespace();

      final result = parseObject(rule);
      if (result == null) {
        return null;
      }

      whitespace();

      return result;
    };
  }

  ParseRuleReturn? anyWhitespace() {
    var anyWhitespace = false;

    while (oneOf([whitespace, multilineWhitespace]) != null) {
      anyWhitespace = true;
    }

    return anyWhitespace ? StringParser.parseSuccess : null;
  }

  ParseRuleReturn multiSpaced(ParseRule rule) {
    return () {
      anyWhitespace();

      final result = parseObject(rule);
      if (result == null) {
        return null;
      }

      anyWhitespace();

      return result;
    }();
  }

  // Helper method for error reporting
  @override
  void errorWithParsedObject(
    String message,
    ParsedObject obj, [
    bool isWarning = false,
  ]) {
    obj.error(message, null, isWarning);
  }

  /**
   * End Whitespace section.
   */
}
