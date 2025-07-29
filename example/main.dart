import 'dart:io';

import 'package:inkdart/src/runtime_engine/story.dart' show RuntimeStory;

void main() {
  final story = RuntimeStory.fromJson(
    File('example/assets/basic.json').readAsStringSync(),
    // File('example/assets/crime_scene.json').readAsStringSync(),
    // File('example/assets/pontoon_game.json').readAsStringSync(),
    // File('example/assets/swindlestones.json').readAsStringSync(),
    // File('example/assets/the_intercept.json').readAsStringSync(),
  );

  // ------------
  stdout.write('Enter a number: ');
  var input = stdin.readLineSync();
  print('Hello $input');
}
