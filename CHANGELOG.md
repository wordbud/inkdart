# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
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

### Changed
- Expanded `pubspec.yaml` description so consumers see what the package
  offers (compiler + runtime) at a glance.
- Reworked the package-level export structure: `CompilerOptions` is now
  exported directly from `lib/ink_compiler.dart` rather than chained
  through `compiler.dart`. The four internal re-exports inside
  `lib/src/compiler/compiler.dart` (parser, statement-level, file
  handler, runtime story) have been removed; in-package callers (notably
  the test suite) now import those modules directly.

### Removed
- Ad-hoc CLI scripts `example/compiler_example.dart` and
  `example/runtime_example.dart` (superseded by the Flutter example).
- Pre-compiled `example/assets/compiled_ink_json/` JSON files (the
  example now compiles `.ink` sources at runtime).
- Placeholder `bin/inkdart.dart` "Hello world!" stub that was shipping
  as a public CLI executable.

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
