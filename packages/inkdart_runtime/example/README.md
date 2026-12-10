# inkdart_runtime example

The example for `inkdart_runtime` is the Inkdart example app, a small
Flutter app shared with
[`inkdart_compiler`](https://pub.dev/packages/inkdart_compiler): it
compiles its bundled Ink stories (or Ink you type into its editor) with
the compiler, and plays them with this package's `RuntimeStory`.

**[See the app on GitHub](https://github.com/wordbud/inkdart/tree/main/packages/inkdart_compiler/example)**,
where its README says how to run it. It also ships as
`inkdart_compiler`'s example.

## The play loop

The app's
[`lib/widgets/story_view.dart`](https://github.com/wordbud/inkdart/blob/main/packages/inkdart_compiler/example/lib/widgets/story_view.dart)
drives the story. With the UI stripped away, it does this:

```dart
import 'package:inkdart_runtime/inkdart_runtime.dart';

late RuntimeStory _story;
final List<String> _output = [];
String? _runtimeError;

// Collect output up to the next choice point or the end of the story.
void _drainContinuables() {
  try {
    while (_story.canContinue) {
      final line = _story.continue_();
      if (line.trim().isNotEmpty) {
        _output.add(line.trimRight());
      }
    }
  } on RuntimeStoryException catch (e) {
    _runtimeError = e.toString();
  }
}

// When the player taps a choice, advance by its index and collect again.
void _choose(int index) {
  _output.add('› ${_story.currentChoices[index].text ?? ''}');
  _story.chooseChoiceIndex(index);
  _drainContinuables();
}

// The story has ended when there is nothing to continue and no choices.
bool get ended => !_story.canContinue && _story.currentChoices.isEmpty;
```

The app gets its `RuntimeStory` from `Compiler(source).compile()`. An app
that ships compiled stories instead loads each one with
`RuntimeStory.fromJson(json)`, and plays it the same way.
