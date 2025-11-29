import 'flow/flow_base.dart';
import 'flow/flow_level.dart';
import 'identifier.dart';
import 'object.dart';
import 'story.dart';

class ParsedKnot extends ParsedFlowBase {
  @override
  ParsedFlowLevel get flowLevel => ParsedFlowLevel.knot;

  ParsedKnot(
    ParsedIdentifier super.name,
    List<ParsedObject> super.topLevelObjects,
    super.args,
    super.isFunction,
  );

  @override
  String get typeName => isFunction ? 'Function' : 'Knot';

  @override
  void resolveReferences(ParsedStory context) {
    super.resolveReferences(context);

    final parentStory = story;

    // Enforce rule that stitches must not have the same
    // name as any knots that exist in the story
    for (final entry in subFlowsByName.entries) {
      final stitchName = entry.key;
      final knotWithStitchName = parentStory.contentWithNameAtLevel(
        stitchName,
        ParsedFlowLevel.knot,
        false,
      );

      if (knotWithStitchName != null) {
        final stitch = entry.value;
        final errorMsg =
            'Stitch \'${stitch.name}\' has the same name as a knot (on ${knotWithStitchName.debugMetadata})';
        error(errorMsg, stitch);
      }
    }
  }
}
