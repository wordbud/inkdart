class CompilerInfixOperator {
  //----------------------------
  // INSTANCE VARIABLES

  final String type;
  final int precedence;
  final bool requireWhitespace;

  //----------------------------
  // CONSTRUCTORS

  CompilerInfixOperator({
    required this.type,
    required this.precedence,
    required this.requireWhitespace,
  });

  //----------------------------
  // PUBLIC METHODS

  @override
  String toString() => type;
}
