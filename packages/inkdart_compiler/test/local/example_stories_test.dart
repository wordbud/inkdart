import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:test/test.dart';

import 'package:inkdart_compiler/inkdart_compiler.dart';

/// Checks that inkdart_runtime's example app plays the same stories this
/// package's example app compiles: every `.ink` file in
/// `example/assets/ink/` has a compiled `.json` twin in
/// `../inkdart_runtime/example/assets/compiled_ink_json/`, and that JSON is
/// what the compiler makes from the source.
///
/// Run with `INKDART_UPDATE_EXAMPLE_STORIES=1` to rewrite the runtime
/// example's JSON from the sources.
void main() {
  final inkDir = Directory(path.join('example', 'assets', 'ink'));
  final jsonDir = Directory(
    path.join(
      '..',
      'inkdart_runtime',
      'example',
      'assets',
      'compiled_ink_json',
    ),
  );
  final update = Platform.environment['INKDART_UPDATE_EXAMPLE_STORIES'] == '1';

  // The runtime package sits beside this one only in the inkdart repo, not
  // in this package's published archive.
  final skip = jsonDir.parent.parent.existsSync()
      ? false
      : 'inkdart_runtime is not beside this package';

  List<String> namesIn(Directory dir, String ext) =>
      dir
          .listSync()
          .where((f) => f.path.endsWith(ext))
          .map((f) => path.basenameWithoutExtension(f.path))
          .toList()
        ..sort();

  test('both examples bundle the same stories', () {
    expect(namesIn(jsonDir, '.json'), namesIn(inkDir, '.ink'));
  }, skip: update ? 'updating' : skip);

  for (final name in namesIn(inkDir, '.ink')) {
    test('$name.json is $name.ink compiled', () {
      final compiler = Compiler(
        File(path.join(inkDir.path, '$name.ink')).readAsStringSync(),
      );
      final story = compiler.compile();
      expect(compiler.errors, isEmpty);
      final compiled = story!.toJson();

      final jsonFile = File(path.join(jsonDir.path, '$name.json'));
      if (update) {
        jsonFile.writeAsStringSync(compiled);
        return;
      }
      expect(
        jsonDecode(jsonFile.readAsStringSync()),
        jsonDecode(compiled),
        reason:
            '${jsonFile.path} is out of date; rerun this test with '
            'INKDART_UPDATE_EXAMPLE_STORIES=1 to regenerate it.',
      );
    }, skip: skip);
  }
}
