import 'package:test/test.dart';
import 'package:inkdart/inkdart.dart';
import 'package:inkdart/src/compiler/compiler.dart';
import 'package:inkdart/src/compiler/parser/comment_eliminator.dart';
import 'package:inkdart/src/compiler/parser/character_range.dart';
import 'package:inkdart/src/compiler/parser/character_set.dart';
import 'package:inkdart/src/compiler/parser/string_parser/string_parser.dart';
import 'package:inkdart/src/runtime_engine/path.dart';
import 'package:inkdart/src/runtime_engine/error.dart';
import 'package:inkdart/src/compiler/parser/parsed_hierarchy/story.dart';
import 'package:inkdart/src/compiler/i_file_handler.dart';
import 'package:inkdart/src/compiler/file_handler/posix_file_handler.dart';

//----------------------------
// INSTANCE VARIABLES

// Global test state - will be set per test
_TestState? _testState;

// Helper to get decimal separator (using '.' for consistency in tests)
String get _decimalSeparator => '.';

//----------------------------
// TEST METHODS

void main() {
  // Run tests in both Normal and JsonRoundTrip modes
  for (final mode in [_TestMode.normal, _TestMode.jsonRoundTrip]) {
    final modeName = mode == _TestMode.normal ? 'Normal' : 'JsonRoundTrip';

    group('Ink Reference Implementation Tests ($modeName)', () {
      setUp(() {
        _testState = _TestState(mode);
      });

      test('TestArgumentNameCollisions', () {
        _compileStringWithoutRuntime("""
VAR global_var = 5

~ pass_divert(-> knot_name)
{variable_param_test(10)}

=== function aTarget() ===
   ~ return true

=== function pass_divert(aTarget) ===
    Should be a divert target, but is a read count:- {aTarget}

=== function variable_param_test(global_var) ===
    ~ return global_var

=== knot_name ===
    -> END
""", testingErrors: true);

        expect(_testState!.errorMessages.length, equals(2));
        expect(_hadError("name has already been used for a function"), isTrue);
        expect(_hadError("name has already been used for a var"), isTrue);
      });

      test('TestArgumentShouldntConflictWithGatherElsewhere', () {
        // Testing that there are no errors only
        _compileStringWithoutRuntime("""
== knot ==
- (x) -> DONE

== function f(x) ==
Nothing
""");
      });

      test('TestArithmetic', () {
        final story = _compileString("""
{ 2 * 3 + 5 * 6 }
{8 mod 3}
{13 % 5}
{ 7 / 3 }
{ 7 / 3.0 }
{ 10 - 2 }
{ 2 * (5-1) }
""", mode: _testState!.mode);

        expect(
          _continueMaximally(story),
          equals(
            "36\n2\n3\n2\n2$_decimalSeparator"
            "3333333\n8\n8\n",
          ),
        );
      });

      test('TestBasicStringLiterals', () {
        final story = _compileString("""
VAR x = "Hello world 1"
{x}
Hello {"world"} 2.
""", mode: _testState!.mode);
        expect(
          _continueMaximally(story),
          equals("Hello world 1\nHello world 2.\n"),
        );
      });

      test('TestBasicTunnel', () {
        final story = _compileString("""
-> f ->
<> world

== f ==
Hello
->->
""", mode: _testState!.mode);

        expect(story.continue_(), equals("Hello world\n"));
      });

      test('TestBlanksInInlineSequences', () {
        final storyStr =
            """
1. -> seq1 ->
2. -> seq1 ->
3. -> seq1 ->
4. -> seq1 ->
\\---
1. -> seq2 ->
2. -> seq2 ->
3. -> seq2 ->
\\---
1. -> seq3 ->
2. -> seq3 ->
3. -> seq3 ->
\\---
1. -> seq4 ->
2. -> seq4 ->
3. -> seq4 ->

== seq1 ==
{a||b}
->->

== seq2 ==
{|a}
->->

== seq3 ==
{a|}
->->

== seq4 ==
{|}
->->"""
                .replaceAll("\r", "");

        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(
          _continueMaximally(story).replaceAll("\r", ""),
          equals(
            """1. a
2.
3. b
4. b
---
1.
2. a
3. a
---
1. a
2.
3.
---
1.
2.
3.
"""
                .replaceAll("\r", ""),
          ),
        );
      });

      test('TestAllSequenceTypes', () {
        final storyStr = """
~ SEED_RANDOM(1)

Once: {f_once()} {f_once()} {f_once()} {f_once()}
Stopping: {f_stopping()} {f_stopping()} {f_stopping()} {f_stopping()}
Default: {f_default()} {f_default()} {f_default()} {f_default()}
Cycle: {f_cycle()} {f_cycle()} {f_cycle()} {f_cycle()}
Shuffle: {f_shuffle()} {f_shuffle()} {f_shuffle()} {f_shuffle()}
Shuffle stopping: {f_shuffle_stopping()} {f_shuffle_stopping()} {f_shuffle_stopping()} {f_shuffle_stopping()}
Shuffle once: {f_shuffle_once()} {f_shuffle_once()} {f_shuffle_once()} {f_shuffle_once()}

== function f_once ==
{once:
    - one
    - two
}

== function f_stopping ==
{stopping:
    - one
    - two
}

== function f_default ==
{one|two}

== function f_cycle ==
{cycle:
    - one
    - two
}

== function f_shuffle ==
{shuffle:
    - one
    - two
}

== function f_shuffle_stopping ==
{stopping shuffle:
    - one
    - two
    - final
}

== function f_shuffle_once ==
{shuffle once:
    - one
    - two
}
                """;

        final story = _compileString(storyStr, mode: _testState!.mode);
        // Note: The shuffle sequence outputs differ from the C# reference
        // implementation because Dart's Random class uses a different PRNG
        // algorithm than C#'s System.Random.
        // However, the behavior is still correct and deterministic (same seed
        // produces same output). The non-shuffle sequences (once, stopping,
        // default, cycle) match C# exactly since they don't use random number
        // generation.
        expect(
          _continueMaximally(story),
          equals(
            "Once: one two\nStopping: one two two two\nDefault: one two two two\nCycle: one two one two\nShuffle: two one one two\nShuffle stopping: two one final final\nShuffle once: one two\n",
          ),
        );
      });

      test('TestCallStackEvaluation', () {
        final storyStr = """
                   { six() + two() }
                    -> END

                === function six
                    ~ return four() + two()

                === function four
                    ~ return two() + two()

                === function two
                    ~ return 2
                """;

        final story = _compileString(storyStr, mode: _testState!.mode);
        expect(story.continue_(), equals("8\n"));
      });

      test('TestChoiceCount', () {
        final story = _compileString("""
<- choices
{ CHOICE_COUNT() }

= end
-> END

= choices
* one -> end
* two -> end
""", mode: _testState!.mode);

        expect(story.continue_(), equals("2\n"));
      });

      test('TestChoiceDivertsToDone', () {
        final story = _compileString(
          "* choice -> DONE",
          mode: _testState!.mode,
        );

        story.continue_();

        expect(story.currentChoices.length, equals(1));
        story.chooseChoiceIndex(0);

        expect(story.continue_(), equals("choice"));
      });

      test('TestChoiceWithBracketsOnly', () {
        final storyStr = "*   [Option]\n    Text";

        final story = _compileString(storyStr, mode: _testState!.mode);
        story.continue_();

        expect(story.currentChoices.length, equals(1));
        expect(story.currentChoices[0].text, equals("Option"));

        story.chooseChoiceIndex(0);

        expect(story.continue_(), equals("Text\n"));
      });

      test('TestCommentEliminator', () {
        final testContent = """A// C
A /* C */ A

A * A * /* * C *// A/*
C C C

*/""";

        final p = CompilerCommentEliminator(testContent);
        final result = p.process();

        final expected = "A\nA  A\n\nA * A * / A\n\n\n";

        expect(
          result.replaceAll("\r", ""),
          equals(expected.replaceAll("\r", "")),
        ); // Windows peculiarity
      });

      test('TestCommentEliminatorMixedNewlines', () {
        final testContent =
            "A B\nC D // comment\nA B\r\nC D // comment\r\n/* block comment\r\nsecond line\r\n */ ";

        final p = CompilerCommentEliminator(testContent);
        final result = p.process();

        final expected = "A B\nC D \nA B\nC D \n\n\n ";

        expect(result, equals(expected));
      });

      test('TestCompareDivertTargets', () {
        final storyStr = """
VAR to_one = -> one
VAR to_two = -> two

{to_one == to_two:same knot|different knot}
{to_one == to_one:same knot|different knot}
{to_two == to_two:same knot|different knot}
{ -> one == -> two:same knot|different knot}
{ -> one == to_one:same knot|different knot}
{ to_one == -> one:same knot|different knot}

== one
    One
    -> DONE

=== two
    Two
    -> DONE""";

        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(
          _continueMaximally(story),
          equals(
            "different knot\nsame knot\nsame knot\ndifferent knot\nsame knot\nsame knot\n",
          ),
        );
      });

      test('TestComplexTunnels', () {
        final story = _compileString("""
-> one (1) -> two (2) ->
three (3)

== one(num) ==
one ({num})
-> oneAndAHalf (1.5) ->
->->

== oneAndAHalf(num) ==
one and a half ({num})
->->

== two (num) ==
two ({num})
->->
""", mode: _testState!.mode);

        expect(
          _continueMaximally(story),
          equals(
            "one (1)\none and a half (1$_decimalSeparator"
            "5)\ntwo (2)\nthree (3)\n",
          ),
        );
      });

      test('TestConditionalChoiceInWeave', () {
        final storyStr = """
- start
 {
    - true: * [go to a stitch] -> a_stitch
 }
- gather should be seen
-> DONE

= a_stitch
    result
    -> END
                """;

        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(
          _continueMaximally(story),
          equals("start\ngather should be seen\n"),
        );
        expect(story.currentChoices.length, equals(1));

        story.chooseChoiceIndex(0);

        expect(story.continue_(), equals("result\n"));
      });

      test('TestConditionalChoiceInWeave2', () {
        final storyStr = """
- first gather
    * [option 1]
    * [option 2]
- the main gather
{false:
    * unreachable option -> END
}
- bottom gather""";

        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(story.continue_(), equals("first gather\n"));

        expect(story.currentChoices.length, equals(2));

        story.chooseChoiceIndex(0);

        expect(
          _continueMaximally(story),
          equals("the main gather\nbottom gather\n"),
        );
        expect(story.currentChoices.length, equals(0));
      });

      test('TestConditionalChoices', () {
        final storyStr = """
* { true } { false } not displayed
* { true } { true }
  { true and true }  one
* { false } not displayed
* (name) { true } two
* { true }
  { true }
  three
* { true }
  four
                """;

        final story = _compileString(storyStr, mode: _testState!.mode);
        _continueMaximally(story);

        expect(story.currentChoices.length, equals(4));
        expect(story.currentChoices[0].text, equals("one"));
        expect(story.currentChoices[1].text, equals("two"));
        expect(story.currentChoices[2].text, equals("three"));
        expect(story.currentChoices[3].text, equals("four"));
      });

      test('TestConditionals', () {
        final storyStr = """
{false:not true|true}
{
   - 4 > 5: not true
   - 5 > 4: true
}
{ 2*2 > 3:
   - true
   - not true
}
{
   - 1 > 3: not true
   - { 2+2 == 4:
        - true
        - not true
   }
}
{ 2*3:
   - 1+7: not true
   - 9: not true
   - 1+1+1+3: true
   - 9-3: also true but not printed
}
{ true:
    great
    right?
}
                """;

        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(
          _continueMaximally(story),
          equals("true\ntrue\ntrue\ntrue\ntrue\ngreat\nright?\n"),
        );
      });

      test('TestConst', () {
        final story = _compileString("""
VAR x = c

CONST c = 5

{x}
""", mode: _testState!.mode);
        expect(story.continue_(), equals("5\n"));
      });

      test('TestDefaultChoices', () {
        final story = _compileString("""
 - (start)
 * [Choice 1]
 * [Choice 2]
 * {false} Impossible choice
 * -> default
 - After choice
 -> start

== default ==
This is default.
-> DONE
""", mode: _testState!.mode);

        expect(story.continue_(), equals(""));
        expect(story.currentChoices.length, equals(2));

        story.chooseChoiceIndex(0);
        expect(story.continue_(), equals("After choice\n"));

        expect(story.currentChoices.length, equals(1));

        story.chooseChoiceIndex(0);
        expect(
          _continueMaximally(story),
          equals("After choice\nThis is default.\n"),
        );
      });

      test('TestDefaultSimpleGather', () {
        final story = _compileString("""
* ->
- x
-> DONE""", mode: _testState!.mode);

        expect(story.continue_(), equals("x\n"));
      });

      test('TestDivertInConditional', () {
        final storyStr = """
=== intro
= top
    { main: -> done }
    -> END
= main
    -> top
= done
    -> END
                """;

        final story = _compileString(storyStr, mode: _testState!.mode);
        expect(_continueMaximally(story), equals(""));
      });

      test('TestDivertNotFoundError', () {
        _compileStringWithoutRuntime("""
-> knot

== knot ==
Knot.
-> next
""", testingErrors: true);

        expect(_hadError("not found"), isTrue);
      });

      test('TestDivertToWeavePoints', () {
        final storyStr = """
-> knot.stitch.gather

== knot ==
= stitch
- hello
    * (choice) test
        choice content
- (gather)
  gather

  {stopping:
    - -> knot.stitch.choice
    - second time round
  }

-> END
                """;

        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(
          _continueMaximally(story),
          equals("gather\ntest\nchoice content\ngather\nsecond time round\n"),
        );
      });

      test('TestElseBranches', () {
        final storyStr = """
VAR x = 3

{
    - x == 1: one
    - x == 2: two
    - else: other
}

{
    - x == 1: one
    - x == 2: two
    - other
}

{ x == 4:
  - The main clause
  - else: other
}

{ x == 4:
  The main clause
- else:
  other
}
                """;

        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(
          _continueMaximally(story),
          equals("other\nother\nother\nother\n"),
        );
      });

      test('TestEmpty', () {
        final story = _compileString("", mode: _testState!.mode);

        expect(story.currentText, equals(""));
      });

      test('TestEmptyChoice', () {
        int warningCount = 0;
        final compiler = Compiler(
          "*",
          CompilerOptions(
            errorHandler: (String message, InkErrorType type) {
              if (type == InkErrorType.warning) {
                warningCount++;
                expect(message.contains("completely empty"), isTrue);
              } else {
                fail("Shouldn't have had any errors");
              }
            },
          ),
        );

        compiler.compile();

        expect(warningCount, equals(1));
      });

      test('TestEmptyMultilineConditionalBranch', () {
        final story = _compileString("""
{ 3:
    - 3:
    - 4:
        txt
}
""", mode: _testState!.mode);

        expect(story.continue_(), equals(""));
      });

      test('TestAllSwitchBranchesFailIsClean', () {
        final story = _compileString("""
{ 1:
    - 2: x
    - 3: y
}
        """, mode: _testState!.mode);

        story.continue_();

        expect(story.state.evaluationStack.length, equals(0));
      });

      test('TestTrivialCondition', () {
        final story = _compileString("""
{
- false:
   beep
}
                """, mode: _testState!.mode);

        story.continue_();
      });

      test('TestEmptySequenceContent', () {
        final story = _compileString("""
-> thing ->
-> thing ->
-> thing ->
-> thing ->
-> thing ->
Done.

== thing ==
{once:
  - Wait for it....
  -
  -
  -  Surprise!
}
->->
""", mode: _testState!.mode);
        expect(
          _continueMaximally(story),
          equals("Wait for it....\nSurprise!\nDone.\n"),
        );
      });

      test('TestEnd', () {
        final story = _compileString("""
hello
-> END
world
-> END
""", mode: _testState!.mode);

        expect(_continueMaximally(story), equals("hello\n"));
      });

      test('TestEnd2', () {
        final story = _compileString("""
-> test

== test ==
hello
-> END
world
-> END
""", mode: _testState!.mode);

        expect(_continueMaximally(story), equals("hello\n"));
      });

      test('TestEndOfContent', () {
        var story = _compileString(
          "Hello world",
          testingErrors: true,
          mode: _testState!.mode,
        );
        _continueMaximally(story);
        expect(_hadError(), isFalse);

        story = _compileString(
          "== test ==\nContent\n-> END",
          mode: _testState!.mode,
        );
        _continueMaximally(story);

        // Should have runtime error due to running out of content
        // (needs a -> END)
        story = _compileString(
          "== test ==\nContent",
          testingErrors: true,
          mode: _testState!.mode,
        );
        _continueMaximally(story);
        expect(_hadWarning(), isTrue);

        // Should have warning that there's no "-> END"
        _compileStringWithoutRuntime(
          "== test ==\nContent",
          testingErrors: true,
        );
        expect(_hadError(), isFalse);
        expect(_hadWarning(), isTrue);

        _compileStringWithoutRuntime(
          "== test ==\n~return",
          testingErrors: true,
        );
        expect(
          _hadError(
            "Return statements can only be used in knots that are declared as functions",
          ),
          isTrue,
        );

        _compileStringWithoutRuntime(
          "== function test ==\n-> END",
          testingErrors: true,
        );
        expect(_hadError("Functions may not contain diverts"), isTrue);
      });

      test('TestEscapeCharacter', () {
        final storyStr = "{true:this is a '\\|' character|this isn't}";

        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(_continueMaximally(story), equals("this is a '|' character\n"));
      });

      test('TestExternalBinding', () {
        final story = _compileString("""
EXTERNAL message(x)
EXTERNAL multiply(x,y)
EXTERNAL times(i,str)
~ message("hello world")
{multiply(5.0, 3)}
{times(3, "knock ")}
""", mode: _testState!.mode);
        String? message;

        story.bindExternalFunction("message", (List<dynamic> args) {
          message = "MESSAGE: ${args[0]}";
        });

        story.bindExternalFunction("multiply", (List<dynamic> args) {
          return (args[0] as double) * (args[1] as int);
        });

        story.bindExternalFunction("times", (List<dynamic> args) {
          final numberOfTimes = args[0] as int;
          final str = args[1] as String;
          String result = "";
          for (int i = 0; i < numberOfTimes; i++) {
            result += str;
          }
          return result;
        });

        expect(story.continue_(), equals("15\n"));

        expect(story.continue_(), equals("knock knock knock\n"));

        expect(message, equals("MESSAGE: hello world"));
      });

      test('TestLookupSafeOrNot', () {
        final story = _compileString("""
EXTERNAL myAction()

One
~ myAction()
Two
""", mode: _testState!.mode);

        // Lookahead SAFE - should get multiple calls to the ext function,
        // one for lookahead on first line, one "for real" on second line.
        int callCount = 0;
        story.bindExternalFunction("myAction", (List<dynamic> args) {
          callCount++;
        }, lookaheadSafe: true);

        _continueMaximally(story);
        expect(callCount, equals(2));

        // Lookahead UNSAFE - when it sees the function, it should break out
        // early
        // and stop lookahead, making sure that the action is only called for
        // the second line.
        callCount = 0;
        story.resetState();
        story.unbindExternalFunction("myAction");
        story.bindExternalFunction("myAction", (List<dynamic> args) {
          callCount++;
        }, lookaheadSafe: false);

        _continueMaximally(story);
        expect(callCount, equals(1));

        // Lookahead SAFE but breaks glue intentionally
        final storyWithPostGlue = _compileString("""
EXTERNAL myAction()

One
~ myAction()
<> Two
""", mode: _testState!.mode);

        storyWithPostGlue.bindExternalFunction(
          "myAction",
          (List<dynamic> args) {},
        );
        final result = _continueMaximally(storyWithPostGlue);
        expect(result, equals("One\nTwo\n"));
      });

      test('TestFactorialByReference', () {
        final storyStr = """
VAR result = 0
~ factorialByRef(result, 5)
{ result }

== function factorialByRef(ref r, n) ==
{ r == 0:
    ~ r = 1
}
{ n > 1:
    ~ r = r * n
    ~ factorialByRef(r, n-1)
}
~ return
""";

        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(_continueMaximally(story), equals("120\n"));
      });

      test('TestFactorialRecursive', () {
        final storyStr = """
{ factorial(5) }

== function factorial(n) ==
 { n == 1:
    ~ return 1
 - else:
    ~ return (n * factorial(n-1))
 }
""";

        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(_continueMaximally(story), equals("120\n"));
      });

      test('TestFunctionCallRestrictions', () {
        _compileStringWithoutRuntime("""
// Allowed to do this
~ myFunc()

// Not allowed to to this
~ aKnot()

// Not allowed to do this
-> myFunc

== function myFunc ==
This is a function.
~ return

== aKnot ==
This is a normal knot.
-> END
""", testingErrors: true);

        expect(_testState!.errorMessages.length, equals(2));
        expect(
          _testState!.errorMessages[0].contains(
            "hasn't been marked as a function",
          ),
          isTrue,
        );
        expect(
          _testState!.errorMessages[1].contains(
            "can only be called as a function",
          ),
          isTrue,
        );
      });

      test('TestFunctionPurityChecks', () {
        _compileStringWithoutRuntime("""
-> test

== test ==
~ myFunc()
= function myBadInnerFunc
Not allowed!
~ return

== function myFunc ==
Hello world
* a choice
* another choice
-
-> myFunc
= testStitch
    This is a stitch
~ return
""", testingErrors: true);

        expect(_testState!.errorMessages.length, equals(7));
        expect(
          _testState!.errorMessages[0].contains(
            "Return statements can only be used in knots that",
          ),
          isTrue,
        );
        expect(
          _testState!.errorMessages[1].contains("Functions cannot be stitches"),
          isTrue,
        );
        expect(
          _testState!.errorMessages[2].contains(
            "Functions may not contain stitches",
          ),
          isTrue,
        );
        expect(
          _testState!.errorMessages[3].contains(
            "Functions may not contain diverts",
          ),
          isTrue,
        );
        expect(
          _testState!.errorMessages[4].contains(
            "Functions may not contain choices",
          ),
          isTrue,
        );
        expect(
          _testState!.errorMessages[5].contains(
            "Functions may not contain choices",
          ),
          isTrue,
        );
        expect(
          _testState!.errorMessages[6].contains(
            "Return statements can only be used in knots that",
          ),
          isTrue,
        );
      });

      test('TestDisallowEmptyDiverts', () {
        _compileStringWithoutRuntime("->", testingErrors: true);

        expect(
          _hadError("Empty diverts (->) are only valid on choices"),
          isTrue,
        );
      });

      test('TestGatherChoiceSameLine', () {
        final storyStr = "- * hello\n- * world";

        final story = _compileString(storyStr, mode: _testState!.mode);
        story.continue_();

        expect(story.currentChoices[0].text, equals("hello"));

        story.chooseChoiceIndex(0);
        story.continue_();

        expect(story.currentChoices[0].text, equals("world"));
      });

      test('TestGatherReadCountWithInitialSequence', () {
        final story = _compileString("""
- (opts)
{test:seen test}
- (test)
{ -> opts |}
""", mode: _testState!.mode);

        expect(story.continue_(), equals("seen test\n"));
      });

      test('TestHasReadOnChoice', () {
        final storyStr = """
* { not test } visible choice
* { test } visible choice

== test ==
-> END
                """;

        final story = _compileString(storyStr, mode: _testState!.mode);
        _continueMaximally(story);

        expect(story.currentChoices.length, equals(1));
        expect(story.currentChoices[0].text, equals("visible choice"));
      });

      test('TestHelloWorld', () {
        final story = _compileString("Hello world", mode: _testState!.mode);
        expect(story.continue_(), equals("Hello world\n"));
      });

      test('TestIdentifersCanStartWithNumbers', () {
        final story = _compileString("""
-> 2tests
== 2tests ==
~ temp 512x2 = 512 * 2
~ temp 512x2p2 = 512x2 + 2
512x2 = {512x2}
512x2p2 = {512x2p2}
-> DONE
""", mode: _testState!.mode);

        expect(
          _continueMaximally(story),
          equals("512x2 = 1024\n512x2p2 = 1026\n"),
        );
      });

      test('TestImplicitInlineGlue', () {
        final story = _compileString("""
I have {five()} eggs.

== function five ==
{false:
    Don't print this
}
five
""", mode: _testState!.mode);

        expect(story.continue_(), equals("I have five eggs.\n"));
      });

      test('TestImplicitInlineGlueB', () {
        final story = _compileString("""
A {f():B}
X

=== function f() ===
{true:
    ~ return false
}
""", mode: _testState!.mode);

        expect(_continueMaximally(story), equals("A\nX\n"));
      });

      test('TestImplicitInlineGlueC', () {
        final story = _compileString("""
A
{f():X}
C

=== function f()
{ true:
    ~ return false
}
""", mode: _testState!.mode);

        expect(_continueMaximally(story), equals("A\nC\n"));
      });

      test('TestInclude', () {
        final storyStr = """
INCLUDE test_included_file.ink
  INCLUDE test_included_file2.ink

This is the main file.
                """;

        final fileHandler = PosixFileHandler('test/from_ink/inkfiles');
        final story = _compileString(
          storyStr,
          mode: _testState!.mode,
          fileHandler: fileHandler,
        );
        expect(
          _continueMaximally(story),
          equals(
            "This is include 1.\nThis is include 2.\nThis is the main file.\n",
          ),
        );
      });

      test('TestIncrement', () {
        final story = _compileString("""
VAR x = 5
~ x++
{x}

~ x--
{x}
""", mode: _testState!.mode);

        expect(_continueMaximally(story), equals("6\n5\n"));
      });

      test('TestKnotDotGather', () {
        final story = _compileString("""
-> knot
=== knot
-> knot.gather
- (gather) g
-> DONE""", mode: _testState!.mode);

        expect(story.continue_(), equals("g\n"));
      });

      // Although VAR and CONST declarations are parsed as being
      // part of the knot, they're extracted, so that the null
      // termination detection shouldn't see this as a loose end.
      test('TestKnotTerminationSkipsGlobalObjects', () {
        _compileStringWithoutRuntime("""
=== stuff ===
-> END

VAR X = 1
CONST Y = 2
""", testingErrors: true);

        expect(_testState!.warningMessages.length, equals(0));
      });

      test('TestLooseEnds', () {
        _compileStringWithoutRuntime("""No loose ends in main content.

== knot1 ==
* loose end choice
* loose end
	on second line of choice

== knot2 ==
* A
* B
TODO: Fix loose ends but don't warn

== knot3 ==
Loose end when there's no weave

== knot4 ==
{true:
    {false:
        Ignore loose end when there's a divert
        in a conditional.
        -> knot4
	}
}
        """, testingErrors: true);

        expect(_testState!.warningMessages.length, equals(3));
        expect(_hadWarning("line 4: Apparent loose end"), isTrue);
        expect(_hadWarning("line 6: Apparent loose end"), isTrue);
        expect(_hadWarning("line 14: Apparent loose end"), isTrue);
        expect(_testState!.authorMessages.length, equals(1));
      });

      test('TestKnotThreadInteraction', () {
        final story = _compileString("""
-> knot
=== knot
    <- threadB
    -> tunnel ->
    THE END
    -> END

=== tunnel
    - blah blah
    * wigwag
    - ->->

=== threadB
    *   option
    -   something
        -> DONE
""", mode: _testState!.mode);

        expect(_continueMaximally(story), equals("blah blah\n"));

        expect(story.currentChoices.length, equals(2));
        expect(
          story.currentChoices[0].text?.contains("option") ?? false,
          isTrue,
        );
        expect(
          story.currentChoices[1].text?.contains("wigwag") ?? false,
          isTrue,
        );

        story.chooseChoiceIndex(1);
        expect(story.continue_(), equals("wigwag\n"));
        expect(story.continue_(), equals("THE END\n"));
      });

      test('TestKnotThreadInteraction2', () {
        final story = _compileString("""
-> knot
=== knot
    <- threadA
    When should this get printed?
    -> DONE

=== threadA
    -> tunnel ->
    Finishing thread.
    -> DONE

=== tunnel
    -   I'm in a tunnel
    *   I'm an option
    -   ->->

""", mode: _testState!.mode);

        expect(
          _continueMaximally(story),
          equals("I'm in a tunnel\nWhen should this get printed?\n"),
        );
        expect(story.currentChoices.length, equals(1));
        expect(story.currentChoices[0].text, equals("I'm an option"));

        story.chooseChoiceIndex(0);
        expect(
          _continueMaximally(story),
          equals("I'm an option\nFinishing thread.\n"),
        );
      });

      test('TestLeadingNewlineMultilineSequence', () {
        final story = _compileString("""
{stopping:

- a line after an empty line
- blah
}
""", mode: _testState!.mode);

        expect(story.continue_(), equals("a line after an empty line\n"));
      });

      test('TestLiteralUnary', () {
        final story = _compileString("""
VAR negativeLiteral = -1
VAR negativeLiteral2 = not not false
VAR negativeLiteral3 = !(0)

{negativeLiteral}
{negativeLiteral2}
{negativeLiteral3}
""", mode: _testState!.mode);
        expect(_continueMaximally(story), equals("-1\nfalse\ntrue\n"));
      });

      test('TestLogicInChoices', () {
        final story = _compileString("""
* 'Hello {name()}[, your name is {name()}.'],' I said, knowing full well that his name was {name()}.
-> DONE

== function name ==
Joe
""", mode: _testState!.mode);

        _continueMaximally(story);

        expect(
          story.currentChoices[0].text,
          equals("'Hello Joe, your name is Joe.'"),
        );
        story.chooseChoiceIndex(0);

        expect(
          _continueMaximally(story),
          equals(
            "'Hello Joe,' I said, knowing full well that his name was Joe.\n",
          ),
        );
      });

      test('TestMultipleConstantReferences', () {
        final story = _compileString("""
CONST CONST_STR = "ConstantString"
VAR varStr = CONST_STR
{varStr == CONST_STR:success}
""", mode: _testState!.mode);

        expect(story.continue_(), equals("success\n"));
      });

      test('TestMultiThread', () {
        final story = _compileString("""
-> start
== start ==
-> tunnel ->
The end
-> END

== tunnel ==
<- place1
<- place2
-> DONE

== place1 ==
This is place 1.
* choice in place 1
- ->->

== place2 ==
This is place 2.
* choice in place 2
- ->->
""", mode: _testState!.mode);
        expect(
          _continueMaximally(story),
          equals("This is place 1.\nThis is place 2.\n"),
        );

        story.chooseChoiceIndex(0);
        expect(
          _continueMaximally(story),
          equals("choice in place 1\nThe end\n"),
        );
      });

      test('TestNestedInclude', () {
        final storyStr = """
INCLUDE test_included_file3.ink

This is the main file

-> knot_in_2
                """;

        final fileHandler = PosixFileHandler('test/from_ink/inkfiles');
        final story = _compileString(
          storyStr,
          mode: _testState!.mode,
          fileHandler: fileHandler,
        );
        expect(
          _continueMaximally(story),
          equals(
            "The value of a variable in test file 2 is 5.\nThis is the main file\nThe value when accessed from knot_in_2 is 5.\n",
          ),
        );
      });

      test('TestNestedPassByReference', () {
        final storyStr = """
VAR globalVal = 5

{globalVal}

~ squaresquare(globalVal)

{globalVal}

== function squaresquare(ref x) ==
 {square(x)} {square(x)}
 ~ return

== function square(ref x) ==
 ~ x = x * x
 ~ return
""";

        final story = _compileString(storyStr, mode: _testState!.mode);

        // Bloody whitespace
        expect(_continueMaximally(story), equals("5\n625\n"));
      });

      test('TestNonTextInChoiceInnerContent', () {
        final storyStr = """
-> knot
== knot
   *   option text[]. {true: Conditional bit.} -> next
   -> DONE

== next
    Next.
    -> DONE
                """;

        final story = _compileString(storyStr, mode: _testState!.mode);
        story.continue_();

        story.chooseChoiceIndex(0);
        expect(
          story.continue_(),
          equals("option text. Conditional bit. Next.\n"),
        );
      });

      test('TestOnceOnlyChoicesCanLinkBackToSelf', () {
        final story = _compileString("""
-> opts
= opts
*   (firstOpt) [First choice]   ->  opts
*   {firstOpt} [Second choice]  ->  opts
* -> end

- (end)
    -> END
""", mode: _testState!.mode);

        _continueMaximally(story);

        expect(story.currentChoices.length, equals(1));
        expect(story.currentChoices[0].text, equals("First choice"));

        story.chooseChoiceIndex(0);
        _continueMaximally(story);

        expect(story.currentChoices.length, equals(1));
        expect(story.currentChoices[0].text, equals("Second choice"));

        story.chooseChoiceIndex(0);
        _continueMaximally(story);

        expect(story.currentErrors, isNull);
      });

      test('TestOnceOnlyChoicesWithOwnContent', () {
        final story = _compileString("""
VAR times = 3
-> home

== home ==
~ times = times - 1
{times >= 0:-> eat}
I've finished eating now.
-> END

== eat ==
This is the {first|second|third} time.
 * Eat ice-cream[]
 * Drink coke[]
 * Munch cookies[]
-
-> home
""", mode: _testState!.mode);

        _continueMaximally(story);

        expect(story.currentChoices.length, equals(3));

        story.chooseChoiceIndex(0);
        _continueMaximally(story);

        expect(story.currentChoices.length, equals(2));

        story.chooseChoiceIndex(0);
        _continueMaximally(story);

        expect(story.currentChoices.length, equals(1));

        story.chooseChoiceIndex(0);
        _continueMaximally(story);

        expect(story.currentChoices.length, equals(0));
      });

      test('TestPaths', () {
        // Different instances should ensure different instances of individual
        // components
        final path1 = RuntimePath.fromComponentsString("hello.1.world");
        final path2 = RuntimePath.fromComponentsString("hello.1.world");

        final path3 = RuntimePath.fromComponentsString(".hello.1.world");
        final path4 = RuntimePath.fromComponentsString(".hello.1.world");

        expect(path1, equals(path2));

        expect(path3, equals(path4));

        expect(path1, isNot(equals(path3)));
      });

      test('TestPathToSelf', () {
        final story = _compileString("""
- (dododo)
-> tunnel ->
-> dododo

== tunnel
+ A
->->
""", mode: _testState!.mode);
        // We're only checking that the story copes
        // okay without crashing
        // (internally the "-> dododo" ends up generating
        //  a very short path: ".^", and after walking into
        // the parent, it didn't cope with the "." before
        // I fixed it!)
        story.continue_();
        story.chooseChoiceIndex(0);
        story.continue_();
        story.chooseChoiceIndex(0);
      });

      test('TestPrintNum', () {
        final story = _compileString("""
. {print_num(4)} .
. {print_num(15)} .
. {print_num(37)} .
. {print_num(101)} .
. {print_num(222)} .
. {print_num(1234)} .

=== function print_num(x) ===
{
    - x >= 1000:
        {print_num(x / 1000)} thousand { x mod 1000 > 0:{print_num(x mod 1000)}}
    - x >= 100:
        {print_num(x / 100)} hundred { x mod 100 > 0:and {print_num(x mod 100)}}
    - x == 0:
        zero
    - else:
        { x >= 20:
            { x / 10:
                - 2: twenty
                - 3: thirty
                - 4: forty
                - 5: fifty
                - 6: sixty
                - 7: seventy
                - 8: eighty
                - 9: ninety
            }
            { x mod 10 > 0:<>-<>}
        }
        { x < 10 || x > 20:
            { x mod 10:
                - 1: one
                - 2: two
                - 3: three
                - 4: four
                - 5: five
                - 6: six
                - 7: seven
                - 8: eight
                - 9: nine
            }
        - else:
            { x:
                - 10: ten
                - 11: eleven
                - 12: twelve
                - 13: thirteen
                - 14: fourteen
                - 15: fifteen
                - 16: sixteen
                - 17: seventeen
                - 18: eighteen
                - 19: nineteen
            }
        }
}
""", mode: _testState!.mode);

        expect(
          _continueMaximally(story).replaceAll("\r", ""),
          equals(
            """. four .
. fifteen .
. thirty-seven .
. one hundred and one .
. two hundred and twenty-two .
. one thousand two hundred and thirty-four .
"""
                .replaceAll("\r", ""),
          ),
        );
      });

      test('TestQuoteCharacterSignificance', () {
        // Confusing escaping + ink! Actual ink string is:
        // My name is "{"J{"o"}e"}"
        // - First and last quotes are insignificant - they're part of the
        // content
        // - Inner quotes are significant - they're part of the syntax for
        // string expressions
        // So output is: My name is "Joe"
        final story = _compileString(
          'My name is "{"J{"o"}e"}"',
          mode: _testState!.mode,
        );
        expect(_continueMaximally(story), equals('My name is "Joe"\n'));
      });

      test('TestReadCountAcrossCallstack', () {
        final story = _compileString("""
-> first

== first ==
1) Seen first {first} times.
-> second ->
2) Seen first {first} times.
-> DONE

== second ==
In second.
->->
""", mode: _testState!.mode);
        expect(
          _continueMaximally(story),
          equals(
            "1) Seen first 1 times.\nIn second.\n2) Seen first 1 times.\n",
          ),
        );
      });

      test('TestReadCountAcrossThreads', () {
        final story = _compileString("""
    -> top

= top
    {top}
    <- aside
    {top}
    -> DONE

= aside
    * {false} DONE
	- -> DONE
""", mode: _testState!.mode);
        expect(_continueMaximally(story), equals("1\n1\n"));
      });

      test('TestReadCountDotSeparatedPath', () {
        final story = _compileString("""
-> hi ->
-> hi ->
-> hi ->

{ hi.stitch_to_count }

== hi ==
= stitch_to_count
hi
->->
""", mode: _testState!.mode);

        expect(_continueMaximally(story), equals("hi\nhi\nhi\n3\n"));
      });

      test('TestRequireVariableTargetsTyped', () {
        _compileStringWithoutRuntime("""
-> test(-> elsewhere)

== test(varTarget) ==
-> varTarget ->
-> DONE

== elsewhere ==
->->
""", testingErrors: true);
        expect(_hadError("it should be marked as: ->"), isTrue);
      });

      test('TestReturnTextWarning', () {
        expect(() {
          final compiler = Compiler(
            "== test ==\n return something",
            CompilerOptions(
              errorHandler: (String message, InkErrorType type) {
                if (type == InkErrorType.warning) {
                  throw _TestWarningException();
                }
              },
            ),
          );
          compiler.compile();
        }, throwsA(isA<_TestWarningException>()));
      });

      test('TestSameLineDivertIsInline', () {
        final story = _compileString("""
-> hurry_home
=== hurry_home ===
We hurried home to Savile Row -> as_fast_as_we_could

=== as_fast_as_we_could ===
as fast as we could.
-> DONE
""", mode: _testState!.mode);

        expect(
          story.continue_(),
          equals("We hurried home to Savile Row as fast as we could.\n"),
        );
      });

      test('TestShouldntGatherDueToChoice', () {
        final story = _compileString("""
* opt
    - - text
    * * {false} impossible
    * * -> END
- gather""", mode: _testState!.mode);

        _continueMaximally(story);
        story.chooseChoiceIndex(0);

        // Shouldn't go to "gather"
        expect(_continueMaximally(story), equals("opt\ntext\n"));
      });

      test('TestShuffleStackMuddying', () {
        final story = _compileString("""
* {condFunc()} [choice 1]
* {condFunc()} [choice 2]
* {condFunc()} [choice 3]
* {condFunc()} [choice 4]


=== function condFunc() ===
{shuffle:
    - ~ return false
    - ~ return true
    - ~ return true
    - ~ return false
}
""", mode: _testState!.mode);

        story.continue_();

        expect(story.currentChoices.length, equals(2));
      });

      test('TestSimpleGlue', () {
        final storyStr = "Some <> \ncontent<> with glue.\n";

        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(story.continue_(), equals("Some content with glue.\n"));
      });

      test('TestStickyChoicesStaySticky', () {
        final story = _compileString("""
-> test
== test ==
First line.
Second line.
+ Choice 1
+ Choice 2
- -> test
""", mode: _testState!.mode);

        _continueMaximally(story);
        expect(story.currentChoices.length, equals(2));

        story.chooseChoiceIndex(0);
        _continueMaximally(story);
        expect(story.currentChoices.length, equals(2));
      });

      test('TestStringConstants', () {
        final story = _compileString("""
{x}
VAR x = kX
CONST kX = "hi"
""", mode: _testState!.mode);

        expect(story.continue_(), equals("hi\n"));
      });

      test('TestStringParserA', () {
        final p = CompilerStringParser("A");
        final results = p.interleave<String>(
          () => p.parseString("A"),
          () => p.parseString("B"),
        );

        final expected = ["A"];
        expect(results, equals(expected));
      });

      test('TestStringParserABAB', () {
        final p = CompilerStringParser("ABAB");
        final results = p.interleave<String>(
          () => p.parseString("A"),
          () => p.parseString("B"),
        );

        final expected = ["A", "B", "A", "B"];
        expect(results, equals(expected));
      });

      test('TestStringParserABAOptional', () {
        final p = CompilerStringParser("ABAA");
        final results = p.interleave<String>(
          () => p.parseString("A"),
          p.optional(() => p.parseString("B")),
        );

        final expected = ["A", "B", "A", "A"];
        expect(results, equals(expected));
      });

      test('TestStringParserABAOptional2', () {
        final p = CompilerStringParser("BABB");
        final results = p.interleave<String>(
          p.optional(() => p.parseString("A")),
          () => p.parseString("B"),
        );

        final expected = ["B", "A", "B", "B"];
        expect(results, equals(expected));
      });

      test('TestStringParserB', () {
        final p = CompilerStringParser("B");
        final result = p.interleave<String>(
          () => p.parseString("A"),
          () => p.parseString("B"),
        );

        expect(result, isNull);
      });

      test('TestStringsInChoices', () {
        final story = _compileString("""
* \\ {"test1"} ["test2 {"test3"}"] {"test4"}
-> DONE
""", mode: _testState!.mode);
        _continueMaximally(story);

        expect(story.currentChoices.length, equals(1));
        expect(story.currentChoices[0].text, equals('test1 "test2 test3"'));

        story.chooseChoiceIndex(0);
        expect(story.continue_(), equals("test1 test4\n"));
      });

      test('TestStringTypeCoersion', () {
        final story = _compileString("""
{"5" == 5:same|different}
{"blah" == 5:same|different}
""", mode: _testState!.mode);

        // Not sure that "5" should be equal to 5, but hmm.
        expect(_continueMaximally(story), equals("same\ndifferent\n"));
      });

      test('TestTemporariesAtGlobalScope', () {
        final story = _compileString("""
VAR x = 5
~ temp y = 4
{x}{y}
""", mode: _testState!.mode);
        expect(story.continue_(), equals("54\n"));
      });

      test('TestThreadDone', () {
        final story = _compileString("""
This is a thread example
<- example_thread
The example is now complete.

== example_thread ==
Hello.
-> DONE
World.
-> DONE
""", mode: _testState!.mode);

        expect(
          _continueMaximally(story),
          equals(
            "This is a thread example\nHello.\nThe example is now complete.\n",
          ),
        );
      });

      test('TestTunnelOnwardsAfterTunnel', () {
        final story = _compileString("""
-> tunnel1 ->
The End.
-> END

== tunnel1 ==
Hello...
-> tunnel2 ->->

== tunnel2 ==
...world.
->->
""", mode: _testState!.mode);

        expect(
          _continueMaximally(story),
          equals("Hello...\n...world.\nThe End.\n"),
        );
      });

      test('TestTunnelVsThreadBehaviour', () {
        final story = _compileString("""
-> knot_with_options ->
Finished tunnel.

Starting thread.
<- thread_with_options
* E
-
Done.

== knot_with_options ==
* A
* B
-
->->

== thread_with_options ==
* C
* D
- -> DONE
""", mode: _testState!.mode);

        expect(_continueMaximally(story).contains("Finished tunnel"), isFalse);

        // Choices should be A, B
        expect(story.currentChoices.length, equals(2));

        story.chooseChoiceIndex(0);

        // Choices should be C, D, E
        expect(_continueMaximally(story).contains("Finished tunnel"), isTrue);
        expect(story.currentChoices.length, equals(3));

        story.chooseChoiceIndex(2);

        expect(_continueMaximally(story).contains("Done."), isTrue);
      });

      test('TestTurnsSince', () {
        final story = _compileString("""
{ TURNS_SINCE(-> test) }
~ test()
{ TURNS_SINCE(-> test) }
* [choice 1]
- { TURNS_SINCE(-> test) }
* [choice 2]
- { TURNS_SINCE(-> test) }

== function test ==
~ return
""", mode: _testState!.mode);
        expect(_continueMaximally(story), equals("-1\n0\n"));

        story.chooseChoiceIndex(0);
        expect(_continueMaximally(story), equals("1\n"));

        story.chooseChoiceIndex(0);
        expect(_continueMaximally(story), equals("2\n"));
      });

      test('TestTurnsSinceNested', () {
        final story = _compileString("""
-> empty_world
=== empty_world ===
    {TURNS_SINCE(-> then)} = -1
    * (then) stuff
        {TURNS_SINCE(-> then)} = 0
        * * (next) more stuff
            {TURNS_SINCE(-> then)} = 1
        -> DONE
""", mode: _testState!.mode);
        expect(_continueMaximally(story), equals("-1 = -1\n"));

        expect(story.currentChoices.length, equals(1));
        story.chooseChoiceIndex(0);

        expect(_continueMaximally(story), equals("stuff\n0 = 0\n"));

        expect(story.currentChoices.length, equals(1));
        story.chooseChoiceIndex(0);

        expect(_continueMaximally(story), equals("more stuff\n1 = 1\n"));
      });

      test('TestTurnsSinceWithVariableTarget', () {
        // Count all visits must be switched on for variable count targets
        final story = _compileString(
          """
-> start

=== start ===
    {beats(-> start)}
    {beats(-> start)}
    *   [Choice]  -> next
= next
    {beats(-> start)}
    -> END

=== function beats(x) ===
    ~ return TURNS_SINCE(x)
""",
          countAllVisits: true,
          mode: _testState!.mode,
        );

        expect(_continueMaximally(story), equals("0\n0\n"));

        story.chooseChoiceIndex(0);
        expect(_continueMaximally(story), equals("1\n"));
      });

      test('TestUnbalancedWeaveIndentation', () {
        final story = _compileString("""
* * * First
* * * * Very indented
- - End
-> END
""", mode: _testState!.mode);
        _continueMaximally(story);

        expect(story.currentChoices.length, equals(1));
        expect(story.currentChoices[0].text, equals("First"));

        story.chooseChoiceIndex(0);
        expect(_continueMaximally(story), equals("First\n"));
        expect(story.currentChoices.length, equals(1));
        expect(story.currentChoices[0].text, equals("Very indented"));

        story.chooseChoiceIndex(0);
        expect(_continueMaximally(story), equals("Very indented\nEnd\n"));
        expect(story.currentChoices.length, equals(0));
      });

      test('TestVariableDeclarationInConditional', () {
        final storyStr = """
VAR x = 0
{true:
    - ~ x = 5
}
{x}
                """;

        final story = _compileString(storyStr, mode: _testState!.mode);

        // Extra newline is because there's a choice object sandwiched there,
        // so it can't be absorbed :-/
        expect(story.continue_(), equals("5\n"));
      });

      test('TestVariableDivertTarget', () {
        final story = _compileString("""
VAR x = -> here

-> there

== there ==
-> x

== here ==
Here.
-> DONE
""", mode: _testState!.mode);
        expect(story.continue_(), equals("Here.\n"));
      });

      test('TestVariableGetSetAPI', () {
        final story = _compileString("""
VAR x = 5

{x}

* [choice]
-
{x}

* [choice]
-

{x}

* [choice]
-

{x}

-> DONE
""", mode: _testState!.mode);

        // Initial state
        expect(_continueMaximally(story), equals("5\n"));
        expect(story.variablesState["x"], equals(5));

        story.variablesState["x"] = 10;
        story.chooseChoiceIndex(0);
        expect(_continueMaximally(story), equals("10\n"));
        expect(story.variablesState["x"], equals(10));

        story.variablesState["x"] = 8.5;
        story.chooseChoiceIndex(0);
        expect(
          _continueMaximally(story),
          equals(
            "8$_decimalSeparator"
            "5\n",
          ),
        );
        expect(story.variablesState["x"], equals(8.5));

        story.variablesState["x"] = "a string";
        story.chooseChoiceIndex(0);
        expect(_continueMaximally(story), equals("a string\n"));
        expect(story.variablesState["x"], equals("a string"));

        expect(story.variablesState["z"], isNull);

        // Not allowed arbitrary types
        expect(() {
          story.variablesState["x"] = StringBuffer();
        }, throwsA(isA<Exception>()));
      });

      test('TestVariableObserver', () {
        final story = _compileString("""
VAR testVar = 5
VAR testVar2 = 10

Hello world!

~ testVar = 15
~ testVar2 = 100

Hello world 2!

* choice

    ~ testVar = 25
    ~ testVar2 = 200

    -> END
""", mode: _testState!.mode);

        int currentVarValue = 0;
        int observerCallCount = 0;

        story.observeVariable("testVar", (String varName, dynamic newValue) {
          currentVarValue = newValue as int;
          observerCallCount++;
        });

        _continueMaximally(story);

        expect(currentVarValue, equals(15));
        expect(observerCallCount, equals(1));
        expect(story.currentChoices.length, equals(1));

        story.chooseChoiceIndex(0);
        story.continue_();

        expect(currentVarValue, equals(25));
        expect(observerCallCount, equals(2));
      });

      test('TestVariablePointerRefFromKnot', () {
        final story = _compileString("""
VAR val = 5

-> knot ->

-> END

== knot ==
~ inc(val)
{val}
->->

== function inc(ref x) ==
    ~ x = x + 1
""", mode: _testState!.mode);

        expect(story.continue_(), equals("6\n"));
      });

      test('TestVariableSwapRecurse', () {
        final storyStr = """
~ f(1, 1)

== function f(x, y) ==
{ x == 1 and y == 1:
  ~ x = 2
  ~ f(y, x)
- else:
  {x} {y}
}
~ return
""";

        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(_continueMaximally(story), equals("1 2\n"));
      });

      test('TestVariableTunnel', () {
        final story = _compileString("""
-> one_then_tother(-> tunnel)

=== one_then_tother(-> x) ===
    -> x -> end

=== tunnel ===
    STUFF
    ->->

=== end ===
    -> END
""", mode: _testState!.mode);

        expect(_continueMaximally(story), equals("STUFF\n"));
      });

      test('TestWeaveGathers', () {
        final storyStr = """
-
 * one
    * * two
   - - three
 *  four
   - - five
- six
                """;

        final story = _compileString(storyStr, mode: _testState!.mode);

        _continueMaximally(story);

        expect(story.currentChoices.length, equals(2));
        expect(story.currentChoices[0].text, equals("one"));
        expect(story.currentChoices[1].text, equals("four"));

        story.chooseChoiceIndex(0);
        _continueMaximally(story);

        expect(story.currentChoices.length, equals(1));
        expect(story.currentChoices[0].text, equals("two"));

        story.chooseChoiceIndex(0);
        expect(_continueMaximally(story), equals("two\nthree\nsix\n"));
      });

      test('TestWeaveOptions', () {
        final storyStr = """
                    -> test
                    === test
                        * Hello[.], world.
                        -> END
                """;

        final story = _compileString(storyStr, mode: _testState!.mode);
        story.continue_();

        expect(story.currentChoices[0].text, equals("Hello."));

        story.chooseChoiceIndex(0);
        expect(story.continue_(), equals("Hello, world.\n"));
      });

      test('TestWhitespace', () {
        final storyStr = """
-> firstKnot
=== firstKnot
    Hello!
    -> anotherKnot

=== anotherKnot
    World.
    -> END
""";

        final story = _compileString(storyStr, mode: _testState!.mode);
        expect(_continueMaximally(story), equals("Hello!\nWorld.\n"));
      });

      test('TestVisitCountsWhenChoosing', () {
        final storyStr = """
== TestKnot ==
this is a test
+ [Next] -> TestKnot2

== TestKnot2 ==
this is the end
-> END
""";

        final story = _compileString(
          storyStr,
          countAllVisits: true,
          mode: _testState!.mode,
        );

        expect(story.state.visitCountAtPathString("TestKnot"), equals(0));
        expect(story.state.visitCountAtPathString("TestKnot2"), equals(0));

        story.choosePathString("TestKnot");

        expect(story.state.visitCountAtPathString("TestKnot"), equals(1));
        expect(story.state.visitCountAtPathString("TestKnot2"), equals(0));

        story.continue_();

        expect(story.state.visitCountAtPathString("TestKnot"), equals(1));
        expect(story.state.visitCountAtPathString("TestKnot2"), equals(0));

        story.chooseChoiceIndex(0);

        expect(story.state.visitCountAtPathString("TestKnot"), equals(1));

        // At this point, we have made the choice, but the divert *within* the
        // choice
        // won't yet have been evaluated.
        expect(story.state.visitCountAtPathString("TestKnot2"), equals(0));

        story.continue_();

        expect(story.state.visitCountAtPathString("TestKnot"), equals(1));
        expect(story.state.visitCountAtPathString("TestKnot2"), equals(1));
      });

      // https://github.com/inkle/ink/issues/539
      test('TestVisitCountBugDueToNestedContainers', () {
        final storyStr = """
                - (gather) {gather}
                * choice
                - {gather}
            """;

        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(story.continue_(), equals("1\n"));

        story.chooseChoiceIndex(0);
        expect(_continueMaximally(story), equals("choice\n1\n"));
      });

      test('TestTempGlobalConflict', () {
        // Test bug where temp was being treated as a global
        final storyStr = """
-> outer
=== outer
~ temp x = 0
~ f(x)
{x}
-> DONE

=== function f(ref x)
~temp local = 0
~x=x
{setTo3(local)}

=== function setTo3(ref x)
~x = 3
""";

        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(story.continue_(), equals("0\n"));
      });

      test('TestThreadInLogic', () {
        final storyStr = """
-> once ->
-> once ->

== once ==
{<- content|}
->->

== content ==
Content
-> DONE
""";

        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(story.continue_(), equals("Content\n"));
      });

      test('TestTempUsageInOptions', () {
        final storyStr = """
~ temp one = 1
* \\ {one}
- End of choice
    -> another
* (another) this [is] another
 -> DONE
""";

        final story = _compileString(storyStr, mode: _testState!.mode);
        story.continue_();

        expect(story.currentChoices.length, equals(1));
        expect(story.currentChoices[0].text, equals("1"));
        story.chooseChoiceIndex(0);

        expect(
          _continueMaximally(story),
          equals("1\nEnd of choice\nthis another\n"),
        );

        expect(story.currentChoices.length, equals(0));
      });

      test('TestEvaluatingInkFunctionsFromGame', () {
        final storyStr = """
Top level content
* choice

== somewhere ==
= here
-> DONE

== function test ==
~ return -> somewhere.here
""";

        final story = _compileString(storyStr, mode: _testState!.mode);
        story.continue_();

        final returnedDivertTarget = story.evaluateFunction("test");

        // Divert target should get returned as a string
        expect(returnedDivertTarget, equals("somewhere.here"));
      });

      test('TestEvaluatingInkFunctionsFromGame2', () {
        final storyStr = """
One
Two
Three

== function func1 ==
This is a function
~ return 5

== function func2 ==
This is a function without a return value
~ return

== function add(x,y) ==
x = {x}, y = {y}
~ return x + y
""";

        final story = _compileString(storyStr, mode: _testState!.mode);

        final funcResult1 = story.evaluateFunction(
          "func1",
          returnTextOutput: true,
        );
        expect(
          (funcResult1 as (Object, String)).$2,
          equals("This is a function\n"),
        );
        expect((funcResult1).$1, equals(5));

        expect(story.continue_(), equals("One\n"));

        final funcResult2 = story.evaluateFunction(
          "func2",
          returnTextOutput: true,
        );
        expect(
          (funcResult2 as (Object?, String)).$2,
          equals("This is a function without a return value\n"),
        );
        expect((funcResult2).$1, isNull);

        expect(story.continue_(), equals("Two\n"));

        final funcResult3 = story.evaluateFunction(
          "add",
          arguments: [1, 2],
          returnTextOutput: true,
        );
        expect((funcResult3 as (Object, String)).$2, equals("x = 1, y = 2\n"));
        expect((funcResult3).$1, equals(3));

        expect(story.continue_(), equals("Three\n"));
      });

      test('TestEvaluatingFunctionVariableStateBug', () {
        final storyStr = """
Start
-> tunnel ->
End
-> END

== tunnel ==
In tunnel.
->->

=== function function_to_evaluate() ===
    { zero_equals_(1):
        ~ return "WRONG"
    - else:
        ~ return "RIGHT"
    }

=== function zero_equals_(k) ===
    ~ do_nothing(0)
    ~ return  (0 == k)

=== function do_nothing(k)
    ~ return 0
""";

        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(story.continue_(), equals("Start\n"));
        expect(story.continue_(), equals("In tunnel.\n"));

        final funcResult = story.evaluateFunction("function_to_evaluate");
        expect(funcResult, equals("RIGHT"));

        expect(story.continue_(), equals("End\n"));
      });

      test('TestDoneStopsThread', () {
        final storyStr = """
-> DONE
This content is inaccessible.
""";

        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(_continueMaximally(story), equals(""));
      });

      test('TestWrongVariableDivertTargetReference', () {
        final storyStr = """
-> go_to_broken(-> SOMEWHERE)

== go_to_broken(-> b)
 -> go_to(-> b) // INSTEAD OF: -> go_to(b)

== go_to(-> a)
  -> a

== SOMEWHERE ==
Should be able to get here!
-> DONE
""";
        _compileStringWithoutRuntime(storyStr, testingErrors: true);

        expect(_hadError("it shouldn't be preceded by '->'"), isTrue);
      });

      test('TestLeftRightGlueMatching', () {
        final storyStr = """
A line.
{ f():
    Another line.
}

== function f ==
{false:nothing}
~ return true

""";
        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(_continueMaximally(story), equals("A line.\nAnother line.\n"));
      });

      test('TestSetNonExistantVariable', () {
        final storyStr = """
VAR x = "world"
Hello {x}.
""";
        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(story.continue_(), equals("Hello world.\n"));

        expect(() {
          story.variablesState["y"] = "earth";
        }, throwsA(isA<RuntimeStoryException>()));
      });

      test('TestConstRedefinition', () {
        final storyStr = """
CONST pi = 3.1415
CONST pi = 3.1415

CONST x = ""Hello""
CONST x = "World"

CONST y = 3
CONST y = 3.0

CONST z = -> somewhere
CONST z = -> elsewhere

== somewhere ==
-> DONE

== elsewhere ==
-> DONE
""";
        _compileStringWithoutRuntime(storyStr, testingErrors: true);

        expect(_hadError("'pi' has been redefined"), isFalse);
        expect(_hadError("'x' has been redefined"), isTrue);
        expect(_hadError("'y' has been redefined"), isTrue);
        expect(_hadError("'z' has been redefined"), isTrue);
      });

      test('TestTags', () {
        final storyStr = """
VAR x = 2
# author: Joe
# title: My Great Story
This is the content

== knot ==
# knot tag
Knot content
# end of knot tag
-> END

= stitch
# stitch tag
Stitch content
# this tag is below some content so isn't included in the static tags for the stitch
-> END
""";
        final story = _compileString(storyStr, mode: _testState!.mode);

        final globalTags = <String>[];
        globalTags.add("author: Joe");
        globalTags.add("title: My Great Story");

        final knotTags = <String>[];
        knotTags.add("knot tag");

        final knotTagWhenContinuedTwice = <String>[];
        knotTagWhenContinuedTwice.add("end of knot tag");

        final stitchTags = <String>[];
        stitchTags.add("stitch tag");

        expect(story.globalTags, equals(globalTags));
        expect(story.continue_(), equals("This is the content\n"));
        expect(story.currentTags, equals(globalTags));

        expect(story.tagsForContentAtPath("knot"), equals(knotTags));
        expect(story.tagsForContentAtPath("knot.stitch"), equals(stitchTags));

        story.choosePathString("knot");
        expect(story.continue_(), equals("Knot content\n"));
        expect(story.currentTags, equals(knotTags));
        expect(story.continue_(), equals(""));
        expect(story.currentTags, equals(knotTagWhenContinuedTwice));
      });

      test('TestTunnelOnwardsDivertOverride', () {
        final storyStr = """
-> A ->
We will never return to here!

== A ==
This is A
->-> B

== B ==
Now in B.
-> END
""";
        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(_continueMaximally(story), equals("This is A\nNow in B.\n"));
      });

      test('TestListBasicOperations', () {
        final storyStr = """
LIST list = a, (b), c, (d), e
{list}
{(a, c) + (b, e)}
{(a, b, c) ^ (c, b, e)}
{list ? (b, d, e)}
{list ? (d, b)}
{list !? (c)}
""";
        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(
          _continueMaximally(story),
          equals("b, d\na, b, c, e\nb, c\nfalse\ntrue\ntrue\n"),
        );
      });

      test('TestListMixedItems', () {
        final storyStr = """
LIST list = (a), b, (c), d, e
LIST list2 = x, (y), z
{list + list2}
""";
        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(_continueMaximally(story), equals("a, y, c\n"));
      });

      test('TestMoreListOperations', () {
        final storyStr = """
LIST list = l, m = 5, n
{LIST_VALUE(l)}

{list(1)}

~ temp t = list()
~ t += n
{t}
~ t = LIST_ALL(t)
~ t -= n
{t}
~ t = LIST_INVERT(t)
{t}
""";
        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(_continueMaximally(story), equals("1\nl\nn\nl, m\nn\n"));
      });

      test('TestEmptyListOrigin', () {
        final storyStr = """
LIST list = a, b
{LIST_ALL(list)}

""";
        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(_continueMaximally(story), equals("a, b\n"));
      });

      test('TestContainsEmptyListAlwaysFalse', () {
        final storyStr = """
LIST list = (a), b
{list ? ()}
{() ? ()}
{() ? list}
""";
        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(_continueMaximally(story), equals("false\nfalse\nfalse\n"));
      });

      test('TestEmptyListOriginAfterAssignment', () {
        final storyStr = """
LIST x = a, b, c
~ x = ()
{LIST_ALL(x)}
""";
        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(_continueMaximally(story), equals("a, b, c\n"));
      });

      test('TestListSaveLoad', () {
        final storyStr = """
LIST l1 = (a), b, (c)
LIST l2 = (x), y, z

VAR t = ()
~ t = l1 + l2
{t}

== elsewhere ==
~ t += z
{t}
-> END
""";
        var story = _compileString(storyStr, mode: _testState!.mode);

        expect(_continueMaximally(story), equals("a, x, c\n"));

        final savedState = story.state.toJson();

        // Compile new version of the story
        story = _compileString(storyStr, mode: _testState!.mode);

        // Load saved game
        story.state.loadJson(savedState);

        story.choosePathString("elsewhere");
        expect(_continueMaximally(story), equals("a, x, c, z\n"));
      });

      test('TestEmptyThreadError', () {
        _compileStringWithoutRuntime("<-", testingErrors: true);
        expect(_hadError("Expected target for new thread"), isTrue);
      });

      test('TestAuthorWarningsInsideContentListBug', () {
        final storyStr = """
{ once:
- a
TODO: b
}
""";
        _compileString(storyStr, testingErrors: true, mode: _testState!.mode);
        expect(_hadError(), isFalse);
      });

      test('TestWeaveWithinSequence', () {
        final storyStr = """
{ shuffle:
-   * choice
    nextline
    -> END
}
""";
        final story = _compileString(storyStr, mode: _testState!.mode);

        story.continue_();

        expect(story.currentChoices.length, equals(1));

        story.chooseChoiceIndex(0);

        expect(_continueMaximally(story), equals("choice\nnextline\n"));
      });

      test('TestNestedChoiceError', () {
        final storyStr = """
{ true:
    * choice
}
""";
        _compileString(storyStr, testingErrors: true, mode: _testState!.mode);
        expect(_hadError("need to explicitly divert"), isTrue);
      });

      test('TestStitchNamingCollision', () {
        final storyStr = """
VAR stitch = 0

== knot ==
= stitch
->DONE
""";
        _compileString(
          storyStr,
          countAllVisits: false,
          testingErrors: true,
          mode: _testState!.mode,
        );

        expect(_hadError("already been used for a var"), isTrue);
      });

      test('TestWeavePointNamingCollision', () {
        final storyStr = """
-(opts)
opts1
-(opts)
opts1
-> END
""";
        _compileString(
          storyStr,
          countAllVisits: false,
          testingErrors: true,
          mode: _testState!.mode,
        );

        expect(_hadError("with the same label"), isTrue);
      });

      test('TestVariableNamingCollisionWithFlow', () {
        final storyStr = """
LIST someList = A, B

~temp heldItems = (A)
{LIST_COUNT (heldItems)}

=== function heldItems ()
~ return (A)
        """;
        _compileString(
          storyStr,
          countAllVisits: false,
          testingErrors: true,
          mode: _testState!.mode,
        );

        expect(_hadError("name has already been used for a function"), isTrue);
      });

      test('TestVariableNamingCollisionWithArg', () {
        final storyStr = """=== function knot (a)
                    ~temp a = 1""";

        _compileString(
          storyStr,
          countAllVisits: false,
          testingErrors: true,
          mode: _testState!.mode,
        );

        expect(_hadError("has already been used"), isTrue);
      });

      test('TestTunnelOnwardsDivertAfterWithArg', () {
        final storyStr = """
-> a ->

=== a ===
->-> b (5 + 3)

=== b (x) ===
{x}
-> END
""";

        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(_continueMaximally(story), equals("8\n"));
      });

      test('TestVariousDefaultChoices', () {
        final storyStr = """
* -> hello
Unreachable
- (hello) 1
* ->
   - - 2
- 3
-> END
""";

        final story = _compileString(storyStr, mode: _testState!.mode);
        expect(_continueMaximally(story), equals("1\n2\n3\n"));
      });

      test('TestVariousBlankChoiceWarning', () {
        final storyStr = """
* [] blank
        """;

        _compileString(storyStr, testingErrors: true, mode: _testState!.mode);
        expect(_hadWarning("Blank choice"), isTrue);
      });

      test('TestTunnelOnwardsWithParamDefaultChoice', () {
        final storyStr = """
-> tunnel ->

== tunnel ==
* ->-> elsewhere (8)

== elsewhere (x) ==
{x}
-> END
""";

        final story = _compileString(storyStr, mode: _testState!.mode);
        expect(_continueMaximally(story), equals("8\n"));
      });

      test('TestTunnelOnwardsToVariableDivertTarget', () {
        final storyStr = """
-> outer ->

== outer
This is outer
-> cut_to(-> the_esc)

=== cut_to(-> escape)
    ->-> escape

== the_esc
This is the_esc
-> END
""";

        final story = _compileString(storyStr, mode: _testState!.mode);
        expect(
          _continueMaximally(story),
          equals("This is outer\nThis is the_esc\n"),
        );
      });

      test('TestReadCountVariableTarget', () {
        final storyStr = """
VAR x = ->knot

Count start: {READ_COUNT (x)} {READ_COUNT (-> knot)} {knot}

-> x (1) ->
-> x (2) ->
-> x (3) ->

Count end: {READ_COUNT (x)} {READ_COUNT (-> knot)} {knot}
-> END


== knot (a) ==
{a}
->->
""";

        final story = _compileString(
          storyStr,
          countAllVisits: true,
          mode: _testState!.mode,
        );
        expect(
          _continueMaximally(story),
          equals("Count start: 0 0 0\n1\n2\n3\nCount end: 3 3 3\n"),
        );
      });

      test('TestDivertTargetsWithParameters', () {
        final storyStr = """
VAR x = ->place

->x (5)

== place (a) ==
{a}
-> DONE
""";

        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(_continueMaximally(story), equals("5\n"));
      });

      test('TestTagsInSeq', () {
        final storyStr = """
-> knot -> knot ->
== knot
A {red #red|white #white|blue #blue|green #green} sequence.
->->
""";
        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(story.continue_(), equals("A red sequence.\n"));
        expect(story.currentTags, equals(["red"]));

        expect(story.continue_(), equals("A white sequence.\n"));
        expect(story.currentTags, equals(["white"]));
      });

      test('TestTagsInChoice', () {
        final storyStr = "+ one #one [two #two] three #three -> END";
        final story = _compileString(storyStr, mode: _testState!.mode);

        story.continue_();
        expect(story.currentTags.length, equals(0));
        expect(story.currentChoices.length, equals(1));
        expect(story.currentChoices[0].tags, equals(["one", "two"]));

        story.chooseChoiceIndex(0);

        expect(story.continue_(), equals("one three"));
        expect(story.currentTags, equals(["one", "three"]));
      });

      test('TestTagsDynamicContent', () {
        final storyStr = "tag # pic{5+3}{red|blue}.jpg";
        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(story.continue_(), equals("tag\n"));
        expect(story.currentTags, equals(["pic8red.jpg"]));
      });

      test('TestStringContains', () {
        final storyStr = """
{"hello world" ? "o wo"}
{"hello world" ? "something else"}
{"hello" ? ""}
{"" ? ""}
""";

        final story = _compileString(storyStr, mode: _testState!.mode);

        final result = _continueMaximally(story);

        expect(result, equals("true\nfalse\ntrue\ntrue\n"));
      });

      test('TestEvaluationStackLeaks', () {
        final storyStr = """
{false:

- else:
    else
}

{6:
- 5: five
- else: else
}

-> onceTest ->
-> onceTest ->

== onceTest ==
{once:
- hi
}
->->
""";

        final story = _compileString(storyStr, mode: _testState!.mode);

        final result = _continueMaximally(story);

        expect(result, equals("else\nelse\nhi\n"));
        expect(story.state.evaluationStack.length, equals(0));
      });

      test('TestGameInkBackAndForth', () {
        final storyStr = """
EXTERNAL gameInc(x)

== function topExternal(x)
In top external
~ return gameInc(x)

== function inkInc(x)
~ return x + 1

            """;

        final story = _compileString(storyStr, mode: _testState!.mode);

        // Crazy game/ink callstack:
        // - Game calls "topExternal(5)" (Game -> ink)
        // - topExternal calls gameInc(5) (ink -> Game)
        // - gameInk increments to 6
        // - gameInk calls inkInc(6) (Game -> ink)
        // - inkInc just increments to 7 (ink)
        // And the whole thing unwinds again back to game.

        story.bindExternalFunction("gameInc", (List<dynamic> args) {
          int x = args[0] as int;
          x++;
          final result = story.evaluateFunction("inkInc", arguments: [x]);
          x = result as int;
          return x;
        });

        final funcResult = story.evaluateFunction(
          "topExternal",
          arguments: [5],
          returnTextOutput: true,
        );
        final finalResult = (funcResult as (Object, String)).$1 as int;
        final strResult = (funcResult).$2;

        expect(finalResult, equals(7));
        expect(strResult, equals("In top external\n"));
      });

      test('TestNewlinesWithStringEval', () {
        final storyStr = """
A
~temp someTemp = string()
B

A
{string()}
B

=== function string()
    ~ return "{3}"
}
""";

        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(_continueMaximally(story), equals("A\nB\nA\n3\nB\n"));
      });

      test('TestNewlinesTrimmingWithFuncExternalFallback', () {
        final storyStr = """
EXTERNAL TRUE ()

Phrase 1
{ TRUE ():

	Phrase 2
}
-> END

=== function TRUE ()
	~ return true
""";

        final story = _compileString(storyStr, mode: _testState!.mode);
        story.allowExternalFunctionFallbacks = true;

        expect(_continueMaximally(story), equals("Phrase 1\nPhrase 2\n"));
      });

      test('TestMultilineLogicWithGlue', () {
        final storyStr = """
{true:
    a
} <> b


{true:
    a
} <> { true:
    b
}
""";
        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(_continueMaximally(story), equals("a b\na b\n"));
      });

      test('TestNewlineAtStartOfMultilineConditional', () {
        final storyStr = """
{isTrue():
    x
}

=== function isTrue()
    X
	~ return true
        """;
        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(_continueMaximally(story), equals("X\nx\n"));
      });

      test('TestTempNotFound', () {
        final storyStr = """
{x}
~temp x = 5
hello
                """;
        final story = _compileString(
          storyStr,
          testingErrors: true,
          mode: _testState!.mode,
        );

        expect(_continueMaximally(story), equals("0\nhello\n"));

        expect(_hadWarning(), isTrue);
      });

      test('TestTempNotAllowedCrossStitch', () {
        final storyStr = """
-> knot.stitch

== knot (y) ==
~temp x = 5
-> END

= stitch
{x} {y}
-> END
			""";

        _compileStringWithoutRuntime(storyStr, testingErrors: true);

        expect(_hadError("Unresolved variable: x"), isTrue);
        expect(_hadError("Unresolved variable: y"), isTrue);
      });

      test('TestTopFlowTerminatorShouldntKillThreadChoices', () {
        final storyStr = """
<- move
Limes

=== move
	* boop
        -> END
                    """;

        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(story.continue_(), equals("Limes\n"));
        expect(story.currentChoices.length, equals(1));
      });

      test('TestNewlineConsistency', () {
        var storyStr = """
hello -> world
== world
world
-> END""";

        var story = _compileString(storyStr, mode: _testState!.mode);
        expect(_continueMaximally(story), equals("hello world\n"));

        storyStr = """
* hello -> world
== world
world
-> END""";
        story = _compileString(storyStr, mode: _testState!.mode);

        story.continue_();
        story.chooseChoiceIndex(0);
        expect(_continueMaximally(story), equals("hello world\n"));

        storyStr = """
* hello
	-> world
== world
world
-> END""";
        story = _compileString(storyStr, mode: _testState!.mode);

        story.continue_();
        story.chooseChoiceIndex(0);
        expect(_continueMaximally(story), equals("hello\nworld\n"));
      });

      test('TestListRandom', () {
        final storyStr = """
LIST l = A, (B), (C), (D), E
{LIST_RANDOM(l)}
{LIST_RANDOM (l)}
{LIST_RANDOM (l)}
{LIST_RANDOM (l)}
{LIST_RANDOM (l)}
{LIST_RANDOM (l)}
{LIST_RANDOM (l)}
{LIST_RANDOM (l)}
{LIST_RANDOM (l)}
{LIST_RANDOM (l)}
                    """;

        final story = _compileString(storyStr, mode: _testState!.mode);

        while (story.canContinue) {
          final result = story.continue_();
          expect(result == "B\n" || result == "C\n" || result == "D\n", isTrue);
        }
      });

      test('TestTurns', () {
        final storyStr = """
-> c
- (top)
+ (c) [choice]
    {TURNS ()}
    -> top
                    """;

        final story = _compileString(storyStr, mode: _testState!.mode);

        for (int i = 0; i < 10; i++) {
          expect(story.continue_(), equals("$i\n"));
          story.chooseChoiceIndex(0);
        }
      });

      test('TestLogicLinesWithNewlines', () {
        // Both "~" lines should be followed by newlines
        // since func() has a text output side effect.
        final storyStr = """
~ func ()
text 2

~temp tempVar = func ()
text 2

== function func ()
	text1
	~ return true
""";

        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(
          _continueMaximally(story),
          equals("text1\ntext 2\ntext1\ntext 2\n"),
        );
      });

      test('TestFloorCeilingAndCasts', () {
        final storyStr = """
{FLOOR(1.2)}
{INT(1.2)}
{CEILING(1.2)}
{CEILING(1.2) / 3}
{INT(CEILING(1.2)) / 3}
{FLOOR(1)}
""";

        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(_continueMaximally(story), equals("1\n1\n2\n0.6666667\n0\n1\n"));
      });

      test('TestListRange', () {
        final storyStr = """
LIST Food = Pizza, Pasta, Curry, Paella
LIST Currency = Pound, Euro, Dollar
LIST Numbers = One, Two, Three, Four, Five, Six, Seven

VAR all = ()
~ all = LIST_ALL(Food) + LIST_ALL(Currency)
{all}
{LIST_RANGE(all, 2, 3)}
{LIST_RANGE(LIST_ALL(Numbers), Two, Six)}
{LIST_RANGE(LIST_ALL(Numbers), Currency, Three)}
{LIST_RANGE((Pizza, Pasta), -1, 100)} // allow out of range
""";

        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(
          _continueMaximally(story).replaceAll("\r", ""),
          equals(
            """Pound, Pizza, Euro, Pasta, Dollar, Curry, Paella
Euro, Pasta, Dollar, Curry
Two, Three, Four, Five, Six
One, Two, Three
Pizza, Pasta
"""
                .replaceAll("\r", ""),
          ),
        );
      });

      // Fix for rogue "can't use as sub-expression" bug
      test('TestUsingFunctionAndIncrementTogether', () {
        final storyStr = """
VAR x = 5
~ x += one()

=== function one()
~ return 1
""";

        // Ensure it just compiles
        _compileStringWithoutRuntime(storyStr);
      });

      // Fix for rogue "can't use as sub-expression" bug
      test('TestKnotStitchGatherCounts', () {
        final storyStr = """
VAR knotCount = 0
VAR stitchCount = 0

-> gather_count_test ->

~ knotCount = 0
-> knot_count_test ->

~ knotCount = 0
-> knot_count_test ->

-> stitch_count_test ->

== gather_count_test ==
VAR gatherCount = 0
- (loop)
~ gatherCount++
{gatherCount} {loop}
{gatherCount<3:->loop}
->->

== knot_count_test ==
~ knotCount++
{knotCount} {knot_count_test}
{knotCount<3:->knot_count_test}
->->


== stitch_count_test ==
~ stitchCount = 0
-> stitch ->
~ stitchCount = 0
-> stitch ->
->->

= stitch
~ stitchCount++
{stitchCount} {stitch}
{stitchCount<3:->stitch}
->->
""";

        // Ensure it just compiles
        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(
          _continueMaximally(story).replaceAll("\r", ""),
          equals(
            """1 1
2 2
3 3
1 1
2 1
3 1
1 2
2 2
3 2
1 1
2 1
3 1
1 2
2 2
3 2
"""
                .replaceAll("\r", ""),
          ),
        );
      });

      // Fix for threads being incorrectly reused between choices
      // and the main thread after save/reload
      // https://github.com/inkle/ink/issues/463
      test('TestChoiceThreadForking', () {
        final storyStr = """
-> generate_choice(1) ->

== generate_choice(x) ==
{true:
    + A choice
        Vaue of local var is: {x}
        -> END
}
->->
""";

        // Generate the choice with the forked thread
        var story = _compileString(storyStr, mode: _testState!.mode);
        story.continue_();

        // Save/reload
        final savedState = story.state.toJson();
        story = _compileString(storyStr, mode: _testState!.mode);
        story.state.loadJson(savedState);

        // Load the choice, it should have its own thread still
        // that still has the captured temp x
        story.chooseChoiceIndex(0);
        _continueMaximally(story);

        // Don't want this warning:
        // RUNTIME WARNING: '' line 7: Variable not found: 'x'
        expect(story.hasWarning, isFalse);
      });

      test('TestFallbackChoiceOnThread', () {
        final storyStr = """
<- knot

== knot
   ~ temp x = 1
   *   ->
       Should be 1 not 0: {x}.
       -> DONE
""";

        final story = _compileString(storyStr, mode: _testState!.mode);
        expect(story.continue_(), equals("Should be 1 not 0: 1.\n"));
      });

      // Test for bug where after a call to ChoosePathString,
      // the callstack is not fully/cleanly reset, e.g. leaving
      // "inExpressionEvaluation" variable left to true, as set during
      // the call to {RunAThing()}.
      // This was when we unwound the callstack, but we didn't reset
      // the base element.
      test('TestCleanCallstackResetOnPathChoice', () {
        final storyStr = """
{RunAThing()}

== function RunAThing ==
The first line.
The second line.

== SomewhereElse ==
{"somewhere else"}
->END
""";

        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(story.continue_(), equals("The first line.\n"));

        story.choosePathString("SomewhereElse");

        expect(_continueMaximally(story), equals("somewhere else\n"));
      });

      // Test for bug where choice's owned thread would get
      // reused between re-runs after a state reset, and in
      // this case would be in the middle of expression evaluation
      // at the time, causing an error.
      // Fixed by re-forking the choice thread
      // in TryFollowDefaultInvisibleChoice
      test('TestStateRollbackOverDefaultChoice', () {
        final storyStr = """
<- make_default_choice
Text.

=== make_default_choice
    *   ->
        {5}
        -> END
""";

        final story = _compileString(storyStr, mode: _testState!.mode);

        expect(story.continue_(), equals("Text.\n"));
        expect(story.continue_(), equals("5\n"));
      });

      // Bools used to be represented purely
      // using ints. However as of September 2020
      // we decided to add "proper" bools but with the
      // original semantics that made the int-based bools
      // useful - i.e. the ability to easily upgrade
      // a simple bool flag to a counter. Therefore we
      // get the slightly nausia-inducing "true + 1 == 2",
      // "1 == true", etc. It's for the best though, I promise!
      test('TestBools', () {
        expect(
          _compileString("{true}", mode: _testState!.mode).continue_(),
          equals("true\n"),
        );
        expect(
          _compileString("{true + 1}", mode: _testState!.mode).continue_(),
          equals("2\n"),
        );
        expect(
          _compileString("{2 + true}", mode: _testState!.mode).continue_(),
          equals("3\n"),
        );
        expect(
          _compileString("{false + false}", mode: _testState!.mode).continue_(),
          equals("0\n"),
        );
        expect(
          _compileString("{true + true}", mode: _testState!.mode).continue_(),
          equals("2\n"),
        );
        expect(
          _compileString("{true == 1}", mode: _testState!.mode).continue_(),
          equals("true\n"),
        );
        expect(
          _compileString("{not 1}", mode: _testState!.mode).continue_(),
          equals("false\n"),
        );
        expect(
          _compileString("{not true}", mode: _testState!.mode).continue_(),
          equals("false\n"),
        );
        expect(
          _compileString("{3 > 1}", mode: _testState!.mode).continue_(),
          equals("true\n"),
        );

        final listHasntStory = """
                LIST list = a, (b), c, (d), e
                {list !? (c)}
            """;
        expect(
          _compileString(listHasntStory, mode: _testState!.mode).continue_(),
          equals("true\n"),
        );
      });

      test('TestMultiFlowBasics', () {
        final storyStr = """
=== knot1
knot 1 line 1
knot 1 line 2
-> END

=== knot2
knot 2 line 1
knot 2 line 2
-> END
""";

        final story = _compileString(storyStr, mode: _testState!.mode);

        story.switchFlow("First");
        story.choosePathString("knot1");
        expect(story.continue_(), equals("knot 1 line 1\n"));

        story.switchFlow("Second");
        story.choosePathString("knot2");
        expect(story.continue_(), equals("knot 2 line 1\n"));

        story.switchFlow("First");
        expect(story.continue_(), equals("knot 1 line 2\n"));

        story.switchFlow("Second");
        expect(story.continue_(), equals("knot 2 line 2\n"));
      });

      test('TestMultiFlowSaveLoadThreads', () {
        final storyStr = """
Default line 1
Default line 2

== red ==
Hello I'm red
<- thread1("red")
<- thread2("red")
-> DONE

== blue ==
Hello I'm blue
<- thread1("blue")
<- thread2("blue")
-> DONE

== thread1(name) ==
+ Thread 1 {name} choice
    -> thread1Choice(name)

== thread2(name) ==
+ Thread 2 {name} choice
    -> thread2Choice(name)

== thread1Choice(name) ==
After thread 1 choice ({name})
-> END

== thread2Choice(name) ==
After thread 2 choice ({name})
-> END
""";

        final story = _compileString(storyStr, mode: _testState!.mode);

        // Default flow
        expect(story.continue_(), equals("Default line 1\n"));

        story.switchFlow("Blue Flow");
        story.choosePathString("blue");
        expect(story.continue_(), equals("Hello I'm blue\n"));

        story.switchFlow("Red Flow");
        story.choosePathString("red");
        expect(story.continue_(), equals("Hello I'm red\n"));

        // Test existing state remains after switch (blue)
        story.switchFlow("Blue Flow");
        expect(story.currentText, equals("Hello I'm blue\n"));
        expect(story.currentChoices[0].text, equals("Thread 1 blue choice"));

        // Test existing state remains after switch (red)
        story.switchFlow("Red Flow");
        expect(story.currentText, equals("Hello I'm red\n"));
        expect(story.currentChoices[0].text, equals("Thread 1 red choice"));

        // Save/load test
        final saved = story.state.toJson();

        // Test choice before reloading state before resetting
        story.chooseChoiceIndex(0);
        expect(
          _continueMaximally(story),
          equals("Thread 1 red choice\nAfter thread 1 choice (red)\n"),
        );
        story.resetState();

        // Load to pre-choice: still red, choose second choice
        story.state.loadJson(saved);

        story.chooseChoiceIndex(1);
        expect(
          _continueMaximally(story),
          equals("Thread 2 red choice\nAfter thread 2 choice (red)\n"),
        );

        // Load: switch to blue, choose 1
        story.state.loadJson(saved);
        story.switchFlow("Blue Flow");
        story.chooseChoiceIndex(0);
        expect(
          _continueMaximally(story),
          equals("Thread 1 blue choice\nAfter thread 1 choice (blue)\n"),
        );

        // Load: switch to blue, choose 2
        story.state.loadJson(saved);
        story.switchFlow("Blue Flow");
        story.chooseChoiceIndex(1);
        expect(
          _continueMaximally(story),
          equals("Thread 2 blue choice\nAfter thread 2 choice (blue)\n"),
        );

        // Remove active blue flow, should revert back to global flow
        story.removeFlow("Blue Flow");
        expect(story.continue_(), equals("Default line 2\n"));
      });

      test('TestCharacterRangeIdentifiersForConstNamesWithAsciiPrefix', () {
        final ranges = _listAllCharacterRanges();
        for (int i = 0; i < ranges.length; i++) {
          final range = ranges[i];

          final identifier = _generateIdentifierFromCharacterRange(range);

          final storyStr =
              """
CONST pi$identifier = 3.1415
CONST a$identifier = "World"
CONST b$identifier = 3
""";

          final compiledStory = _compileStringWithoutRuntime(storyStr);

          expect(compiledStory, isNotNull);
        }
      });

      test('TestCharacterRangeIdentifiersForConstNamesWithAsciiSuffix', () {
        final ranges = _listAllCharacterRanges();
        for (int i = 0; i < ranges.length; i++) {
          final range = ranges[i];

          final identifier = _generateIdentifierFromCharacterRange(range);

          final storyStr =
              """
CONST ${identifier}pi = 3.1415
CONST ${identifier}a = "World"
CONST ${identifier}b = 3
""";

          final compiledStory = _compileStringWithoutRuntime(storyStr);

          expect(compiledStory, isNotNull);
        }
      });

      test(
        'TestCharacterRangeIdentifiersForSimpleVariableNamesWithAsciiPrefix',
        () {
          final ranges = _listAllCharacterRanges();
          for (int i = 0; i < ranges.length; i++) {
            final range = ranges[i];

            final identifier = _generateIdentifierFromCharacterRange(range);

            final storyStr =
                """
VAR pi$identifier = 3.1415
VAR a$identifier = "World"
VAR b$identifier = 3
""";

            final compiledStory = _compileStringWithoutRuntime(storyStr);

            expect(compiledStory, isNotNull);
          }
        },
      );

      test(
        'TestCharacterRangeIdentifiersForSimpleVariableNamesWithAsciiSuffix',
        () {
          final ranges = _listAllCharacterRanges();
          for (int i = 0; i < ranges.length; i++) {
            final range = ranges[i];

            final identifier = _generateIdentifierFromCharacterRange(range);

            final storyStr =
                """
VAR ${identifier}pi = 3.1415
VAR ${identifier}a = "World"
VAR ${identifier}b = 3
""";

            final compiledStory = _compileStringWithoutRuntime(storyStr);

            expect(compiledStory, isNotNull);
          }
        },
      );

      test('TestCharacterRangeIdentifiersForDivertNamesWithAsciiPrefix', () {
        final ranges = _listAllCharacterRanges();
        for (int i = 0; i < ranges.length; i++) {
          final range = ranges[i];
          final rangeString = _generateIdentifierFromCharacterRange(range);

          final storyStr =
              """
VAR z$rangeString = -> divert$rangeString

== divert$rangeString ==
-> END
""";

          final compiledStory = _compileStringWithoutRuntime(storyStr);

          expect(compiledStory, isNotNull);
        }
      });

      test('TestCharacterRangeIdentifiersForDivertNamesWithAsciiSuffix', () {
        final ranges = _listAllCharacterRanges();
        for (int i = 0; i < ranges.length; i++) {
          final range = ranges[i];
          final rangeString = _generateIdentifierFromCharacterRange(range);

          final storyStr =
              """
VAR ${rangeString}z = -> ${rangeString}divert

== ${rangeString}divert ==
-> END
""";

          final compiledStory = _compileStringWithoutRuntime(storyStr);

          expect(compiledStory, isNotNull);
        }
      });
    });
  }
}

