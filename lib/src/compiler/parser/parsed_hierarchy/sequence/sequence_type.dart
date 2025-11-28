enum SequenceType {
  stopping(1), // default
  cycle(2),
  shuffle(4),
  once(8);

  final int value;
  const SequenceType(this.value);
}

