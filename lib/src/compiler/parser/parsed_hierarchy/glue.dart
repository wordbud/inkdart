import '../../../runtime_engine/glue.dart';
import 'wrap.dart';

class ParsedGlue extends ParsedWrap<RuntimeGlue> {
  //----------------------------
  // CONSTRUCTORS

  ParsedGlue(super.glue);

  //----------------------------
  // GETTERS & SETTERS

  @override
  String get typeName => 'Glue';
}
