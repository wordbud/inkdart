import '../runtime_engine/debug_metadata.dart';
import '../runtime_engine/error.dart';
import '../runtime_engine/story.dart';
import '../runtime_engine/value.dart';
import '../misc_helpers.dart';
import 'compiler_options.dart';
import 'debug_source_range.dart';
import 'parser/error_type.dart';
import 'parser/ink_parser.dart';
import 'parser/parsed_hierarchy/story.dart';
import 'stats.dart';

export 'compiler_options.dart';
export 'parser/ink_parser.dart';
export 'parser/statement_level.dart';
export 'file_handler/json_file_handler.dart';
export '../runtime_engine/story.dart';

class Compiler {
  //----------------------------
  // INSTANCE VARIABLES

  final List<String> _errors = [];
  final List<String> _warnings = [];
  final List<String> _authorMessages = [];
  final String _inputString;
  final CompilerOptions _options;
  ParsedStory? _parsedStory;
  RuntimeStory? _runtimeStory;
  CompilerInkParser? _parser;
  final List<CompilerDebugSourceRange> _debugSourceRanges = [];

  //----------------------------
  // GETTERS & SETTERS

  List<String> get errors => _errors;
  List<String> get warnings => _warnings;
  List<String> get authorMessages => _authorMessages;
  String get inputString => _inputString;
  CompilerOptions get options => _options;

  ParsedStory get parsedStory {
    if (_parsedStory == null) {
      throw StateError("Parsed story is null");
    }

    return _parsedStory!;
  }

  RuntimeStory get runtimeStory {
    if (_runtimeStory == null) {
      throw StateError("Compilation failed.");
    }

    return _runtimeStory!;
  }

  CompilerInkParser get parser {
    if (_parser == null) {
      throw StateError("Parser is null");
    }

    return _parser!;
  }

  List<CompilerDebugSourceRange> get debugSourceRanges => _debugSourceRanges;

  //----------------------------
  // CONSTRUCTORS

  Compiler(String inkSource, [CompilerOptions? options])
    : _inputString = inkSource,
      _options = options ?? CompilerOptions();

  //----------------------------
  // PUBLIC METHODS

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

  CompilerStats? generateStats() {
    if (_parsedStory == null) {
      return null;
    }
    return generateStoryStats(_parsedStory!);
  }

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
        break;

      case CompilerErrorType.warning:
        _warnings.add(message);
        break;

      case CompilerErrorType.error:
        _errors.add(message);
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
