import 'string_parser_element.dart';

class CompilerStringParserState {
  //----------------------------
  // INSTANCE VARIABLES

  final List<CompilerStringParserElement> _stack = [];
  int _numElements = 0;

  //----------------------------
  // CONSTRUCTORS

  CompilerStringParserState() {
    const kExpectedMaxStackDepth = 200;
    for (int i = 0; i < kExpectedMaxStackDepth; i++) {
      _stack.add(CompilerStringParserElement());
    }
    _numElements = 1;
  }

  //----------------------------
  // GETTERS & SETTERS

  CompilerStringParserElement get currentElement {
    return _stack[_numElements - 1];
  }

  int get lineIndex => currentElement.lineIndex;

  set lineIndex(int value) {
    currentElement.lineIndex = value;
  }

  int get characterIndex => currentElement.characterIndex;

  set characterIndex(int value) {
    currentElement.characterIndex = value;
  }

  int get characterInLineIndex => currentElement.characterInLineIndex;

  set characterInLineIndex(int value) {
    currentElement.characterInLineIndex = value;
  }

  int get customFlags => currentElement.customFlags;

  set customFlags(int value) {
    currentElement.customFlags = value;
  }

  bool get errorReportedAlreadyInScope => currentElement.reportedErrorInScope;

  int get stackHeight => _numElements;

  //----------------------------
  // PUBLIC METHODS

  int push() {
    if (_numElements >= _stack.length && _numElements > 0) {
      throw Exception('Stack overflow in parser state.');
    }

    final prevElement = _stack[_numElements - 1];
    final newElement = _stack[_numElements];
    _numElements++;

    newElement.copyFrom(prevElement);

    return newElement.uniqueId;
  }

  void pop(int expectedRuleId) {
    if (_numElements == 1) {
      throw Exception(
        'Attempting to remove final stack element is illegal! Mismatched '
        'Begin/Succceed/Fail?',
      );
    }

    if (currentElement.uniqueId != expectedRuleId) {
      throw Exception(
        'Mismatched rule IDs while Poping - do you have mismatched '
        'Begin/Succeed/Fail?',
      );
    }

    // Restore state
    _numElements -= 1;
  }

  CompilerStringParserElement peek(int expectedRuleId) {
    if (currentElement.uniqueId != expectedRuleId) {
      throw Exception(
        'Mismatched rule IDs while Peeking - do you have mismatched '
        'Begin/Succeed/Fail?',
      );
    }

    return _stack[_numElements - 1];
  }

  CompilerStringParserElement? peekPenultimate() {
    if (_numElements >= 2) {
      return _stack[_numElements - 2];
    }

    return null;
  }

  // Reduce stack height while maintaining currentElement. Remove second
  // last element: i.e. "squash last two elements together". Used when
  // succeeding from a rule (and ONLY when succeeding, since the state of
  // the top element is retained).
  void squash() {
    if (_numElements < 2) {
      throw Exception(
        'Attempting to remove final stack element is illegal! Mismatched '
        'Begin/Succceed/Fail?',
      );
    }

    final penultimateEl = _stack[_numElements - 2];
    final lastEl = _stack[_numElements - 1];

    penultimateEl.squashFrom(lastEl);

    _numElements -= 1;
  }

  void noteErrorReported() {
    for (final el in _stack) {
      el.reportedErrorInScope = true;
    }
  }
}
