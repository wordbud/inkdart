# Changelog

## [0.3.3] - 2026-12-15

### Fixed

- `RuntimeStory.contentAtPath` no longer throws a `LateInitializationError`
  for a path that doesn't resolve. As in the C# runtime, the result is then
  approximate: `approximate` is true, `correctObj` is null, and `obj` is the
  deepest content found along the path. So a state saved in one version of
  a story loads into an edited version whose saved location no longer
  exists, approximating that location with a warning, instead of throwing.

## [0.3.2] - 2026-12-10

### Added

- A link to the package's pub.dev page near the top of the README.

### Changed

- Supports `equatable` 3.x as well as 2.x: the constraint is now
  `>=2.0.7 <4.0.0`.
- The README's "Status & compatibility" section names the reference
  version inkdart targets: ink v1.2.1 plus upstream commit 4011b8c. It
  also says inkdart follows the latest ink releases, and that stories
  compiled by earlier versions of the ink compiler are not officially
  supported.
- The README says when this package is all an app needs, and when an
  app also needs `inkdart_compiler`.

### Fixed

- Assigning an empty list to a variable no longer changes the origins
  of the list it was assigned from, so `LIST_ALL` of an emptied list
  still names its own LIST's items after that list is assigned to
  another variable. Matches upstream ink commit 4011b8c ("Fix shared
  empty list origins being corrupted during assignment").
- The package's tests run after a full `dart pub downgrade`: the `test`
  dev dependency is now `^1.27.0`, and `frontend_server_client: ^4.0.0`
  is a new dev dependency. Packages that depend on `inkdart_runtime`
  see no change.

## [0.3.1] - 2026-12-09

### Added

- `package:inkdart_runtime/object_model.dart`, a public library exporting
  the runtime's object model (containers, values, diverts, control
  commands and the rest) that `inkdart_compiler` builds. Apps that only
  load and play stories need just `inkdart_runtime.dart`.
- `inkdart_runtime.dart` exports `InkErrorType` and `InkErrorHandler`,
  the types its `RuntimeStory.onError` callback uses.
- Flutter example app under `example/` that lists the bundled compiled
  stories (`assets/compiled_ink_json/`, compiled from the `.ink` stories
  `inkdart_compiler`'s example bundles) and plays the one you pick.
- Third-party licence notices: `LICENSE` now carries ink's and inkjs's
  MIT notices and a pointer to blade-ink-rs's Apache-2.0 licence, which
  ships as `test/from_blade-ink-rs/LICENSE`.
- The inkdart logo at the top of the README.

### Changed

- First release on pub.dev, as `inkdart_runtime`. The runtime engine was
  split out of the `inkdart` package, whose earlier versions were
  published only to a private registry; the compiler is now the separate
  `inkdart_compiler` package. Import
  `package:inkdart_runtime/inkdart_runtime.dart` in place of
  `package:inkdart/ink_runtime_engine.dart`. Versions below list the
  runtime's changes as released in `inkdart`.

## [0.3.0] - 2026-05-26

### Added

- `RuntimeStory.stringValueResolver` hook (`String Function(String)?`).
  When set, every string-valued operand handed to a native function
  call (`?`, `!?`, `==`, `+`, …) is first passed through the resolver,
  letting consumers route authored text through the runtime as opaque
  placeholders and substitute the real string at evaluation time so
  substring / equality / concat operations observe the same semantics
  as on the raw text.

## [0.2.0] - 2026-05-21

### Added

- README run snippet so plain-Dart consumers can see how to play a
  compiled story at a glance.
- README "What is Ink?" intro and "Status & compatibility" section
  pointing at the ported upstream test suites.
- Dartdoc on the full public API surface: the library-level doc on
  `ink_runtime_engine.dart`, and class/member docs on `RuntimeStory`,
  `RuntimeChoice`, and `RuntimeStoryException`.
- `issue_tracker` URL in `pubspec.yaml`.
- Regression tests for the ink v1.2.1 sync covering the
  `listWithSubRange` semantics fix.

### Changed

- `RuntimeInkList.listWithSubRange(minBound, maxBound)` now treats
  integer bounds as item *values* rather than indices into the sorted
  list, matching upstream ink v1.2.1 (TR-49). Callers passing
  `RuntimeInkList` bounds are unaffected. Callers passing `int` bounds
  intended as positional indices will need to switch to value bounds or
  pre-slice the list themselves.
- Expanded `pubspec.yaml` description so consumers see what the package
  offers at a glance.
- Moved the inkdart-local test files into `test/local/` to mirror the
  `test/from_<source>/` layout used for ported tests.

### Removed

- Placeholder `bin/inkdart.dart` "Hello world!" stub that was shipping
  as a public CLI executable. Anyone running `dart run inkdart` for its
  output (no one should be — it printed `Hello world!`) will see the
  command fail.
- Ad-hoc CLI script `example/runtime_example.dart` (superseded by the
  Flutter example).

## [0.1.2] - 2026-03-16

### Changed

- Renamed `docs/` directory to `doc/` for Dart convention consistency
- Expanded `.pubignore` with standard exclusions (`.dart_tool/`, `build/`, `pubspec.lock`, `.cursor/`)

## [0.1.0]

- Initial version.
