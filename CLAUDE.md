# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Inkdart is a Dart port of Inkle's Ink scripting language, providing both a **compiler** (`.ink` source to JSON runtime format) and a **runtime engine** (executes compiled stories with interactive choices and branching narratives).

## Architecture

### Two-Library Design

The package exposes two public libraries:

- **`lib/ink_compiler.dart`**
- **`lib/ink_runtime_engine.dart`**

### Compiler (`lib/src/compiler/`)

1. **`CompilerInkParser`** (`parser/ink_parser.dart`) tokenizes and parses `.ink` source into a parsed AST hierarchy (`parser/parsed_hierarchy/` — `ParsedStory`, `ParsedKnot`, `ParsedStitch`, `ParsedChoice`, `ParsedDivert`, expressions, conditionals, etc.)
2. The AST's `exportRuntime()` method generates runtime objects → `RuntimeStory`
3. `RuntimeStory.toJson()` serializes to JSON bytecode

File I/O is abstracted via `CompilerIFileHandler` (interface) with `PosixFileHandler` and `JsonFileHandler` implementations.

### Runtime Engine (`lib/src/runtime_engine/`)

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

Original Ink C# reference documentation is in `docs/original_ink_documentation/`. Consult these when you need to understand how Ink language features, the JSON runtime format, or the runtime engine are supposed to work:

- `WritingWithInk.md` — Ink language syntax and features
- `ink_JSON_runtime_format.md` — JSON runtime format specification
- `RunningYourInk.md` — How the runtime engine executes stories
- `ArchitectureAndDevOverview.md` — Architecture of the original C# implementation

## Testing

Tests live in `test/` and can be run with `dart test`.

The subdirectories `test/from_inkjs/`, `test/from_ink/`, and `test/from_blade-ink-rs/` contain tests ported from other Ink implementations (inkjs, C# reference, blade-ink-rs). **Do not add new tests to these directories** — they are reserved for ported tests. New tests written for inkdart specifically should be placed in `test/local/`. Static test data (input files, expected outputs) goes under `test/fixtures/`.

## Conventions

- Use **relative imports** within the package (enforced by `prefer_relative_imports` lint rule)
- Runtime classes are prefixed with `Runtime` (e.g., `RuntimeStory`, `RuntimeContainer`)
- Compiler/parser classes are prefixed with `Compiler` or `Parsed` (e.g., `CompilerInkParser`, `ParsedKnot`)
- The `continue_()` method has a trailing underscore to avoid Dart keyword conflict
