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

### Packages

This repository holds two packages:

| Package | What it does |
| ------- | ------------ |
| [`inkdart_runtime`](packages/inkdart_runtime) | Loads compiled Ink stories (JSON) and drives them interactively. |
| [`inkdart_compiler`](packages/inkdart_compiler) | Compiles `.ink` source to the JSON runtime format. Depends on `inkdart_runtime`. |

An app that only plays precompiled stories needs just `inkdart_runtime`.
An app that compiles Ink source at runtime needs both.

### Status & compatibility

Inkdart targets behavioral parity with the reference C# implementation.
The test suite is largely ported from upstream test suites of the C#
implementation, as well as inkjs and rust implementation test suites.

### Example app

See
[`packages/inkdart_compiler/example/`](packages/inkdart_compiler/example)
for a full Flutter app that lets you run bundled preset stories or
write and compile your own Ink in an editor.

### Development

The repository is a [pub workspace](https://dart.dev/tools/pub/workspaces):
run `flutter pub get` once at the root to resolve every package (the
example app needs the Flutter SDK), then `dart test` inside
`packages/inkdart_runtime` or `packages/inkdart_compiler`.
