# Inkdart example app

A small Flutter app that demonstrates both the compiler
([`inkdart_compiler`](https://pub.dev/packages/inkdart_compiler)) and the
runtime engine ([`inkdart_runtime`](https://pub.dev/packages/inkdart_runtime)).
It is intentionally thin so the inkdart API stays in plain sight — read
`lib/widgets/story_view.dart` first if you want to see the runtime loop.

## Running

Platform folders are not checked in. Generate them for your target and
run:

```sh
cd packages/inkdart_compiler/example
flutter create .
flutter pub get
flutter run
```

To scaffold only a specific platform — macOS, for example — pass
`--platforms` to `flutter create`:

```sh
cd packages/inkdart_compiler/example
flutter create --platforms=macos .
flutter pub get
flutter run -d macos
```

Swap `macos` for `ios`, `android`, `linux`, `windows`, or `web` to
target a different platform (or pass a comma-separated list).

## What's inside

Two modes are exposed from the home screen:

- **Run a preset story** — pick one of the bundled `.ink` files from
  `assets/ink/`. The app loads the source via `rootBundle`, compiles it
  on the fly with `Compiler`, and plays the result through
  `RuntimeStory`.
- **Create your own story** — type Ink source in the editor and tap
  _Compile & Run_. Compile errors and warnings are surfaced inline; on
  success the story is handed to the same runner used for presets.

Drop new `.ink` files into `assets/ink/` and they appear in the preset
list automatically — the picker enumerates the asset bundle at runtime
via `AssetManifest`, so no code changes are needed.

## Bundled stories

These come from the official examples provided by Inkle in their Inky app.

| File                | What it shows                                                                                               |
| ------------------- | ----------------------------------------------------------------------------------------------------------- |
| `hello_world.ink`   | The smallest possible story — a single line of output.                                                      |
| `basic.ink`         | Nested choices and gather points (`-`, `*`, `* *`, `- -`).                                                  |
| `crime_scene.ink`   | Ink lists and list state, adapted from the _Writing with Ink_ lists chapter.                                |
| `pontoon_game.ink`  | A complete card game (~900 lines) exercising variables, knots/stitches, functions, and external randomness. |
| `swindlestones.ink` | A bluffing dice game built on Ink lists (~600 lines).                                                       |
| `the_intercept.ink` | A long-form Inkle sample (~1700 lines) exercising most language features at once.                           |

## Where to look in the code

The integration is split across just a handful of files:

- `lib/main.dart` — `MaterialApp` entry point.
- `lib/pages/home_page.dart` — mode selector (preset vs. editor).
- `lib/pages/story_picker_page.dart` — enumerates `assets/ink/`, loads
  the source, and compiles it with `Compiler(source).compile()` before
  navigating to the runner.
- `lib/pages/story_editor_page.dart` — same compile step, driven from a
  `TextField`; renders `compiler.errors` and `compiler.warnings` in an
  inline diagnostics panel.
- `lib/widgets/story_view.dart` — **the runtime loop**. Walks
  `story.canContinue` / `story.continue_()` to collect output, lists
  `story.currentChoices`, advances on `story.chooseChoiceIndex(i)`, and
  catches `RuntimeStoryException` to render a retry screen.

## Minimum integration

The pattern that `story_view.dart` implements, distilled:

```dart
import 'package:inkdart_compiler/inkdart_compiler.dart';
import 'package:inkdart_runtime/inkdart_runtime.dart';

final compiler = Compiler(inkSource);
final RuntimeStory? story = compiler.compile();
if (story == null || compiler.errors.isNotEmpty) {
  // Surface compiler.errors / compiler.warnings to the user.
  return;
}

// Drain output up to the next choice point or the end of the story.
while (story.canContinue) {
  print(story.continue_());
}

// Present choices, then advance by index.
for (final choice in story.currentChoices) {
  print('> ${choice.text}');
}
if (story.currentChoices.isNotEmpty) {
  story.chooseChoiceIndex(0);
  // ...then drain again.
}
```

`continue_()` has a trailing underscore because `continue` is a
reserved word in Dart; everything else matches the names used in the
original Ink runtime.
