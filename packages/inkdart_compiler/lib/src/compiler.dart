import 'package:inkdart_runtime/src/debug_metadata.dart';
import 'package:inkdart_runtime/src/error.dart';
import 'package:inkdart_runtime/src/story.dart';
import 'package:inkdart_runtime/src/value.dart';
import 'package:inkdart_runtime/src/misc_helpers.dart';
import 'compiler_diagnostic.dart';
import 'compiler_options.dart';
import 'debug_source_range.dart';
import 'parser/error_type.dart';
import 'parser/ink_parser.dart';
import 'parser/parsed_hierarchy/story.dart';
import 'stats.dart';

/// Compiles Ink source text into a [RuntimeStory] that can be played
/// by the runtime engine, or serialised via [RuntimeStory.toJson].
///
/// Usage:
///
/// ```dart
/// final compiler = Compiler(inkSource);
/// final story = compiler.compile();
/// if (compiler.errors.isNotEmpty || story == null) {
///   // Compilation failed; inspect `compiler.errors` and bail.
/// } else {
///   File('story.json').writeAsStringSync(story.toJson());
/// }
/// ```
///
/// Diagnostics are accumulated on the compiler instance ([errors],
/// [warnings], [authorMessages]) and, if supplied,
/// [CompilerOptions.errorHandler] is also invoked for each one.
class Compiler {
  //----------------------------
  // INSTANCE VARIABLES

  final List<String> _errors = [];
  final List<String> _warnings = [];
  final List<String> _authorMessages = [];
  final List<CompilerDiagnostic> _errorDiagnostics = [];
  final List<CompilerDiagnostic> _warningDiagnostics = [];
  final List<CompilerDiagnostic> _authorDiagnostics = [];
  final String _inputString;
  final CompilerOptions _options;
  ParsedStory? _parsedStory;
  RuntimeStory? _runtimeStory;
  CompilerInkParser? _parser;
  final List<CompilerDebugSourceRange> _debugSourceRanges = [];

  //----------------------------
  // GETTERS & SETTERS

  /// Critical errors collected during the most recent [compile] call.
  /// A non-empty list means [compile] returned `null` and the story
  /// cannot be run.
  List<String> get errors => _errors;

  /// Non-fatal warnings collected during the most recent [compile]
  /// call. The story is still usable when this list is non-empty.
  List<String> get warnings => _warnings;

  /// Author "TODO"-style notes embedded in the Ink source, surfaced
  /// during the most recent [compile] call.
  List<String> get authorMessages => _authorMessages;

  /// Structured form of [errors]. Each entry carries the original
  /// message string plus any line / file information that could be
  /// parsed from it. Populated in parallel with [errors] — callers
  /// that don't need structured info can keep using [errors].
  List<CompilerDiagnostic> get errorDiagnostics => _errorDiagnostics;

  /// Structured form of [warnings]. See [errorDiagnostics].
  List<CompilerDiagnostic> get warningDiagnostics => _warningDiagnostics;

  /// Structured form of [authorMessages]. See [errorDiagnostics].
  List<CompilerDiagnostic> get authorDiagnostics => _authorDiagnostics;

  /// The Ink source string this compiler was constructed with.
  String get inputString => _inputString;

  /// The [CompilerOptions] this compiler is using.
  CompilerOptions get options => _options;

  /// The parsed AST produced by [compile]. Throws [StateError] if
  /// [compile] has not yet been called.
  ParsedStory get parsedStory {
    if (_parsedStory == null) {
      throw StateError("Parsed story is null");
    }

    return _parsedStory!;
  }

  /// The compiled [RuntimeStory]. Throws [StateError] if compilation
  /// failed or has not yet been run; check [errors] first.
  RuntimeStory get runtimeStory {
    if (_runtimeStory == null) {
      throw StateError("Compilation failed.");
    }

    return _runtimeStory!;
  }

  /// The underlying parser used by [compile]. Throws [StateError] if
  /// [compile] has not yet been called. Exposed primarily for tooling.
  CompilerInkParser get parser {
    if (_parser == null) {
      throw StateError("Parser is null");
    }

    return _parser!;
  }

  /// Source-range debug records gathered by
  /// [retrieveDebugSourceForLatestContent], used by editors to map
  /// runtime output back to the originating Ink source span.
  List<CompilerDebugSourceRange> get debugSourceRanges => _debugSourceRanges;

  //----------------------------
  // CONSTRUCTORS

  /// Creates a compiler for the given [inkSource] string. Pass
  /// [options] to control filename reporting, visit-count behaviour,
  /// error handling, or include resolution.
  Compiler(String inkSource, [CompilerOptions? options])
    : _inputString = inkSource,
      _options = options ?? CompilerOptions();

