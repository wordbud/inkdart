import 'character_set.dart';

/// A class representing a character range. Allows for lazy-loading a corresponding CharacterSet.
class CharacterRange {
  static CharacterRange define(
    String start,
    String end, [
    Object excludes = const [],
  ]) {
    return CharacterRange(start, end, excludes);
  }

  final CharacterSet _correspondingCharSet = CharacterSet();
  final Set<String> _excludes = <String>{};

  final String _start;
  final String _end;

  CharacterRange(this._start, this._end, [Object excludes = const []]) {
    if (excludes is CharacterSet) {
      _excludes.addAll(excludes.set);
    } else if (excludes is List<String>) {
      _excludes.addAll(excludes);
    }
  }

  String get start => _start;

  String get end => _end;

  /// Returns a CharacterSet instance corresponding to the character range
  /// represented by the current instance. The internal character set is created
  /// once and cached in memory.
  CharacterSet toCharacterSet() {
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
