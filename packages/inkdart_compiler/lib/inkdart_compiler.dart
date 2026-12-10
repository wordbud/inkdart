/// Compiles Ink source text into the JSON runtime format consumed by
/// `package:inkdart_runtime/inkdart_runtime.dart`.
///
/// The entry point is [Compiler]: construct it with the source string,
/// call [Compiler.compile], and check [Compiler.errors] before reading
/// the resulting [RuntimeStory]. Pass a [CompilerOptions] instance to
/// adjust source-filename reporting, visit-count behaviour, or to
/// inject an error/file handler.
library;

export 'src/compiler.dart' show Compiler;
export 'src/compiler_diagnostic.dart' show CompilerDiagnostic;
export 'src/compiler_options.dart' show CompilerOptions;
export 'package:inkdart_runtime/object_model.dart' show InkErrorType;
