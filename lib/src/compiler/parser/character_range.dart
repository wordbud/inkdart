import 'character_set.dart';

/// A class representing a character range. Allows for lazy-loading a
/// corresponding CharacterSet.
class CompilerCharacterRange {
  //----------------------------
  // INSTANCE VARIABLES

  final CompilerCharacterSet _correspondingCharSet = CompilerCharacterSet();
  final Set<String> _excludes = <String>{};
  final String _start;
  final String _end;

  //----------------------------
  // CONSTRUCTORS

  CompilerCharacterRange(this._start, this._end, [Object excludes = const []]) {
    if (excludes is CompilerCharacterSet) {
      _excludes.addAll(excludes.set);
    } else if (excludes is List<String>) {
      _excludes.addAll(excludes);
    }
  }

  //----------------------------
  // GETTERS & SETTERS

  String get start => _start;
  String get end => _end;

  //----------------------------
  // STATIC METHODS

  static CompilerCharacterRange define(
    String start,
    String end, [
    Object excludes = const [],
  ]) {
    return CompilerCharacterRange(start, end, excludes);
  }

  //----------------------------
  // PUBLIC METHODS

  /// Returns a CharacterSet instance corresponding to the character range
  /// represented by the current instance. The internal character set is
  /// created once and cached in memory.
  CompilerCharacterSet toCharacterSet() {
    if (_correspondingCharSet.set.isEmpty) {
      for (int ii = start.codeUnitAt(0); ii <= end.codeUnitAt(0); ii += 1) {
        final c = String.fromCharCode(ii);
        if (!_excludes.contains(c)) {
          _correspondingCharSet.addCharacters(c);
        }
      }
    }

    return _correspondingCharSet;
  }
}
