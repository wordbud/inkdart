import 'dart:io';

import 'package:inkdart/src/runtime_engine/story.dart' show RuntimeStory;

void main() {
  final story = RuntimeStory.fromJson(
    File('assets/the_intercept.json').readAsStringSync(),
  );

  // ------------
  stdout.write('Enter a number: ');
  var input = stdin.readLineSync();
  print('Hello $input');
}
