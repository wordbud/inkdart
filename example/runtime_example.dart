import 'dart:io';

import 'package:inkdart/ink_runtime_engine.dart';

/// Loads pre-compiled ink JSON file and runs the story
void main() {
  final inkStory = RuntimeStory.fromJson(
    File(
      'example/assets/compiled_ink_json/the_intercept.json',
    ).readAsStringSync(),
  );

  while (inkStory.canContinue || inkStory.currentChoices.isNotEmpty) {
    while (inkStory.canContinue) {
      print(inkStory.continue_());
    }

    if (inkStory.currentChoices.isNotEmpty) {
      for (int i = 0; i < inkStory.currentChoices.length; ++i) {
        RuntimeChoice choice = inkStory.currentChoices[i];
        print("${"Choice ${i + 1}"}. ${choice.text}");
      }

      // user choice input
      stdout.write('Enter a choice number: ');
      final userEnteredChoice = int.tryParse(stdin.readLineSync() ?? '');
      if (userEnteredChoice != null) {
        inkStory.chooseChoiceIndex(userEnteredChoice - 1);
      }
    }
  }
}
