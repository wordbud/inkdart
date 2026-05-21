import 'dart:io';
import 'package:path/path.dart' as path;
import 'package:test/test.dart';
import 'package:inkdart/src/compiler/parser/ink_parser.dart';
import 'package:inkdart/src/compiler/file_handler/posix_file_handler.dart';
import 'package:inkdart/src/runtime_engine/error.dart';
import 'package:inkdart/src/runtime_engine/story.dart';

// Base paths for test files
final String _baselinePath = path.join(
  Directory.current.path,
  'test',
  'from_inkjs',
  'inkfiles',
);
final String _jsonBaselinePath = path.join(_baselinePath, 'compiled');
final String _inkBaselinePath = path.join(_baselinePath, 'original');

/// Loads a JSON file from the compiled test files
String loadJsonFile(String filename, String category) {
  final content = loadFile(_jsonBaselinePath, '$filename.ink.json', category);
  // Strip BOM if present
  if (content.startsWith('\uFEFF')) {
    return content.substring(1);
  }
  return content;
}

/// Loads an ink file from the original test files
String loadInkFile(String filename, String category) {
  return loadFile(_inkBaselinePath, '$filename.ink', category);
}

/// Loads a file from the specified baseline path
String loadFile(String baselinePath, String filename, String category) {
  final filePath = category.isNotEmpty
      ? path.join(baselinePath, category, filename)
      : path.join(baselinePath, filename);

  return File(filePath).readAsStringSync();
}

/// Test context for managing story state and error tracking
class TestContext {
  RuntimeStory? story;
  String? bytecode;
  bool testingErrors;
  final List<String> errorMessages = [];
  final List<String> warningMessages = [];
  final List<String> authorMessages = [];

  TestContext({this.testingErrors = false});

  /// Error handler callback for compiler/runtime errors
  void onError(String message, InkErrorType type) {
    if (testingErrors) {
      switch (type) {
        case InkErrorType.error:
          errorMessages.add(message);
          break;
        case InkErrorType.warning:
          warningMessages.add(message);
          break;
        case InkErrorType.author:
          authorMessages.add(message);
          break;
      }
    }
  }
}

/// Simplified Test Context when testing directly from a precompiled json file
/// Useful when updating the runtime before having the compiler ready
TestContext fromJsonTestContext(
  String name,
  String category, {
  bool testingErrors = false,
}) {
  final context = TestContext(testingErrors: testingErrors);
  final jsonContent = loadJsonFile(name, category);
  context.story = RuntimeStory.fromJson(jsonContent);
  context.bytecode = context.story!.toJson();

  return context;
}

/// Creates a default test context by compiling an ink file
TestContext makeDefaultTestContext(
  String name,
  String category, {
  bool countAllVisits = false,
  bool testingErrors = false,
}) {
  final context = TestContext(testingErrors: testingErrors);

  final rootDir = category.isNotEmpty
      ? path.join(_inkBaselinePath, category)
      : _inkBaselinePath;

  final fileHandler = PosixFileHandler(rootDir);
  final ink = loadInkFile(name, category);

  final parser = CompilerInkParser(
    ink,
    null, // filename
    (String message, InkErrorType type) {
      context.onError(message, type);
    },
    null, // rootParser
    fileHandler,
  );

  final parsedStory = parser.parseStory();

  if (!testingErrors) {
    expect(parsedStory, isNotNull);
  }

  if (context.errorMessages.isNotEmpty) {
    return context;
  }

  parsedStory.countAllVisits = countAllVisits;
  context.story = parsedStory.exportRuntime((
    String message,
    InkErrorType type,
  ) {
    context.onError(message, type);
  });

  if (!testingErrors) {
    expect(context.story, isNotNull);
  }

  if (context.story == null) {
    return context;
  }

  context.bytecode = context.story!.toJson();

  return context;
}

/// Custom matcher to check if a list contains a string containing a substring
Matcher containsStringContaining(String substring) {
  return predicate<List<String>>((List<String> list) {
    return list.any((item) => item.contains(substring));
  }, 'contains a string containing "$substring"');
}
