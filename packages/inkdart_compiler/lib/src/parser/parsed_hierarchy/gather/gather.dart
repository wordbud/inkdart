import 'package:inkdart_runtime/src/container.dart';
import 'package:inkdart_runtime/src/i_named_content.dart';
import 'package:inkdart_runtime/src/object.dart';
import '../identifier.dart';
import '../i_weave_point.dart';
import '../object.dart';
import '../story.dart';
import '../symbol_type.dart';

class ParsedGather extends ParsedObject
    implements RuntimeINamedContent, ParsedIWeavePoint {
  //----------------------------
  // INSTANCE VARIABLES

  @override
  ParsedIdentifier? identifier;

  @override
  final int indentationDepth;

  //----------------------------
  // CONSTRUCTORS

  ParsedGather(ParsedIdentifier? identifier, this.indentationDepth) : super() {
    if (identifier != null) this.identifier = identifier;
  }

  //----------------------------
  // GETTERS & SETTERS

  @override
  String get name => identifier?.name ?? '';

  @override
  bool get hasValidName => name.isNotEmpty;

  @override
  RuntimeContainer get runtimeContainer => runtimeObject as RuntimeContainer;

  @override
  String get typeName => 'Gather';

  //----------------------------
  // PUBLIC METHODS

  @override
  RuntimeObject? generateRuntimeObject() {
    final container = RuntimeContainer();
    container.name = name;

    if (story.countAllVisits) {
      container.visitsShouldBeCounted = true;
    }

    container.countingAtStartOnly = true;

    // A gather can have null content, e.g. it's just purely a line with "-"
    if (content.isNotEmpty) {
      for (final c in content) {
        container.addContentObj(c.runtimeObject);
      }
    }

    return container;
  }

  @override
  void resolveReferences(ParsedStory context) {
    super.resolveReferences(context);

    if (identifier != null && (identifier!.name).isNotEmpty) {
      context.checkForNamingCollisions(
        this,
        identifier!,
        ParsedSymbolType.subFlowAndWeave,
      );
    }
  }

  @override
  String toString() =>
      '- ${identifier?.name != null ? '(${identifier!.name})' : 'gather'}';
}
