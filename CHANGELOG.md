# Changelog

## [0.3.1] - 2026-12-09

### Added

- Third-party licence notices: `LICENSE` now carries ink's and inkjs's
  MIT notices, a note covering the stories from inkle's the-intercept
  and inky repos, and a pointer to blade-ink-rs's Apache-2.0 licence,
  which ships as `test/from_blade-ink-rs/LICENSE`.
- The inkdart logo at the top of the README.

### Changed

- The package now publishes to pub.dev instead of Wordbud's private
  OnePub registry (`publish_to` removed from `pubspec.yaml`).
- `pubspec.lock` is no longer tracked in git.
- `CLAUDE.md` points at `doc/original_ink_documentation/` for the
  reference docs.

## [0.3.0] - 2026-05-26

### Added

- `CompilerDiagnostic` class and parallel `Compiler.errorDiagnostics`,
  `Compiler.warningDiagnostics`, and `Compiler.authorDiagnostics`
  getters, exposing structured access to compiler messages (source
  file and 1-based line number parsed from the message prefix where
  available). The legacy string-list getters
  (`Compiler.errors`/`warnings`/`authorMessages`) are unchanged, so
  existing callers need no updates.
- `InkErrorType` enum re-exported from `package:inkdart/ink_compiler.dart`,
  carried by each `CompilerDiagnostic` to identify error / warning /
  author messages.
- `RuntimeStory.stringValueResolver` hook (`String Function(String)?`).
  When set, every string-valued operand handed to a native function
  call (`?`, `!?`, `==`, `+`, …) is first passed through the resolver,
  letting consumers route authored text through the runtime as opaque
  placeholders and substitute the real string at evaluation time so
  substring / equality / concat operations observe the same semantics
  as on the raw text.

## [0.2.0] - 2026-05-21

### Added

- Identifier support for Japanese Hiragana (`ぁ`–`ゖ`) and Katakana
  (`゠`–`ー`) character ranges, syncing with upstream ink v1.2.1.
  Ink source can now use these characters in knot, stitch, variable, and
  list names.
- Official Flutter example app under `example/` with two modes: a preset
  story runner (compiles bundled `.ink` files on the fly) and an editor
  that compiles user-entered Ink source with inline error reporting.
- README compile/run snippets so plain-Dart consumers can see how to use
  both libraries at a glance.
- README "What is Ink?" intro and "Status & compatibility" section
  pointing at the ported upstream test suites.
- Dartdoc on the full public API surface: library-level docs on
  `ink_compiler.dart` and `ink_runtime_engine.dart`, and class/member
  docs on `Compiler`, `CompilerOptions`, `RuntimeStory`,
  `RuntimeChoice`, and `RuntimeStoryException`.
- `issue_tracker` URL in `pubspec.yaml`.
- Canonical compiler-output test suite that compiles four reference Ink
  stories (`crime_scene`, `pontoon_game`, `swindlestones`, `the_intercept`)
  and asserts byte-for-byte equivalence with the C# reference compiler's
  JSON output.
- Regression tests for the ink v1.2.1 sync covering the
  `listWithSubRange` semantics fix and the new CJK identifier ranges.

### Changed

- `RuntimeInkList.listWithSubRange(minBound, maxBound)` now treats
  integer bounds as item *values* rather than indices into the sorted
  list, matching upstream ink v1.2.1 (TR-49). Callers passing
  `RuntimeInkList` bounds are unaffected. Callers passing `int` bounds
  intended as positional indices will need to switch to value bounds or
  pre-slice the list themselves.
- Expanded `pubspec.yaml` description so consumers see what the package
  offers (compiler + runtime) at a glance.
- Reworked the package-level export structure: `CompilerOptions` is now
  exported directly from `lib/ink_compiler.dart` rather than chained
  through `compiler.dart`. The four internal re-exports inside
  `lib/src/compiler/compiler.dart` (parser, statement-level, file
  handler, runtime story) have been removed; in-package callers (notably
  the test suite) now import those modules directly.
- Moved the four inkdart-local test files into `test/local/` to mirror
  the `test/from_<source>/` layout used for ported tests.

### Removed

- Placeholder `bin/inkdart.dart` "Hello world!" stub that was shipping
  as a public CLI executable. Anyone running `dart run inkdart` for its
  output (no one should be — it printed `Hello world!`) will see the
  command fail.
- Ad-hoc CLI scripts `example/compiler_example.dart` and
  `example/runtime_example.dart` (superseded by the Flutter example).
- Pre-compiled `example/assets/compiled_ink_json/` JSON files (the
  example now compiles `.ink` sources at runtime).

## [0.1.2] - 2026-03-16

### Changed

- Renamed `docs/` directory to `doc/` for Dart convention consistency
- Expanded `.pubignore` with standard exclusions (`.dart_tool/`, `build/`, `pubspec.lock`, `.cursor/`)

## [0.1.1] - 2026-03-16

### Fixed

- Compiler now emits compact relative divert paths in JSON output instead of verbose absolute paths, matching the reference C# implementation (#5)
- Compiler no longer emits spurious `"#n": ""` properties on unnamed containers in JSON output (#5)

### Changed

- Updated example asset paths and enhanced `compiler_example.dart` to optionally run the compiled story

## [0.1.0]

- Initial version.
