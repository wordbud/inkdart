# Inkdart example app

A small Flutter app that demonstrates both the compiler and the runtime
engine of the [`inkdart`](https://pub.dev/packages/inkdart) package.

## Running

Platform folders are not checked in. Generate them for your target and run:

```sh
cd example
flutter create .
flutter pub get
flutter run
```

## What's inside

- **Run a preset story** — pick one of the bundled `.ink` files from
  `assets/ink/`. The app compiles it on the fly with `Compiler` and plays
  it through `RuntimeStory`.
- **Create your own story** — type Ink source in the editor and tap
  *Compile & Run*. Compile errors are surfaced inline; on success the
  story is played in the runner.

Drop new `.ink` files into `assets/ink/` and they will appear in the
preset list automatically.
