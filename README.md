<p align="center">
  <img src="doc/images/inkdart-logo.png" alt="Inkdart logo: a fountain-pen nib on a dart, above the word inkdart" width="400">
</p>

## Inkdart

A Dart port of Inkle's Ink scripting language (compiler & runtime engine).

### What is Ink?

[Ink](https://www.inklestudios.com/ink/) is a narrative scripting
language created by [Inkle](https://www.inklestudios.com/) for writing
interactive branching stories — used in titles like _80 Days_, _Heaven's
Vault_, and _Sorcery!_. Ink source is compiled to a JSON runtime format
that the runtime engine then steps through, presenting text and offering
choices. The reference implementation lives at
[inkle/ink](https://github.com/inkle/ink) (C#); Inkdart is a faithful
Dart port of both the compiler and runtime so you can author and play
Ink stories in pure Dart or Flutter apps.

### Libraries

The package exposes two libraries:

- `package:inkdart/ink_compiler.dart` — compile `.ink` source to the
  JSON runtime format.
- `package:inkdart/ink_runtime_engine.dart` — load compiled JSON and
  drive an interactive story.

### Status & compatibility

Inkdart targets behavioral parity with the reference C# implementation.
The test suite is largely ported from upstream test suites of the C#
implementation, as well as inkjs and rust implementation test suites.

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

See [`example/`](https://github.com/wordbud/inkdart/tree/main/example)
for a full Flutter app that lets you run bundled preset stories or
write and compile your own Ink in an editor.
