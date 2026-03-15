import 'dart:io';

import 'package:inkdart/ink_compiler.dart';
import 'package:inkdart/ink_runtime_engine.dart';

/// Compiles ink file to JSON, then optionally runs the compiled story
void main() {
  final compiler = Compiler(
    File('example/assets/ink/the_intercept.ink').readAsStringSync(),
  );
  final inkStory = compiler.compile()!;

  // Generate JSON
  final jsonString = inkStory.toJson();

  // Save to file
  final outputPath = 'example/assets/compiler_example_generated_output.json';
  File(outputPath).writeAsStringSync(jsonString);

  print('Compiled successfully!');
  print('Errors: ${compiler.errors}');
  print('Warnings: ${compiler.warnings}');

  // Ask the user if they want to run the compiled story
  stdout.write('\nWould you like to run the compiled story? (y/n): ');
  final answer = stdin.readLineSync()?.trim().toLowerCase();
  if (answer != 'y' && answer != 'yes') return;

  print('\n--- Running story ---\n');

  final runtimeStory = RuntimeStory.fromJson(
    File(outputPath).readAsStringSync(),
  );

  while (runtimeStory.canContinue || runtimeStory.currentChoices.isNotEmpty) {
    while (runtimeStory.canContinue) {
      print(runtimeStory.continue_());
    }

    if (runtimeStory.currentChoices.isNotEmpty) {
      for (int i = 0; i < runtimeStory.currentChoices.length; ++i) {
        RuntimeChoice choice = runtimeStory.currentChoices[i];
        print("${"Choice ${i + 1}"}. ${choice.text}");
      }

      stdout.write('Enter a choice number: ');
      final userEnteredChoice = int.tryParse(stdin.readLineSync() ?? '');
      if (userEnteredChoice != null) {
        runtimeStory.chooseChoiceIndex(userEnteredChoice - 1);
      }
    }
  }
}
