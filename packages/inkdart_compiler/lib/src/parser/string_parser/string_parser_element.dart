class CompilerStringParserElement {
  //----------------------------
  // INSTANCE VARIABLES

  static int _uniqueIdCounter = 1000;
  int characterIndex = 0;
  int characterInLineIndex = 0;
  int lineIndex = 0;
  bool reportedErrorInScope = false;
  int uniqueId = 0;
  int customFlags = 0;

  //----------------------------
  // PUBLIC METHODS

  void copyFrom(CompilerStringParserElement fromElement) {
    _uniqueIdCounter++;
    uniqueId = _uniqueIdCounter;
    characterIndex = fromElement.characterIndex;
    characterInLineIndex = fromElement.characterInLineIndex;
    lineIndex = fromElement.lineIndex;
    customFlags = fromElement.customFlags;
    reportedErrorInScope = false;
  }

  // Squash is used when succeeding from a rule, so only the state
  // information we wanted to carry forward is retained. e.g.
  // characterIndex and lineIndex are global, however uniqueId is
  // specific to the individual rule, and likewise, custom flags are
  // designed for the temporary state of the individual rule too.
  void squashFrom(CompilerStringParserElement fromElement) {
    characterIndex = fromElement.characterIndex;
    characterInLineIndex = fromElement.characterInLineIndex;
    lineIndex = fromElement.lineIndex;
    reportedErrorInScope = fromElement.reportedErrorInScope;
    customFlags = fromElement.customFlags;
  }
}