  //----------------------------
  // PUBLIC METHODS

  /// Parses [inputString] and produces a [RuntimeStory]. Returns
  /// `null` if [errors] is non-empty after the call. May be called
  /// only once per compiler instance.
  RuntimeStory? compile() {
    _parser = CompilerInkParser(
      inputString,
      _options.sourceFilename,
      (String message, InkErrorType type) {
        // Convert InkErrorType back to ErrorType for internal
        // tracking
        CompilerErrorType errorType;
        switch (type) {
          case InkErrorType.author:
            errorType = CompilerErrorType.author;
            break;
          case InkErrorType.warning:
            errorType = CompilerErrorType.warning;
            break;
          case InkErrorType.error:
            errorType = CompilerErrorType.error;
            break;
        }
        _onError(message, errorType);
      },
      null,
      _options.fileHandler,
    );

    _parsedStory = parser.parseStory();

    if (errors.isEmpty) {
      parsedStory.countAllVisits = _options.countAllVisits;
      _runtimeStory = parsedStory.exportRuntime((
        String message,
        InkErrorType type,
      ) {
        // Convert InkErrorType back to ErrorType for internal
        // tracking
        CompilerErrorType errorType;
        switch (type) {
          case InkErrorType.author:
            errorType = CompilerErrorType.author;
            break;
          case InkErrorType.warning:
            errorType = CompilerErrorType.warning;
            break;
          case InkErrorType.error:
            errorType = CompilerErrorType.error;
            break;
        }
        _onError(message, errorType);
      });
    } else {
      _runtimeStory = null;
    }

    return _runtimeStory;
  }

  /// Walks the runtime story's current output stream and appends a
  /// [CompilerDebugSourceRange] for each text fragment, so editors can
  /// map output text back to its originating Ink source span. Results
  /// accumulate in [debugSourceRanges].
  void retrieveDebugSourceForLatestContent() {
    for (final outputObj in runtimeStory.state.outputStream) {
      final textContent = castOrNull<RuntimeStringValue>(outputObj);
      if (textContent != null) {
        final range = CompilerDebugSourceRange(
          length: textContent.value.length,
          debugMetadata: textContent.debugMetadata,
          text: textContent.value,
        );

        _debugSourceRanges.add(range);
      }
    }
  }

  /// Returns word-, knot-, and choice-count statistics for the parsed
  /// story, or `null` if [compile] has not yet been called.
  CompilerStats? generateStats() {
    if (_parsedStory == null) {
      return null;
    }
    return generateStoryStats(_parsedStory!);
  }

  /// Looks up the [RuntimeDebugMetadata] for the character at [offset]
  /// within the accumulated output, falling back to the most recent
  /// preceding metadata if the character itself has none. Returns
  /// `null` if no ranges have been gathered. Requires a prior call to
  /// [retrieveDebugSourceForLatestContent].
  RuntimeDebugMetadata? debugMetadataForContentAtOffset(int offset) {
    var currOffset = 0;

    RuntimeDebugMetadata? lastValidMetadata;
    for (final range in _debugSourceRanges) {
      if (range.debugMetadata != null) {
        lastValidMetadata = range.debugMetadata;
      }

      if (offset >= currOffset && offset < currOffset + range.length) {
        return lastValidMetadata;
      }

      currOffset += range.length;
    }

    return null;
  }

  //----------------------------
  // PRIVATE METHODS

  void _onError(String message, CompilerErrorType errorType) {
    switch (errorType) {
      case CompilerErrorType.author:
        _authorMessages.add(message);
        _authorDiagnostics.add(
          CompilerDiagnostic.fromMessage(message, InkErrorType.author),
        );
        break;

      case CompilerErrorType.warning:
        _warnings.add(message);
        _warningDiagnostics.add(
          CompilerDiagnostic.fromMessage(message, InkErrorType.warning),
        );
        break;

      case CompilerErrorType.error:
        _errors.add(message);
        _errorDiagnostics.add(
          CompilerDiagnostic.fromMessage(message, InkErrorType.error),
        );
        break;
    }

    if (_options.errorHandler != null) {
      // Convert ErrorType to InkErrorType
      InkErrorType inkErrorType;
      switch (errorType) {
        case CompilerErrorType.author:
          inkErrorType = InkErrorType.author;
          break;
        case CompilerErrorType.warning:
          inkErrorType = InkErrorType.warning;
          break;
        case CompilerErrorType.error:
          inkErrorType = InkErrorType.error;
          break;
      }
      _options.errorHandler!(message, inkErrorType);
    }
  }
}
