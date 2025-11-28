class CharacterSet {
  static CharacterSet fromRange(String start, String end) {
    return CharacterSet()..addRange(start, end);
  }

  final Set<String> set = <String>{};

  CharacterSet([Object? arg]) {
    if (arg != null) {
      addCharacters(arg);
    }
  }

  void add(String arg) {
    set.add(arg);
  }

  CharacterSet addRange(String start, String end) {
    for (int c = start.codeUnitAt(0); c <= end.codeUnitAt(0); ++c) {
      add(String.fromCharCode(c));
    }

    return this;
  }

  CharacterSet addCharacters(Object chars) {
    if (chars is String) {
      for (final c in chars.split('')) {
        add(c);
      }
    } else if (chars is List<String>) {
      for (final c in chars) {
        add(c);
      }
    } else if (chars is CharacterSet) {
      for (final c in chars.set) {
        add(c);
      }
    }

    return this;
  }
}

