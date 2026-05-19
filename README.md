## Inkdart

A Dart port of Inkle's Ink scripting language (compiler & runtime engine).

The package exposes two libraries:

- `package:inkdart/ink_compiler.dart` — compile `.ink` source to the
  JSON runtime format.
- `package:inkdart/ink_runtime_engine.dart` — load compiled JSON and
  drive an interactive story.

### Compiling Ink source

```dart
import 'dart:io';
import 'package:inkdart/ink_compiler.dart';

void main() {
  final source = File('story.ink').readAsStringSync();
  final compiler = Compiler(source);
  final runtimeStory = compiler.compile();

  if (compiler.errors.isNotEmpty || runtimeStory == null) {
    for (final error in compiler.errors) {
      stderr.writeln(error);
    }
    exit(1);
  }

  File('story.json').writeAsStringSync(runtimeStory.toJson());
}
```

### Running a compiled story

```dart
import 'dart:io';
import 'package:inkdart/ink_runtime_engine.dart';

void main() {
  final story = RuntimeStory.fromJson(
    File('story.json').readAsStringSync(),
  );

  while (story.canContinue || story.currentChoices.isNotEmpty) {
    while (story.canContinue) {
      stdout.write(story.continue_());
    }

    if (story.currentChoices.isEmpty) break;

    for (var i = 0; i < story.currentChoices.length; i++) {
      stdout.writeln('${i + 1}. ${story.currentChoices[i].text}');
    }
    stdout.write('> ');
    final pick = int.tryParse(stdin.readLineSync() ?? '');
    if (pick != null) story.chooseChoiceIndex(pick - 1);
  }
}
```

### Example app

See [`example/`](example/) for a full Flutter app that lets you run
bundled preset stories or write and compile your own Ink in an editor.
