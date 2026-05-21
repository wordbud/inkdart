import 'dart:io';
import 'package:inkdart/src/compiler/compiler.dart';

void main(List<String> args) {
  final name = args[0];
  final ink = File(
    'test/fixtures/canonical_compiler_output/$name.ink',
  ).readAsStringSync();
  final story = Compiler(ink).compile();
  if (story == null) {
    stderr.writeln('compile failed');
    exit(1);
  }
  File('/tmp/claude/$name.actual.json').writeAsStringSync(story.toJson());
}
