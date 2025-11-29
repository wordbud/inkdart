class CompilerCharacterSet {
  static CompilerCharacterSet fromRange(String start, String end) {
    return CompilerCharacterSet()..addRange(start, end);
  }

  final Set<String> set = <String>{};

  CompilerCharacterSet([Object? arg]) {
    if (arg != null) {
      addCharacters(arg);
    }
  }

  void add(String arg) {
    set.add(arg);
  }

  CompilerCharacterSet addRange(String start, String end) {
    for (int c = start.codeUnitAt(0); c <= end.codeUnitAt(0); ++c) {
      add(String.fromCharCode(c));
    }

    return this;
  }

  CompilerCharacterSet addCharacters(Object chars) {
    if (chars is String) {
      for (final c in chars.split('')) {
        add(c);
      }
    } else if (chars is List<String>) {
      for (final c in chars) {
        add(c);
      }
    } else if (chars is CompilerCharacterSet) {
      for (final c in chars.set) {
        add(c);
      }
    }

    return this;
  }
}
