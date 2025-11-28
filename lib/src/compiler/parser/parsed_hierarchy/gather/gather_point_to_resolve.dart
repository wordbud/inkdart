import '../../../../runtime_engine/divert.dart';
import '../../../../runtime_engine/object.dart';

class GatherPointToResolve {
  final RuntimeDivert divert;
  final RuntimeObject targetRuntimeObj;

  GatherPointToResolve(this.divert, this.targetRuntimeObj);
}
