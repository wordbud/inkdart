import '../../../runtime_engine/glue.dart';
import 'wrap.dart';

class ParsedGlue extends ParsedWrap<RuntimeGlue> {
  ParsedGlue(super.glue);

  @override
  String get typeName => 'Glue';
}
