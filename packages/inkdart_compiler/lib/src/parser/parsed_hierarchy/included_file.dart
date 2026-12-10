import 'package:inkdart_runtime/object_model.dart';
import 'object.dart';
import 'story.dart';

class ParsedIncludedFile extends ParsedObject {
  //----------------------------
  // INSTANCE VARIABLES

  final ParsedStory? includedStory;

  //----------------------------
  // CONSTRUCTORS

  ParsedIncludedFile(this.includedStory) : super();

  //----------------------------
  // GETTERS & SETTERS

  @override
  String get typeName => 'IncludedFile';

  //----------------------------
  // PUBLIC METHODS

  @override
  RuntimeObject? generateRuntimeObject() {
    // Left to the main story to process
    return null;
  }
}
