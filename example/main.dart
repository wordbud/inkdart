import 'dart:io';

import 'package:inkdart/inkdart.dart';

void main() {
  final inkStory = RuntimeStory.fromJson(
    // File('example/assets/hello_world.json').readAsStringSync(),
    File('example/assets/basic.json').readAsStringSync(),
    // File('example/assets/crime_scene.json').readAsStringSync(),
    // File('example/assets/pontoon_game.json').readAsStringSync(),
    // File('example/assets/swindlestones.json').readAsStringSync(),
    // File('example/assets/the_intercept.json').readAsStringSync(),
  );
  // ------------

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
