import 'package:inkdart_runtime/object_model.dart';

/// Structured form of a single error / warning / author-note from
/// the Ink compiler. Carries the original [message] string alongside
/// any line / column / filename information that could be parsed
/// from it.
///
/// Exposed via the parallel [Compiler.errorDiagnostics],
/// [Compiler.warningDiagnostics], and [Compiler.authorDiagnostics]
/// getters. The legacy `List<String>` getters
/// (`Compiler.errors`/`warnings`/`authorMessages`) continue to work
/// unchanged for callers that don't need the structured form.
class CompilerDiagnostic {
  const CompilerDiagnostic({
    required this.message,
    required this.type,
    this.line,
    this.column,
    this.sourceFile,
  });

  /// The full diagnostic message as the compiler produces it,
  /// including any embedded line/file prefix. Identical to what the
  /// matching entry in the legacy string list contains.
  final String message;

  final InkErrorType type;

  /// 1-based source line, when one could be parsed from [message].
  /// Null otherwise.
  final int? line;

  /// 1-based source column, when available. The current Ink parser
  /// rarely surfaces column information; reserved for future
  /// enhancements.
  final int? column;

  /// Source filename, when present in the message
  /// (`ERROR: 'foo.ink' line 3: …` form).
  final String? sourceFile;

  /// Parses a compiler-formatted message string of the form
  ///   `ERROR: 'optional.ink' line N: actual text`
  /// into a [CompilerDiagnostic]. If the line/file prefix is
  /// absent, the diagnostic still wraps the raw message; line and
  /// sourceFile come back null.
  factory CompilerDiagnostic.fromMessage(String message, InkErrorType type) {
    final fileMatch = RegExp(
      r"^(?:ERROR|WARNING|TODO):\s+'([^']+)'\s+line\s+(\d+):",
    ).firstMatch(message);
    if (fileMatch != null) {
      return CompilerDiagnostic(
        message: message,
        type: type,
        sourceFile: fileMatch.group(1),
        line: int.tryParse(fileMatch.group(2)!),
      );
    }
    final lineOnlyMatch = RegExp(
      r"^(?:ERROR|WARNING|TODO):\s+line\s+(\d+):",
    ).firstMatch(message);
    if (lineOnlyMatch != null) {
      return CompilerDiagnostic(
        message: message,
        type: type,
        line: int.tryParse(lineOnlyMatch.group(1)!),
      );
    }
    return CompilerDiagnostic(message: message, type: type);
  }
}
