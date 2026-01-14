import '../../../../runtime_engine/divert.dart';
import '../../../../runtime_engine/object.dart';

class ParsedGatherPointToResolve {
  final RuntimeDivert divert;
  final RuntimeObject targetRuntimeObj;

  ParsedGatherPointToResolve(this.divert, this.targetRuntimeObj);
}
