import 'package:test/test.dart';
import '../common/test_utils.dart';

void main() {
  group('Sequences', () {
    late TestContext context;

    void compileStory({
      required String name,
      bool countAllVisits = false,
      bool testingErrors = false,
    }) {
      context = makeDefaultTestContext(
        name,
        'sequences',
        countAllVisits: countAllVisits,
        testingErrors: testingErrors,
      );
    }

    tearDown(() {
      context = TestContext();
    });

    // TestBlanksInInlineSequences
    test('tests blanks in inline sequences', () {
      compileStory(name: 'blanks_in_inline_sequences');
      expect(
        context.story!.continueMaximally(),
        equals(
          '1. a\n2.\n3. b\n4. b\n---\n1.\n2. a\n3. a\n---\n1. a\n2.\n3.\n---\n1.\n2.\n3.\n',
        ),
      );
    });

    // TestEmptySequenceContent
    test('tests empty sequence content', () {
      compileStory(name: 'empty_sequence_content');
      expect(
        context.story!.continueMaximally(),
        equals('Wait for it....\nSurprise!\nDone.\n'),
      );
    });

    // TestGatherReadCountWithInitialSequence
    test('tests gather read count with initial sequence', () {
      compileStory(name: 'gather_read_count_with_initial_sequence');
      expect(context.story!.continue_(), equals('seen test\n'));
    });

    // TestLeadingNewlineMultilineSequence
    test('tests leading newline multiline sequence', () {
      compileStory(name: 'leading_newline_multiline_sequence');
      expect(
        context.story!.continue_(),
        equals('a line after an empty line\n'),
      );
    });

    // TestShuffleStackMuddying
    test('tests shuffle stack muddying', () {
      compileStory(name: 'shuffle_stack_muddying');

      context.story!.continue_();

      expect(context.story!.currentChoices.length, equals(2));
    });

    // TestAllSequenceTypes
    // Note: Shuffle order is non-deterministic, so we check for components
    // rather than exact match
    test('tests all sequence type', () {
      compileStory(name: 'all_sequence_types');

      final result = context.story!.continueMaximally();
      // Check deterministic parts
      expect(result, contains('Once: one two'));
      expect(result, contains('Stopping: one two two two'));
      expect(result, contains('Default: one two two two'));
      expect(result, contains('Cycle: one two one two'));
      // Shuffle parts - check presence but not order
      expect(result, contains('Shuffle:'));
      expect(result, contains('Shuffle stopping:'));
      expect(result, contains('Shuffle once:'));
    });
  });
}
