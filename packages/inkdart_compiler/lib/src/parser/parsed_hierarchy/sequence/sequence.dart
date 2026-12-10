import 'package:inkdart_runtime/src/container.dart';
import 'package:inkdart_runtime/src/control_command.dart';
import 'package:inkdart_runtime/src/divert.dart';
import 'package:inkdart_runtime/src/native_function_call.dart';
import 'package:inkdart_runtime/src/object.dart';
import 'package:inkdart_runtime/src/value.dart';
import '../content_list.dart';
import '../object.dart';
import '../story.dart';
import '../weave.dart';
import 'sequence_divert_to_resolve.dart';
import 'sequence_type.dart';

class ParsedSequence extends ParsedObject {
  //----------------------------
  // INSTANCE VARIABLES

  final List<ParsedSequenceDivertToResolve> _sequenceDivertsToResolve = [];
  late final List<ParsedObject> _sequenceElements;
  // Store as int to support combined bit flags (e.g., shuffle | once)
  final int _sequenceType;

  //----------------------------
  // CONSTRUCTORS

  ParsedSequence(
    List<ParsedContentList> elementContentLists,
    this._sequenceType,
  ) : super() {
    _sequenceElements = [];

    for (final elementContentList in elementContentLists) {
      final contentObjs = elementContentList.content;
      ParsedObject? seqElObject;

      // Don't attempt to create a weave for the sequence element if the
      // content list is empty. Weaves don't like it!
      if (contentObjs.isEmpty) {
        seqElObject = elementContentList;
      } else {
        seqElObject = ParsedWeave(contentObjs);
      }

      _sequenceElements.add(seqElObject);
      addContent(seqElObject);
    }
  }

  //----------------------------
  // GETTERS & SETTERS

  @override
  String get typeName => 'Sequence';

  //----------------------------
  // PUBLIC METHODS

