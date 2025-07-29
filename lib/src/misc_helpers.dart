// This is not part of the original ink codebase, but is a collection of
// miscellaneous functions that are needed or helpful for the Dart-specific
//implementation.

T? castOrNull<T>(Object? value) {
  return value is T ? value : null;
}
