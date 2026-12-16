# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Inkdart is a Dart port of Inkle's Ink scripting language, providing both a **compiler** (`.ink` source to JSON runtime format) and a **runtime engine** (executes compiled stories with interactive choices and branching narratives).

Inkdart is an open-source Dart package. Wordbud uses it, but nothing in inkdart's code, code comments, issues or pull requests names Wordbud or any affiliated project, or any of their specifics; this paragraph is the only exception.

## Architecture

### Two-Package Design

The repo is a pub workspace (root `pubspec.yaml`) holding two published packages:

- **`packages/inkdart_runtime`** — public libraries `inkdart_runtime.dart` (load and play stories) and `object_model.dart` (the runtime object model the compiler builds). Its `example/` is a Flutter app that plays the bundled compiled stories (`assets/compiled_ink_json/`).
- **`packages/inkdart_compiler`** — public library `inkdart_compiler.dart`; depends on `inkdart_runtime` and imports only its public libraries. Its `example/` is a Flutter app that compiles the same stories from `.ink` (`assets/ink/`) and has an editor; `test/local/example_stories_test.dart` keeps the runtime example's JSON in step with those sources.

Both example apps are workspace members.

### Compiler (`packages/inkdart_compiler/lib/src/`)

1. **`CompilerInkParser`** (`parser/ink_parser.dart`) tokenizes and parses `.ink` source into a parsed AST hierarchy (`parser/parsed_hierarchy/` — `ParsedStory`, `ParsedKnot`, `ParsedStitch`, `ParsedChoice`, `ParsedDivert`, expressions, conditionals, etc.)
2. The AST's `exportRuntime()` method generates runtime objects → `RuntimeStory`
3. `RuntimeStory.toJson()` serializes to JSON bytecode

File I/O is abstracted via `CompilerIFileHandler` (interface) with `PosixFileHandler` and `JsonFileHandler` implementations.

### Runtime Engine (`packages/inkdart_runtime/lib/src/`)

Core classes and their roles:

- **`RuntimeStory`** (`story.dart`) — Main entry point. Loads JSON, drives execution via `continue_()` / `chooseChoiceIndex()`, evaluates functions, saves/loads state
- **`RuntimeObject`** / **`RuntimeContainer`** — Hierarchical content model with path-based addressing (`RuntimePath`, `RuntimePointer`)
- **`RuntimeValue<T>`** subclasses — Type-safe value system: Bool, Int, Float, String, DivertTarget, InkList
- **`RuntimeDivert`** — Flow control jumps (tunnels, functions, external calls)
- **`RuntimeCallStack`** — Tracks function/tunnel call frames and threads
- **`RuntimeStoryState`** — Serializable game state (variables, evaluation stack, visit counts)
- **`RuntimeInkList`** — Ink's custom list/set type with set operations
- **`RuntimeNativeFunctionCall`** — Built-in arithmetic, comparison, logic, and list operations

### Typical Execution Flow

```
.ink source → CompilerInkParser → ParsedStory (AST) → exportRuntime() → RuntimeStory
RuntimeStory.toJson() → JSON bytecode
RuntimeStory.fromJson(json) → story.continue_() / story.chooseChoiceIndex() → interactive loop
```

## Reference Documentation

Original Ink C# reference documentation is in `doc/original_ink_documentation/`. Consult these when you need to understand how Ink language features, the JSON runtime format, or the runtime engine are supposed to work:

- `WritingWithInk.md` — Ink language syntax and features
- `ink_JSON_runtime_format.md` — JSON runtime format specification
- `RunningYourInk.md` — How the runtime engine executes stories
- `ArchitectureAndDevOverview.md` — Architecture of the original C# implementation

## Matching the C# Reference

Every fix makes inkdart behave as the C# ink reference (`inkle/ink`) does. A fix may differ from the reference only where the reference's own behavior is also a bug, with the evidence for that. When different behavior from the reference is wanted, don't make it as a fix to the port: raise it with the user, who decides another way to get it.

## Testing

Each package has its own `test/`; run `dart test` inside the package's folder. Tests that compile Ink live in `inkdart_compiler`; tests that only load compiled JSON live in `inkdart_runtime`.

The `from_inkjs/`, `from_ink/`, and `from_blade-ink-rs/` subdirectories of a package's `test/` contain tests ported from other Ink implementations (inkjs, C# reference, blade-ink-rs). **Do not add new tests to these directories** — they are reserved for ported tests. New tests written for inkdart specifically should be placed in the package's `test/local/`. Static test data (input files, expected outputs) goes under the package's `test/fixtures/`.

## Conventions

- Use **relative imports** within a package (enforced by `prefer_relative_imports` lint rule)
- Runtime classes are prefixed with `Runtime` (e.g., `RuntimeStory`, `RuntimeContainer`)
- Compiler/parser classes are prefixed with `Compiler` or `Parsed` (e.g., `CompilerInkParser`, `ParsedKnot`)
- The `continue_()` method has a trailing underscore to avoid Dart keyword conflict
