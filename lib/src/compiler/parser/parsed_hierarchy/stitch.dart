import '../argument.dart';
import 'flow/flow_base.dart';
import 'flow/flow_level.dart';
import 'identifier.dart';
import 'object.dart';

class Stitch extends FlowBase {
  @override
  FlowLevel get flowLevel => FlowLevel.stitch;

  Stitch(
    Identifier name,
    List<ParsedObject> topLevelObjects,
    List<Argument>? args,
    bool isFunction,
  ) : super(name, topLevelObjects, args, isFunction);

  @override
  String get typeName => 'Stitch';

  // Fixes TS issue with not being able to access the prototype via `super` in functions
  // attached to the class as properties.
  String baseToString() => super.toString();

  @override
  String toString() {
    return '${parent != null ? '$parent > ' : ''}${baseToString()}';
  }
}

