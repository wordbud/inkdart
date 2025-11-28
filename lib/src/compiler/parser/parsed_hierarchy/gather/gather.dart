import '../../../../runtime_engine/container.dart';
import '../../../../runtime_engine/i_named_content.dart';
import '../../../../runtime_engine/object.dart' as runtime;
import '../identifier.dart';
import '../i_weave_point.dart';
import '../object.dart';
import '../story.dart';
import '../symbol_type.dart';

class Gather extends ParsedObject implements RuntimeINamedContent, IWeavePoint {
  Identifier? identifier;

  @override
  String? get name => identifier?.name;

  @override
  bool get hasValidName => name != null && name!.isNotEmpty;

  @override
  RuntimeContainer get runtimeContainer =>
      runtimeObject as RuntimeContainer;

  final int indentationDepth;

  Gather(Identifier? identifier, this.indentationDepth) : super() {
    if (identifier != null) this.identifier = identifier;
  }

  @override
  String get typeName => 'Gather';

  @override
  RuntimeObject? generateRuntimeObject() {
    final container = RuntimeContainer();
    container.name = name ?? '';

    if (story.countAllVisits) {
      container.visitsShouldBeCounted = true;
    }

    container.countingAtStartOnly = true;

    // A gather can have null content, e.g. it's just purely a line with "-"
    if (content.isNotEmpty) {
      for (final c in content) {
        container.addContent(c.runtimeObject);
      }
    }

    return container;
  }

  @override
  void resolveReferences(Story context) {
    super.resolveReferences(context);

    if (identifier != null &&
        (identifier!.name ?? '').isNotEmpty) {
      context.checkForNamingCollisions(
        this,
        identifier!,
        SymbolType.subFlowAndWeave,
      );
    }
  }

  @override
  String toString() =>
      '- ${identifier?.name != null ? '(${identifier!.name})' : 'gather'}';
}

