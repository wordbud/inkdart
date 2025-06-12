import 'package:inkdart/src/runtime_engine/object.dart';

/// A string value in the story
class StringValue extends RuntimeObject {
  final String value;

  StringValue(this.value);

  @override
  String toString() => value;
}
