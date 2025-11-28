import '../../../../runtime_engine/debug_metadata.dart';

class Identifier {
  String name;
  RuntimeDebugMetadata? debugMetadata;

  Identifier(this.name) : debugMetadata = null;

  String get typeName => 'Identifier';

  static Identifier done() {
    return Identifier('DONE');
  }

  @override
  String toString() => name.isNotEmpty ? name : 'undefined identifer';
}

