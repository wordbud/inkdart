<p align="center">
  <img src="https://raw.githubusercontent.com/wordbud/inkdart/main/doc/images/inkdart-logo.png" alt="Inkdart logo: a fountain-pen nib on a dart, above the word inkdart" width="400">
</p>

## inkdart_runtime

The runtime engine of Inkdart, a Dart port of Inkle's Ink scripting
language. It loads compiled Ink stories (JSON) and drives them
interactively.

On pub.dev: [pub.dev/packages/inkdart_runtime](https://pub.dev/packages/inkdart_runtime)

This package will let you run pre-compiled Ink stories (see 
https://github.com/inkle/ink/blob/master/Documentation/ink_JSON_runtime_format.md
for technical details). For the vast majority of use cases, this is all
you need - you author and compile your Ink stories elsewhere, such as Inkle's
own Inky tool (https://github.com/inkle/inky) and then you can use this package 
(inkdart_runtime) to integrate the interactive story functionality into your 
Dart/Flutter app.

If you ALSO want to build apps that let you create or edit Ink source files,
and compile `.ink` source to JSON, use its sibling package
[`inkdart_compiler`](https://pub.dev/packages/inkdart_compiler).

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

### Status & compatibility

Inkdart targets behavioral parity with the reference C# implementation,
which, as of this release, is as follows:

[ink v1.2.1](https://github.com/inkle/ink/releases/tag/v1.2.1) plus commit
[4011b8c](https://github.com/inkle/ink/commit/4011b8c0a01828c61dd2331613c1038a3a5f294b)
("Fix shared empty list origins being corrupted during assignment").

This will attempt to follow the latest official Ink versions/changes as quickly as
possible. Backwards compatibility with older Ink versions (i.e. stories compiled 
with an earlier version of the Ink compiler) is currently not officially supported.

The test suite is largely ported from upstream test suites of the C#
implementation, as well as inkjs and rust implementation test suites.

### Running a compiled story

```dart
import 'dart:io';
import 'package:inkdart_runtime/inkdart_runtime.dart';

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
    final line = stdin.readLineSync();
    if (line == null) break;
    final pick = int.tryParse(line);
    if (pick != null && pick >= 1 && pick <= story.currentChoices.length) {
      story.chooseChoiceIndex(pick - 1);
    }
  }
}
```

`story.json` can come from `inkdart_compiler`, or from Inkle's own
`inklecate` compiler or Inky editor.

### Example app

See [`example/`](https://github.com/wordbud/inkdart/tree/main/packages/inkdart_runtime/example)
for a Flutter app that lets you pick one of the bundled compiled stories
and play it.
