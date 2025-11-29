import 'flow/flow_base.dart';
import 'flow/flow_level.dart';
import 'identifier.dart';
import 'object.dart';

class ParsedStitch extends ParsedFlowBase {
  //----------------------------
  // CONSTRUCTORS

  ParsedStitch(
    ParsedIdentifier super.name,
    List<ParsedObject> super.topLevelObjects,
    super.args,
    super.isFunction,
  );

  //----------------------------
  // GETTERS & SETTERS

  @override
  ParsedFlowLevel get flowLevel => ParsedFlowLevel.stitch;

  @override
  String get typeName => 'Stitch';

  //----------------------------
  // PUBLIC METHODS

  // Fixes TS issue with not being able to access the prototype via
  // `super` in functions attached to the class as properties.
  String baseToString() => super.toString();

  @override
  String toString() {
    return '${parent != null ? '$parent > ' : ''}${baseToString()}';
  }
}
