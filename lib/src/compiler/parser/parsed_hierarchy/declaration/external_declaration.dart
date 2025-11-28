import '../../../../runtime_engine/i_named_content.dart';
import '../../../../runtime_engine/object.dart' show RuntimeObject;
import '../identifier.dart';
import '../object.dart';

class ExternalDeclaration extends ParsedObject implements RuntimeINamedContent {
  final Identifier identifier;
  final List<String> argumentNames;

  ExternalDeclaration(this.identifier, this.argumentNames) : super();

  @override
  String? get name => identifier.name;

  @override
  bool get hasValidName => name != null && name!.isNotEmpty;

  @override
  String get typeName => 'EXTERNAL';

  @override
  RuntimeObject? generateRuntimeObject() {
    story.addExternal(this);

    // No runtime code exists for an external, only metadata
    return null;
  }

  @override
  String toString() => 'EXTERNAL ${identifier.name}';
}
