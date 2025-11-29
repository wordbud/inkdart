import '../../../runtime_engine/object.dart';
import 'object.dart';
import 'story.dart';

class ParsedIncludedFile extends ParsedObject {
  final ParsedStory? includedStory;

  ParsedIncludedFile(this.includedStory) : super();

  @override
  RuntimeObject? generateRuntimeObject() {
    // Left to the main story to process
    return null;
  }

  @override
  String get typeName => 'IncludedFile';
}