  // Generate runtime code that looks like:
  //
  //   chosenIndex = MIN(sequence counter, num elements) e.g. for
  //   "Stopping"
  //   if chosenIndex == 0, divert to s0
  //   if chosenIndex == 1, divert to s1  [etc]
  //
  //   - s0:
  //      <content for sequence element>
  //      divert to no-op
  //   - s1:
  //      <content for sequence element>
  //      divert to no-op
  //   - s2:
  //      empty branch if using "once"
  //      divert to no-op
  //
  //    no-op
  //
  @override
  RuntimeObject? generateRuntimeObject() {
    final container = RuntimeContainer();
    container.visitsShouldBeCounted = true;
    container.countingAtStartOnly = true;

    _sequenceDivertsToResolve.clear();

    // Get sequence read count
    container.addContentObj(RuntimeControlCommand.evalStart());
    container.addContentObj(RuntimeControlCommand.visitIndex());

    final once = (_sequenceType & ParsedSequenceType.once.value) > 0;
    final cycle = (_sequenceType & ParsedSequenceType.cycle.value) > 0;
    final stopping = (_sequenceType & ParsedSequenceType.stopping.value) > 0;
    final shuffle = (_sequenceType & ParsedSequenceType.shuffle.value) > 0;

    var seqBranchCount = _sequenceElements.length;
    if (once) {
      seqBranchCount += 1;
    }

    // Chosen sequence index:
    //  - Stopping: take the MIN(read count, num elements - 1)
    //  - Once: take the MIN(read count, num elements) (the last one being
    //    empty)
    if (stopping || once) {
      //var limit = stopping ? seqBranchCount-1 : seqBranchCount;
      container.addContentObj(RuntimeIntValue(seqBranchCount - 1));
      container.addContentObj(RuntimeNativeFunctionCall.callWithName('MIN'));
    } else if (cycle) {
      // - Cycle: take (read count % num elements)
      container.addContentObj(RuntimeIntValue(_sequenceElements.length));
      container.addContentObj(RuntimeNativeFunctionCall.callWithName('%'));
    }

    // Shuffle
    if (shuffle) {
      // Create point to return to when sequence is complete
      final postShuffleNoOp = RuntimeControlCommand.noOp();

      // When visitIndex == lastIdx, we skip the shuffle
      if (once || stopping) {
        // if( visitIndex == lastIdx ) -> skipShuffle
        final lastIdx = stopping
            ? _sequenceElements.length - 1
            : _sequenceElements.length;

        container.addContentObj(RuntimeControlCommand.duplicate());
        container.addContentObj(RuntimeIntValue(lastIdx));
        container.addContentObj(RuntimeNativeFunctionCall.callWithName('=='));

        final skipShuffleDivert = RuntimeDivert();
        skipShuffleDivert.isConditional = true;
        container.addContentObj(skipShuffleDivert);

        _addDivertToResolve(skipShuffleDivert, postShuffleNoOp);
      }

      // This one's a bit more complex! Choose the index at runtime.
      var elementCountToShuffle = _sequenceElements.length;
      if (stopping) {
        elementCountToShuffle -= 1;
      }

      container.addContentObj(RuntimeIntValue(elementCountToShuffle));
      container.addContentObj(RuntimeControlCommand.sequenceShuffleIndex());
      if (once || stopping) {
        container.addContentObj(postShuffleNoOp);
      }
    }

    container.addContentObj(RuntimeControlCommand.evalEnd());

    // Create point to return to when sequence is complete
    final postSequenceNoOp = RuntimeControlCommand.noOp();

    // Each of the main sequence branches, and one extra empty branch if we
    // have a "once" sequence.
    for (var elIndex = 0; elIndex < seqBranchCount; elIndex += 1) {
      // This sequence element:
      //  if( chosenIndex == this index ) divert to this sequence element
      // duplicate chosen sequence index, since it'll be consumed by "=="
      container.addContentObj(RuntimeControlCommand.evalStart());
      container.addContentObj(RuntimeControlCommand.duplicate());
      container.addContentObj(RuntimeIntValue(elIndex));
      container.addContentObj(RuntimeNativeFunctionCall.callWithName('=='));
      container.addContentObj(RuntimeControlCommand.evalEnd());

      // Divert branch for this sequence element
      final sequenceDivert = RuntimeDivert();
      sequenceDivert.isConditional = true;
      container.addContentObj(sequenceDivert);

      RuntimeContainer contentContainerForSequenceBranch;

      // Generate content for this sequence element
      if (elIndex < _sequenceElements.length) {
        final el = _sequenceElements[elIndex];
        contentContainerForSequenceBranch =
            el.runtimeObject as RuntimeContainer;
      } else {
        // Final empty branch for "once" sequences
        contentContainerForSequenceBranch = RuntimeContainer();
      }

      contentContainerForSequenceBranch.name = 's$elIndex';
      contentContainerForSequenceBranch.insertContent(
        RuntimeControlCommand.popEvaluatedValue(),
        0,
      );

      // When sequence element is complete, divert back to end of sequence
      final seqBranchCompleteDivert = RuntimeDivert();
      contentContainerForSequenceBranch.addContentObj(seqBranchCompleteDivert);
      container.addToNamedContentOnly(contentContainerForSequenceBranch);

      // Save the diverts for reference resolution later (in
      // ResolveReferences)
      _addDivertToResolve(sequenceDivert, contentContainerForSequenceBranch);
      _addDivertToResolve(seqBranchCompleteDivert, postSequenceNoOp);
    }

    container.addContentObj(postSequenceNoOp);

    return container;
  }

  @override
  void resolveReferences(ParsedStory context) {
    super.resolveReferences(context);

    for (final toResolve in _sequenceDivertsToResolve) {
      toResolve.divert.targetPath = toResolve.targetContent.path;
    }
  }

  //----------------------------
  // PRIVATE METHODS

  void _addDivertToResolve(RuntimeDivert divert, RuntimeObject targetContent) {
    _sequenceDivertsToResolve.add(
      ParsedSequenceDivertToResolve(divert, targetContent),
    );
  }
}
