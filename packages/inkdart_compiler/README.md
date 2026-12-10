<p align="center">
  <img src="https://raw.githubusercontent.com/wordbud/inkdart/main/doc/images/inkdart-logo.png" alt="Inkdart logo: a fountain-pen nib on a dart, above the word inkdart" width="400">
</p>

## inkdart_compiler

The compiler of Inkdart, a Dart port of Inkle's Ink scripting language.
It compiles `.ink` source to the JSON runtime format.

On pub.dev: [pub.dev/packages/inkdart_compiler](https://pub.dev/packages/inkdart_compiler)

This package lets you build Dart/Flutter apps where you can create/edit
Ink story source files, and compile them to their JSON runtime format. 

The compiled story plays in its sibling package
[`inkdart_runtime`](https://pub.dev/packages/inkdart_runtime), which this
package depends on.

In the vast majority of cases, what you probably want is the lighter-weight
`inkdart_runtime` package, instead of this one. You only need this compiler
package if you not only want to have playable stories in your app, but want
to build your own Ink editor functionality in your app.
Note that Ink already has an official Ink editor, Inky (https://github.com/inkle/inky).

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
The test suite also checks that the compiler's JSON output matches the
reference compiler's (`inklecate`'s) byte for byte on four of Inkle's
sample stories.

### Compiling Ink source

```dart
import 'dart:io';
import 'package:inkdart_compiler/inkdart_compiler.dart';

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

`compile()` returns a `RuntimeStory` from `inkdart_runtime`, ready to
play straight away; import
`package:inkdart_runtime/inkdart_runtime.dart` to name its type or to
load saved JSON.

### Example app

See [`example/`](https://github.com/wordbud/inkdart/tree/main/packages/inkdart_compiler/example)
for a full Flutter app that lets you run bundled preset stories or
write and compile your own Ink in an editor.
