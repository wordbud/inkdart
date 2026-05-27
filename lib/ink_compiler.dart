/// Compiles Ink source text into the JSON runtime format consumed by
/// [package:inkdart/ink_runtime_engine.dart].
///
/// The entry point is [Compiler]: construct it with the source string,
/// call [Compiler.compile], and check [Compiler.errors] before reading
/// the resulting [RuntimeStory]. Pass a [CompilerOptions] instance to
/// adjust source-filename reporting, visit-count behaviour, or to
/// inject an error/file handler.
library;

export 'src/compiler/compiler.dart' show Compiler;
export 'src/compiler/compiler_diagnostic.dart' show CompilerDiagnostic;
export 'src/compiler/compiler_options.dart' show CompilerOptions;
export 'src/runtime_engine/error.dart' show InkErrorType;
