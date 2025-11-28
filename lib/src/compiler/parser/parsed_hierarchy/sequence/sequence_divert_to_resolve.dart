import '../../../../runtime_engine/divert.dart';
import '../../../../runtime_engine/object.dart';

class SequenceDivertToResolve {
  final RuntimeDivert divert;
  final RuntimeObject targetContent;

  SequenceDivertToResolve(this.divert, this.targetContent);
}
