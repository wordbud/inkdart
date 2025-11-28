import '../../../../runtime_engine/object.dart' as runtime;
import 'object.dart';
import 'story.dart';

class IncludedFile extends ParsedObject {
  final Story? includedStory;

  IncludedFile(this.includedStory) : super();

  @override
  RuntimeObject? generateRuntimeObject() {
    // Left to the main story to process
    return null;
  }

  @override
  String get typeName => 'IncludedFile';
}

