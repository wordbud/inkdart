import 'package:inkdart_runtime/object_model.dart';
import 'i_file_handler.dart';

/// Options that tune a [Compiler] run.
///
/// All fields are optional. A default-constructed [CompilerOptions] is
/// sufficient for in-memory compilation of a single source string.
class CompilerOptions {
  /// Filename associated with the input source, used in error messages
  /// and debug metadata. `null` if compiling an unnamed string.
  final String? sourceFilename;

  /// Names of compiler plugins to apply. Reserved for future use; the
  /// current Dart port does not load external plugins.
  final List<String> pluginNames;

  /// If `true`, every container in the compiled story tracks a visit
  /// count, not just those explicitly flagged for counting. Useful when
  /// downstream code needs visit data on containers that weren't
  /// authored to record it. Matches the reference compiler's
  /// `countAllVisits` option.
  final bool countAllVisits;

  /// Callback invoked for each compiler diagnostic (author note,
  /// warning, or error). Messages are also collected on the [Compiler]
  /// instance regardless of whether this handler is set.
  final InkErrorHandler? errorHandler;

  /// File handler used to resolve `INCLUDE` directives. Defaults to a
  /// no-op handler suitable for single-file compilation; supply a
  /// `PosixFileHandler` or custom implementation to enable includes.
  final CompilerIFileHandler? fileHandler;

  CompilerOptions({
    this.sourceFilename,
    List<String>? pluginNames,
    this.countAllVisits = false,
    this.errorHandler,
    this.fileHandler,
  }) : pluginNames = pluginNames ?? [];
}
