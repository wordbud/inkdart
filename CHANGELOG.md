# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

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