//----------------------------
// PRIVATE METHODS

// Helper to continue story maximally (collects all text until canContinue is
// false)
String _continueMaximally(RuntimeStory story) {
  final buffer = StringBuffer();
  while (story.canContinue) {
    buffer.write(story.continue_());
  }
  return buffer.toString();
}

// Helper methods
RuntimeStory _compileString(
  String str, {
  bool countAllVisits = false,
  bool testingErrors = false,
  _TestMode mode = _TestMode.normal,
  CompilerIFileHandler? fileHandler,
}) {
  final state = _TestState(mode);
  _testState = state;
  state.testingErrors = testingErrors;
  state.errorMessages.clear();
  state.warningMessages.clear();
  state.authorMessages.clear();

  final compiler = Compiler(
    str,
    CompilerOptions(
      countAllVisits: countAllVisits,
      fileHandler: fileHandler,
      errorHandler: (String message, InkErrorType type) {
        _onError(message, type);
      },
    ),
  );

  final runtimeStory = compiler.compile();

  if (!testingErrors) {
    expect(runtimeStory, isNotNull);
  }

  // When testing errors, compilation might fail and return null
  if (runtimeStory == null) {
    // Return a dummy story for error testing scenarios
    // The test should check hadError() rather than using the story
    return RuntimeStory.fromJson(
      '{"inkVersion":21,"root":["done"],"listDefs":{}}',
    );
  }

  runtimeStory.onError = (String message, InkErrorType type) {
    _onError(message, type);
  };

  // Convert to json and back again for JsonRoundTrip mode
  if (mode == _TestMode.jsonRoundTrip) {
    final jsonStr = runtimeStory.toJson();
    final reloadedStory = RuntimeStory.fromJson(jsonStr);
    reloadedStory.onError = (String message, InkErrorType type) {
      _onError(message, type);
    };
    return reloadedStory;
  }

  return runtimeStory;
}

