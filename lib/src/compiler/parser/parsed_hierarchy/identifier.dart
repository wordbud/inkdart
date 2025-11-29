import '../../../runtime_engine/debug_metadata.dart';

class ParsedIdentifier {
  String name;
  RuntimeDebugMetadata? debugMetadata;

  ParsedIdentifier(this.name) : debugMetadata = null;

  String get typeName => 'Identifier';

  static ParsedIdentifier done() {
    return ParsedIdentifier('DONE');
  }

  @override
  String toString() => name.isNotEmpty ? name : 'undefined identifer';
}
