class InfixOperator {
  final String type;
  final int precedence;
  final bool requireWhitespace;

  InfixOperator({
    required this.type,
    required this.precedence,
    required this.requireWhitespace,
  });

  @override
  String toString() => type;
}