ParsedStory _compileStringWithoutRuntime(
  String str, {
  bool testingErrors = false,
}) {
  final state = _TestState(_TestMode.normal);
  _testState = state;
  state.testingErrors = testingErrors;
  state.errorMessages.clear();
  state.warningMessages.clear();
  state.authorMessages.clear();

  // Use the parser directly, like C# InkParser
  final parser = CompilerInkParser(
    str,
    null, // filename
    (String message, InkErrorType type) {
      _onError(message, type);
    },
    null, // rootParser
    null, // fileHandler
  );

  final parsedStory = parser.parseStory();

  if (!testingErrors) {
    expect(parsedStory, isNotNull);
  }

  if (state.errorMessages.isEmpty) {
    parsedStory.countAllVisits = false;
    parsedStory.exportRuntime((String message, InkErrorType type) {
      _onError(message, type);
    });
  }

  return parsedStory;
}

bool _hadError([String? matchStr]) {
  return _hadErrorOrWarning(matchStr, _testState!.errorMessages);
}

bool _hadWarning([String? matchStr]) {
  return _hadErrorOrWarning(matchStr, _testState!.warningMessages);
}

bool _hadErrorOrWarning(String? matchStr, List<String> list) {
  if (matchStr == null) {
    return list.isNotEmpty;
  }

  for (final str in list) {
    if (str.contains(matchStr)) {
      return true;
    }
  }
  return false;
}

