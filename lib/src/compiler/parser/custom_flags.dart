enum CustomFlags {
  parsingString(0x1),
  tagActive(0x2);

  final int value;
  const CustomFlags(this.value);
}
