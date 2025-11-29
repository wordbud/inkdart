import '../object.dart';
import 'flow_base.dart';

//----------------------------
// GLOBAL PUBLIC FUNCTIONS

ParsedFlowBase? closestFlowBase(ParsedObject obj) {
  var ancestor = obj.parent;
  while (ancestor != null) {
    if (ancestor is ParsedFlowBase) {
      return ancestor;
    }

    ancestor = ancestor.parent;
  }

  return null;
}
