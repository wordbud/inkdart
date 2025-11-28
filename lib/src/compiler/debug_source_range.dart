import '../../runtime_engine/debug_metadata.dart';

class DebugSourceRange {
  final int length;
  final RuntimeDebugMetadata? debugMetadata;
  String text;

  DebugSourceRange({
    required this.length,
    this.debugMetadata,
    required this.text,
  });
}