void _onError(String message, InkErrorType type) {
  if (_testState!.testingErrors) {
    switch (type) {
      case InkErrorType.error:
        _testState!.errorMessages.add(message);
        break;
      case InkErrorType.warning:
        _testState!.warningMessages.add(message);
        break;
      case InkErrorType.author:
        _testState!.authorMessages.add(message);
        break;
    }
  } else {
    fail(message);
  }
}

String _generateIdentifierFromCharacterRange(
  CompilerCharacterRange range, [
  String? varNameUniquePart,
]) {
  final buffer = StringBuffer();
  if (varNameUniquePart != null && varNameUniquePart.isNotEmpty) {
    buffer.write(varNameUniquePart);
  }

  final charset = range.toCharacterSet();

  for (final c in charset.set) {
    buffer.write(c);
  }

  return buffer.toString();
}

// Need to make listAllCharacterRanges accessible - for now, we'll duplicate the
// list
// TODO: Make this public in CompilerInkParser or provide a public accessor
List<CompilerCharacterRange> _listAllCharacterRanges() {
  return [
    CompilerCharacterRange.define(
      "\u0041",
      "\u007A",
      CompilerCharacterSet()..addRange("\u005B", "\u0060"),
    ),
    CompilerCharacterRange.define("\u0100", "\u017F"),
    CompilerCharacterRange.define("\u0180", "\u024F"),
    CompilerCharacterRange.define(
      "\u0370",
      "\u03FF",
      CompilerCharacterSet()
        ..addRange("\u0378", "\u0385")
        ..addCharacters("\u0374\u0375\u0378\u0387\u038B\u038D\u03A2"),
    ),
    CompilerCharacterRange.define(
      "\u0400",
      "\u04FF",
      CompilerCharacterSet()..addRange("\u0482", "\u0489"),
    ),
    CompilerCharacterRange.define(
      "\u0530",
      "\u058F",
      CompilerCharacterSet()
        ..addCharacters("\u0530")
        ..addRange("\u0557", "\u0560")
        ..addRange("\u0588", "\u058E"),
    ),
    CompilerCharacterRange.define("\u0590", "\u05FF", CompilerCharacterSet()),
    CompilerCharacterRange.define("\u0600", "\u06FF", CompilerCharacterSet()),
    CompilerCharacterRange.define("\uAC00", "\uD7AF", CompilerCharacterSet()),
    CompilerCharacterRange.define("\u0080", "\u00FF", CompilerCharacterSet()),
    CompilerCharacterRange.define("\u4E00", "\u9FFF", CompilerCharacterSet()),
  ];
}

// ============ASSOCIATED CLASSES & ENUMS============

enum _TestMode { normal, jsonRoundTrip }

class _TestWarningException implements Exception {}

// Helper class to hold test state
class _TestState {
  _TestMode mode;
  bool testingErrors = false;
  final List<String> errorMessages = [];
  final List<String> warningMessages = [];
  final List<String> authorMessages = [];

  _TestState(this.mode);
}
