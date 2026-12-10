import 'dart:io';

import 'package:inkdart_runtime/inkdart_runtime.dart';

/// A story compiled from this Ink source:
///
/// ```ink
/// You find a door in the hedge.
/// * [Open it]
///   It swings open onto a moonlit garden.
/// * [Walk on]
///   You leave it be, and wonder about it for years.
/// - THE END
/// ```
///
/// Compile your own with `inkdart_compiler`, or with Inkle's `inklecate`
/// or Inky.
const storyJson = r'''
{"inkVersion":21,"root":[["^You find a door in the hedge.","\n","ev","str","^Open it","/str","/ev",{"*":"0.c-0","flg":20},"ev","str","^Walk on","/str","/ev",{"*":"0.c-1","flg":20},{"c-0":["\n","^It swings open onto a moonlit garden.","\n",{"->":"0.g-0"},{"#f":5}],"c-1":["\n","^You leave it be, and wonder about it for years.","\n",{"->":"0.g-0"},{"#f":5}],"g-0":["^THE END","\n",["done",{"#n":"g-1"}],null]}],"done",null],"listDefs":{}}
''';

void main() {
  final story = RuntimeStory.fromJson(storyJson);

  while (story.canContinue || story.currentChoices.isNotEmpty) {
    while (story.canContinue) {
      stdout.write(story.continue_());
    }

    if (story.currentChoices.isEmpty) break;

    for (var i = 0; i < story.currentChoices.length; i++) {
      stdout.writeln('${i + 1}. ${story.currentChoices[i].text}');
    }
    stdout.write('> ');
    final line = stdin.readLineSync();
    if (line == null) break;
    final pick = int.tryParse(line);
    if (pick != null && pick >= 1 && pick <= story.currentChoices.length) {
      story.chooseChoiceIndex(pick - 1);
    }
  }
}
