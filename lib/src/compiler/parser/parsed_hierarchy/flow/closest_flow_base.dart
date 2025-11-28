import '../object.dart';
import 'flow_base.dart';

FlowBase? closestFlowBase(ParsedObject obj) {
  var ancestor = obj.parent;
  while (ancestor != null) {
    if (ancestor is FlowBase) {
      return ancestor;
    }

    ancestor = ancestor.parent;
  }

  return null;
}

