class CompilerInfixOperator {
  final String type;
  final int precedence;
  final bool requireWhitespace;

  CompilerInfixOperator({
    required this.type,
    required this.precedence,
    required this.requireWhitespace,
  });

  @override
  String toString() => type;
}
