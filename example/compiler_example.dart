import 'dart:io';

import 'package:inkdart/ink_compiler.dart';

/// Compiles ink file to JSON
void main() {
  final compiler = Compiler(
    File('example/assets/ink/the_intercept.ink').readAsStringSync(),
  );
  final inkStory = compiler.compile()!;

  // Generate JSON
  final jsonString = inkStory.toJson();

  // Save to file
  File('output.json').writeAsStringSync(jsonString);

  print('Compiled successfully!');
  print('Errors: ${compiler.errors}');
  print('Warnings: ${compiler.warnings}');
}
