import '../../../../runtime_engine/divert.dart' as runtime;
import '../../../../runtime_engine/object.dart' as runtime;

class SequenceDivertToResolve {
  final runtime.RuntimeDivert divert;
  final RuntimeObject targetContent;

  SequenceDivertToResolve(this.divert, this.targetContent);
}

