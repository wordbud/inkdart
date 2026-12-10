import 'dart:io';
import 'dart:math';

import 'package:inkdart_runtime/inkdart_runtime.dart';

/// Continues the story until it can't continue anymore, collecting text output
void nextAll(RuntimeStory story, List<String> text) {
  while (story.canContinue) {
    final line = story.continue_();

    if (line.trim().isNotEmpty) {
      text.add(line.trim());
    }
  }

  if (story.hasError) {
    throw Exception(joinText(story.currentErrors ?? []));
  }
}

/// Joins a list of strings into a single string
String joinText(List<String> text) {
  final sb = StringBuffer();

  for (final s in text) {
    sb.write(s);
  }

  return sb.toString();
}

/// Runs a story with optional choice selection
List<String> runStory(
  String filename,
  List<int>? choiceList,
  List<String> errors,
) {
  // 1) Load story
  final json = getJsonString(filename);

  final story = RuntimeStory.fromJson(json);

  final text = <String>[];

  int choiceListIndex = 0;

  final random = Random();

  while (story.canContinue || story.currentChoices.isNotEmpty) {
    // 2) Game content, line by line
    while (story.canContinue) {
      final line = story.continue_();
      text.add(line);
    }

    if (story.hasError) {
      for (final errorMsg in story.currentErrors ?? []) {
        print(errorMsg);
        errors.add(errorMsg);
      }
    }

    // 3) Display story.current_choices list, allow player to choose one
    final currentChoices = story.currentChoices;
    if (currentChoices.isNotEmpty) {
      final len = currentChoices.length;

      for (final choice in currentChoices) {
        text.add('${choice.text}\n');
      }

      if (choiceList != null) {
        if (choiceListIndex < choiceList.length) {
          story.chooseChoiceIndex(choiceList[choiceListIndex]);
          choiceListIndex++;
        } else {
          final randomChoiceIndex = random.nextInt(len);
          story.chooseChoiceIndex(randomChoiceIndex);
        }
      } else {
        final randomChoiceIndex = random.nextInt(len);
        story.chooseChoiceIndex(randomChoiceIndex);
      }
    }
  }

  return text;
}

/// Gets JSON string from file
String getJsonString(String filename) {
  var path = File(filename);

  final json = path.readAsStringSync();
  return json;
}

/// Checks if the story has ended
bool isEnded(RuntimeStory story) {
  return !story.canContinue && story.currentChoices.isEmpty;
}
