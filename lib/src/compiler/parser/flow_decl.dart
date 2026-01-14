import 'parsed_hierarchy/argument.dart';
import 'parsed_hierarchy/identifier.dart';

class CompilerFlowDecl {
  final ParsedIdentifier name;
  final List<ParsedArgument> args;
  final bool isFunction;

  CompilerFlowDecl({
    required this.name,
    required this.args,
    required this.isFunction,
  });
}
