import 'package:inkdart_runtime/src/debug_metadata.dart';

class CompilerDebugSourceRange {
  final int length;
  final RuntimeDebugMetadata? debugMetadata;
  String text;

  CompilerDebugSourceRange({
    required this.length,
    this.debugMetadata,
    required this.text,
  });
}
