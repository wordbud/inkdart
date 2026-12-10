# Changelog

## [0.3.2] - 2026-12-10

### Added

- A link to the package's pub.dev page near the top of the README.

### Changed

- Depends on `inkdart_runtime` `^0.3.2`, which supports `equatable` 3.x
  and keeps a shared empty list's origins on assignment (upstream ink
  commit 4011b8c).
- The README's "Status & compatibility" section names the reference
  version inkdart targets: ink v1.2.1 plus upstream commit 4011b8c. It
  also says inkdart follows the latest ink releases, and that stories
  compiled by earlier versions of the ink compiler are not officially
  supported.
- The README says that most apps need only `inkdart_runtime`, and that
  this package is for apps that create or edit Ink source and compile
  it.

### Fixed

- The package's tests run after a full `dart pub downgrade`: the `test`
  dev dependency is now `^1.27.0`, and `frontend_server_client: ^4.0.0`
  is a new dev dependency. Packages that depend on `inkdart_compiler`
  see no change.

## [0.3.1] - 2026-12-09

### Added

- Third-party licence notices: `LICENSE` now carries ink's and inkjs's
  MIT notices, and a note covering the stories from inkle's the-intercept
  and inky repos.
- The inkdart logo at the top of the README.

### Changed

- First release on pub.dev, as `inkdart_compiler`. The compiler was split
  out of the `inkdart` package, whose earlier versions were published
  only to a private registry; the runtime engine is now the separate
  `inkdart_runtime` package, which this package depends on. Import
  `package:inkdart_compiler/inkdart_compiler.dart` in place of
  `package:inkdart/ink_compiler.dart`, and
  `package:inkdart_runtime/inkdart_runtime.dart` to name `RuntimeStory`
  or load compiled JSON. Versions below list the compiler's changes as
  released in `inkdart`.
- The example app is this package's example.
- The example app's `analysis_options.yaml` excludes its `build/`
  folder, so analyzing the example skips Flutter's build output.

## [0.3.0] - 2026-05-26

### Added

- `CompilerDiagnostic` class and parallel `Compiler.errorDiagnostics`,
  `Compiler.warningDiagnostics`, and `Compiler.authorDiagnostics`
  getters, exposing structured access to compiler messages (source
  file and 1-based line number parsed from the message prefix where
  available). The legacy string-list getters
  (`Compiler.errors`/`warnings`/`authorMessages`) are unchanged, so
  existing callers need no updates.
- `InkErrorType` enum re-exported from the compiler library, carried by
  each `CompilerDiagnostic` to identify error / warning / author
  messages.

## [0.2.0] - 2026-05-21

### Added

- Identifier support for Japanese Hiragana (`ぁ`–`ゖ`) and Katakana
  (`゠`–`ー`) character ranges, syncing with upstream ink v1.2.1.
  Ink source can now use these characters in knot, stitch, variable, and
  list names.
- Official Flutter example app under `example/` with two modes: a preset
  story runner (compiles bundled `.ink` files on the fly) and an editor
  that compiles user-entered Ink source with inline error reporting.
- README compile snippet so plain-Dart consumers can see how to use the
  compiler at a glance.
- README "What is Ink?" intro and "Status & compatibility" section
  pointing at the ported upstream test suites.
- Dartdoc on the full public API surface: the library-level doc on
  `ink_compiler.dart`, and class/member docs on `Compiler` and
  `CompilerOptions`.
- `issue_tracker` URL in `pubspec.yaml`.
- Canonical compiler-output test suite that compiles four reference Ink
  stories (`crime_scene`, `pontoon_game`, `swindlestones`, `the_intercept`)
  and asserts byte-for-byte equivalence with the C# reference compiler's
  JSON output.
- Regression tests for the ink v1.2.1 sync covering the new CJK
  identifier ranges.

### Changed

- Expanded `pubspec.yaml` description so consumers see what the package
  offers at a glance.
- Reworked the package-level export structure: `CompilerOptions` is now
  exported directly from the compiler library rather than chained
  through `compiler.dart`. The four internal re-exports inside
  `lib/src/compiler/compiler.dart` (parser, statement-level, file
  handler, runtime story) have been removed; in-package callers (notably
  the test suite) now import those modules directly.
- Moved the inkdart-local test files into `test/local/` to mirror the
  `test/from_<source>/` layout used for ported tests.

### Removed

- Placeholder `bin/inkdart.dart` "Hello world!" stub that was shipping
  as a public CLI executable. Anyone running `dart run inkdart` for its
  output (no one should be — it printed `Hello world!`) will see the
  command fail.
- Ad-hoc CLI script `example/compiler_example.dart` (superseded by the
  Flutter example).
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
