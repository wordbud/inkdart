import '../../../../runtime_engine/divert.dart' as runtime;
import '../../../../runtime_engine/object.dart' as runtime;

class GatherPointToResolve {
  final runtime.RuntimeDivert divert;
  final RuntimeObject targetRuntimeObj;

  GatherPointToResolve(this.divert, this.targetRuntimeObj);
}

