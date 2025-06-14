/// Simple custom JSON serialisation implementation that takes JSON-able
/// collections and converts to and from JSON text.
class SimpleJson {
  static Map<String, dynamic> textToDictionary(String text) {
    return SimpleJsonReader(text).toDictionary();
  }

  static List<dynamic> textToArray(String text) {
    return SimpleJsonReader(text).toArray();
  }
}

// ============================================================================

class SimpleJsonReader {
  //----------------------------
  // INSTANCE VARIABLES

  late String _text;
  late int _offset;
  late dynamic _rootObject;

  //----------------------------
  // CONSTRUCTORS

  SimpleJsonReader(String text) {
    _text = text;
    _offset = 0;
    _skipWhitespace();
    _rootObject = _readObject();
  }

  //----------------------------
  // PUBLIC METHODS

  Map<String, dynamic> toDictionary() {
    return _rootObject as Map<String, dynamic>;
  }

  List<dynamic> toArray() {
    return _rootObject as List<dynamic>;
  }

  //----------------------------
  // PRIVATE METHODS

  bool _isNumberChar(String c) {
    return RegExp(r'[0-9.]').hasMatch(c) ||
        c == '-' ||
        c == '+' ||
        c == 'E' ||
        c == 'e';
  }

  bool _isFirstNumberChar(String c) {
    return RegExp(r'[0-9]').hasMatch(c) || c == '-' || c == '+';
  }

  dynamic _readObject() {
    var currentChar = _text[_offset];

    if (currentChar == '{') {
      return _readDictionary();
    } else if (currentChar == '[') {
      return _readArray();
    } else if (currentChar == '"') {
      return _readString();
    } else if (_isFirstNumberChar(currentChar)) {
      return _readNumber();
    } else if (_tryRead('true')) {
      return true;
    } else if (_tryRead('false')) {
      return false;
    } else if (_tryRead('null')) {
      return null;
    }

    throw Exception(
      'Unhandled object type in JSON: ${_text.substring(_offset, _offset + 30)}',
    );
  }

  Map<String, dynamic> _readDictionary() {
    var dict = <String, dynamic>{};

    _expect('{');
    _skipWhitespace();

    if (_tryRead('}')) {
      return dict;
    }

    do {
      _skipWhitespace();
      var key = _readString();
      _skipWhitespace();
      _expect(':');
      _skipWhitespace();
      var val = _readObject();
      _expectCondition(val != null, 'dictionary value');
      dict[key] = val;
      _skipWhitespace();
    } while (_tryRead(','));

    _expect('}');
    return dict;
  }

  List<dynamic> _readArray() {
    var list = <dynamic>[];

    _expect('[');
    _skipWhitespace();

    if (_tryRead(']')) {
      return list;
    }

    do {
      _skipWhitespace();
      var val = _readObject();
      list.add(val);
      _skipWhitespace();
    } while (_tryRead(','));

    _expect(']');
    return list;
  }

  String _readString() {
    _expect('"');

    var sb = StringBuffer();

    while (_offset < _text.length) {
      var c = _text[_offset];

      if (c == '\\') {
        _offset++;
        if (_offset >= _text.length) {
          throw Exception('Unexpected EOF while reading string');
        }
        c = _text[_offset];
        switch (c) {
          case '"':
          case '\\':
          case '/':
            sb.write(c);
            break;
          case 'n':
            sb.write('\n');
            break;
          case 't':
            sb.write('\t');
            break;
          case 'r':
          case 'b':
          case 'f':
            break;
          case 'u':
            if (_offset + 4 >= _text.length) {
              throw Exception('Unexpected EOF while reading string');
            }
            var digits = _text.substring(_offset + 1, _offset + 5);
            try {
              var uchar = int.parse(digits, radix: 16);
              sb.write(String.fromCharCode(uchar));
              _offset += 4;
            } catch (e) {
              throw Exception(
                'Invalid Unicode escape character at offset ${_offset - 1}',
              );
            }
            break;
          default:
            throw Exception(
              'Invalid Unicode escape character at offset ${_offset - 1}',
            );
        }
      } else if (c == '"') {
        break;
      } else {
        sb.write(c);
      }
      _offset++;
    }

    _expect('"');
    return sb.toString();
  }

  dynamic _readNumber() {
    var startOffset = _offset;
    var isFloat = false;

    while (_offset < _text.length) {
      var c = _text[_offset];
      if (c == '.' || c == 'e' || c == 'E') isFloat = true;
      if (_isNumberChar(c)) {
        _offset++;
        continue;
      }
      break;
    }

    var numStr = _text.substring(startOffset, _offset);

    if (isFloat) {
      return double.parse(numStr);
    } else {
      return int.parse(numStr);
    }
  }

  bool _tryRead(String textToRead) {
    if (_offset + textToRead.length > _text.length) {
      return false;
    }

    for (var i = 0; i < textToRead.length; i++) {
      if (textToRead[i] != _text[_offset + i]) {
        return false;
      }
    }

    _offset += textToRead.length;
    return true;
  }

  void _expect(String expectedStr) {
    if (!_tryRead(expectedStr)) {
      _expectCondition(false, expectedStr);
    }
  }

  void _expectCondition(bool condition, [String? message]) {
    if (!condition) {
      if (message == null) {
        message = 'Unexpected token';
      } else {
        message = 'Expected $message';
      }
      message += ' at offset $_offset';
      throw Exception(message);
    }
  }

  void _skipWhitespace() {
    while (_offset < _text.length) {
      var c = _text[_offset];
      if (c == ' ' || c == '\t' || c == '\n' || c == '\r') {
        _offset++;
      } else {
        break;
      }
    }
  }
}

// ============================================================================

