import '../argument.dart';
import 'flow/closest_flow_base.dart';
import 'flow/flow_base.dart';
import 'flow/flow_level.dart';
import 'identifier.dart';
import 'object.dart';
import 'story.dart';

class Knot extends FlowBase {
  @override
  FlowLevel get flowLevel => FlowLevel.knot;

  Knot(
    Identifier name,
    List<ParsedObject> topLevelObjects,
    List<Argument>? args,
    bool isFunction,
  ) : super(name, topLevelObjects, args, isFunction);

  @override
  String get typeName => isFunction ? 'Function' : 'Knot';

  @override
  void resolveReferences(Story context) {
    super.resolveReferences(context);

    final parentStory = story;

    // Enforce rule that stitches must not have the same
    // name as any knots that exist in the story
    for (final entry in subFlowsByName.entries) {
      final stitchName = entry.key;
      final knotWithStitchName = parentStory.contentWithNameAtLevel(
        stitchName,
        FlowLevel.knot,
        false,
      );

      if (knotWithStitchName != null) {
        final stitch = entry.value;
        final errorMsg =
            'Stitch \'${stitch.name ?? 'NO STITCH FOUND'}\' has the same name as a knot (on ${knotWithStitchName.debugMetadata})';
        error(errorMsg, stitch);
      }
    }
  }
}

