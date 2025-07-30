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

  // while (true) {
  while (inkStory.canContinue) {
    print('continuing..');
    print(inkStory.continue_());
  }

  if (inkStory.currentChoices.isNotEmpty) {
    for (int i = 0; i < inkStory.currentChoices.length; ++i) {
      RuntimeChoice choice = inkStory.currentChoices[i];
      print("${"Choice ${i + 1}"}. ${choice.text}");
    }

    //...and when the player provides input:
    stdout.write('Enter a choice number: ');
    final index = stdin.readLineSync();
    if (index != null) {
      inkStory.chooseChoiceIndex(int.parse(index));
    }
  }

  //And now you're ready to return to step 1, and present content again.
  // }
}
