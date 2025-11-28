import 'parsed_hierarchy/argument.dart';
import 'parsed_hierarchy/identifier.dart';

class FlowDecl {
  final Identifier name;
  final List<Argument> args;
  final bool isFunction;

  FlowDecl({
    required this.name,
    required this.args,
    required this.isFunction,
  });
}

