import '../../../../runtime_engine/glue.dart';
import 'wrap.dart';

class Glue extends Wrap<RuntimeGlue> {
  Glue(RuntimeGlue glue) : super(glue);

  @override
  String get typeName => 'Glue';
}

