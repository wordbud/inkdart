import 'package:inkdart_runtime/object_model.dart';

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
