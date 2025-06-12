class SimpleJsonWriter {
  void writeObjectStart() {}
  void writeObjectEnd() {}
  void writeArrayStart() {}
  void writeArrayEnd() {}
  void writePropertyStart(String name) {}
  void writePropertyEnd() {}
  void writeProperty(String name, dynamic value) {}
  void write(dynamic value) {}
  void writeObject(void Function(SimpleJsonWriter) writer) {
    writer(this);
  }
}
