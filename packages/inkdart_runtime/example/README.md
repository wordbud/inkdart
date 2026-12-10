# inkdart_runtime example app

A small Flutter app that plays compiled Ink stories with the
[`inkdart_runtime`](https://pub.dev/packages/inkdart_runtime) package.
It is intentionally thin so the runtime API stays in plain sight — read
`lib/widgets/story_view.dart` first if you want to see the runtime loop.

## Running

Platform folders are not checked in. Generate them for your target and
run:

```sh
cd packages/inkdart_runtime/example
flutter create .
flutter pub get
flutter run
```

To scaffold only a specific platform — macOS, for example — pass
`--platforms` to `flutter create`:

```sh
cd packages/inkdart_runtime/example
flutter create --platforms=macos .
flutter pub get
flutter run -d macos
```

Swap `macos` for `ios`, `android`, `linux`, `windows`, or `web` to
target a different platform (or pass a comma-separated list).

## What's inside

The app opens on a list of the bundled stories in
`assets/compiled_ink_json/`. Pick one: the app loads its JSON via
`rootBundle`, builds a `RuntimeStory` with `RuntimeStory.fromJson`, and
plays it.

Drop new compiled `.json` stories into `assets/compiled_ink_json/` and
they appear in the list automatically — the picker enumerates the asset
bundle at runtime via `AssetManifest`, so no code changes are needed.

## Bundled stories

These are the stories `inkdart_compiler`'s example app bundles as `.ink`
source, compiled to JSON with `inkdart_compiler`. They come from the
official examples provided by Inkle in their Inky app.

| File                 | What it shows                                                                                               |
| -------------------- | ----------------------------------------------------------------------------------------------------------- |
| `hello_world.json`   | The smallest possible story — a single line of output.                                                      |
| `basic.json`         | Nested choices and gather points (`-`, `*`, `* *`, `- -`).                                                  |
| `crime_scene.json`   | Ink lists and list state, adapted from the _Writing with Ink_ lists chapter.                                |
| `pontoon_game.json`  | A complete card game (~900 lines) exercising variables, knots/stitches, functions, and external randomness. |
| `swindlestones.json` | A bluffing dice game built on Ink lists (~600 lines).                                                       |
| `the_intercept.json` | A long-form Inkle sample (~1700 lines) exercising most language features at once.                           |

## Where to look in the code

- `lib/main.dart` — `MaterialApp` entry point.
- `lib/pages/story_picker_page.dart` — enumerates
  `assets/compiled_ink_json/`, loads the JSON, and opens the runner.
- `lib/widgets/story_view.dart` — **the runtime loop**. Walks
  `story.canContinue` / `story.continue_()` to collect output, lists
  `story.currentChoices`, advances on `story.chooseChoiceIndex(i)`, and
  catches `RuntimeStoryException` to render a retry screen.

## Minimum integration

The pattern that `story_view.dart` implements, distilled:

```dart
import 'package:inkdart_runtime/inkdart_runtime.dart';

final story = RuntimeStory.fromJson(json);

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