class SimpleJsonWriter {
  //----------------------------
  // INSTANCE VARIABLES

  late StringBuffer _writer;
  Stream<List<int>>? _stream;
  final List<StateElement> _stateStack = [];

  //----------------------------
  // GETTERS & SETTERS

  State get _state {
    if (_stateStack.isNotEmpty) return _stateStack.last.type;
    return State.none;
  }

  int get _childCount {
    if (_stateStack.isNotEmpty) return _stateStack.last.childCount;
    return 0;
  }

  //----------------------------
  // CONSTRUCTORS

  SimpleJsonWriter() {
    _writer = StringBuffer();
  }

  SimpleJsonWriter.stream(Stream<List<int>> stream) {
    _stream = stream;
    _writer = StringBuffer();
  }

  //----------------------------
  // PUBLIC METHODS

  void clear() {
    if (_stream != null) {
      throw UnsupportedError(
        'Writer.clear() is only supported for the StringBuffer variant, not for streams',
      );
    }
    _writer.clear();
  }

  void writeObject(void Function(SimpleJsonWriter) inner) {
    writeObjectStart();
    inner(this);
    writeObjectEnd();
  }

  void writeObjectStart() {
    _startNewObject(container: true);
    _stateStack.add(StateElement(State.object));
    _writer.write('{');
  }

  void writeObjectEnd() {
    _assert(_state == State.object);
    _writer.write('}');
    _stateStack.removeLast();
    if (_state == State.none) {
      // In the original source code, this was `_writer.Flush();`, which does
      // not have a Dart StringBuffer equivalent, and I don't believe it's
      // necessary.
    }
  }

  void writeProperty(String name, void Function(SimpleJsonWriter) inner) {
    _writePropertyStart(name);
    inner(this);
    _writePropertyEnd();
  }

  void writePropertyWithId(int id, void Function(SimpleJsonWriter) inner) {
    _writePropertyStart(id.toString());
    inner(this);
    _writePropertyEnd();
  }

  void writePropertyString(String name, String content) {
    _writePropertyStart(name);
    writeString(content);
    _writePropertyEnd();
  }

  void writePropertyInt(String name, int content) {
    _writePropertyStart(name);
    writeInt(content);
    _writePropertyEnd();
  }

  void writePropertyBool(String name, bool content) {
    _writePropertyStart(name);
    writeBool(content);
    _writePropertyEnd();
  }

  void writeArrayStart() {
    _startNewObject(container: true);
    _stateStack.add(StateElement(State.array));
    _writer.write('[');
  }

  void writeArrayEnd() {
    _assert(_state == State.array);
    _writer.write(']');
    _stateStack.removeLast();
  }

  void writeInt(int i) {
    _startNewObject(container: false);
    _writer.write(i);
  }

  void writeDouble(double f) {
    _startNewObject(container: false);
    var floatStr = f.toString();
    if (floatStr == 'Infinity') {
      _writer.write('3.4E+38');
    } else if (floatStr == '-Infinity') {
      _writer.write('-3.4E+38');
    } else if (floatStr == 'NaN') {
      _writer.write('0.0');
    } else {
      _writer.write(floatStr);
      if (!floatStr.contains('.') && !floatStr.contains('E')) {
        _writer.write('.0');
      }
    }
  }

  void writeString(String str, {bool escape = true}) {
    _startNewObject(container: false);
    _writer.write('"');
    if (escape) {
      _writeEscapedString(str);
    } else {
      _writer.write(str);
    }
    _writer.write('"');
  }

  void writeBool(bool b) {
    _startNewObject(container: false);
    _writer.write(b ? 'true' : 'false');
  }

  void writeNull() {
    _startNewObject(container: false);
    _writer.write('null');
  }

  @override
  String toString() {
    return _writer.toString();
  }

  //----------------------------
  // PRIVATE METHODS

  void _writePropertyStart(String name) {
    _assert(_state == State.object);

    if (_childCount > 0) {
      _writer.write(',');
    }

    _writer.write('"$name":');
    _incrementChildCount();
    _stateStack.add(StateElement(State.property));
  }

  void _writePropertyEnd() {
    _assert(_state == State.property);
    _assert(_childCount == 1);
    _stateStack.removeLast();
  }

  void _writeEscapedString(String str) {
    for (var c in str.runes) {
      if (c < 32) {
        switch (c) {
          case 10: // \n
            _writer.write('\\n');
            break;
          case 9: // \t
            _writer.write('\\t');
            break;
        }
      } else {
        switch (c) {
          case 92: // \
          case 34: // "
            _writer.write('\\');
            _writer.write(String.fromCharCode(c));
            break;
          default:
            _writer.write(String.fromCharCode(c));
            break;
        }
      }
    }
  }

  void _startNewObject({required bool container}) {
    if (container) {
      _assert(
        _state == State.none ||
            _state == State.property ||
            _state == State.array,
      );
    } else {
      _assert(_state == State.property || _state == State.array);
    }

    if (_state == State.array && _childCount > 0) {
      _writer.write(',');
    }

    if (_state == State.property) {
      _assert(_childCount == 0);
    }

    if (_state == State.array || _state == State.property) {
      _incrementChildCount();
    }
  }

  void _incrementChildCount() {
    _assert(_stateStack.isNotEmpty);
    var currEl = _stateStack.removeLast();
    currEl.childCount++;
    _stateStack.add(currEl);
  }

  void _assert(bool condition) {
    if (!condition) {
      throw Exception('Assert failed while writing JSON');
    }
  }
}

// ============================================================================

enum State { none, object, array, property, propertyName, string }

class StateElement {
  StateElement(this.type);
  final State type;
  int childCount = 0;
}
