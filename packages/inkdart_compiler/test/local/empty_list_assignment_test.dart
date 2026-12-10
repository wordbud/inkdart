import 'package:inkdart_compiler/inkdart_compiler.dart';
import 'package:inkdart_runtime/inkdart_runtime.dart';
import 'package:test/test.dart';

RuntimeStory _compile(String source, {required bool jsonRoundTrip}) {
  final compiler = Compiler(source);
  final story = compiler.compile();
  expect(compiler.errors, isEmpty);
  expect(story, isNotNull);
  if (!jsonRoundTrip) return story!;
  return RuntimeStory.fromJson(story!.toJson());
}

String _continueMaximally(RuntimeStory story) {
  final buffer = StringBuffer();
  while (story.canContinue) {
    buffer.write(story.continue_());
  }
  return buffer.toString();
}

void main() {
  // Ports upstream ink commit 4011b8c ("Fix shared empty list origins being
  // corrupted during assignment"), test
  // TestEmptyListAssignmentPreservesSourceOrigin. Assigning one emptied list
  // to another gives the target the target's own origins; the source list,
  // which can share the same empty list object, keeps its own origins, so
  // LIST_ALL of each still names its own LIST's items.
  group('Empty list assignment preserves the source list\'s origin', () {
    for (final temporary in [false, true]) {
      for (final jsonRoundTrip in [false, true]) {
        final variables = temporary ? 'temporary' : 'global';
        final mode = jsonRoundTrip ? 'JSON round trip' : 'compiled';
        test('$variables variables, $mode', () {
          final declarations = temporary
              ? '~ temp first = a1\n~ temp second = b1\n'
                    '~ clear(first)\n~ clear(second)\n'
              : '~ clear(Alpha)\n~ clear(Bravo)\n';
          final first = temporary ? 'first' : 'Alpha';
          final second = temporary ? 'second' : 'Bravo';
          final source =
              'LIST Alpha = a1, a2\nLIST Bravo = b1, b2\n'
              '$declarations'
              '~ $first = $second\n'
              '{LIST_ALL($first)}\n{LIST_ALL($second)}\n'
              '-> END\n=== function clear(ref xs)\n~ xs = ()\n';

          final story = _compile(source, jsonRoundTrip: jsonRoundTrip);

          expect(_continueMaximally(story), equals('a1, a2\nb1, b2\n'));
        });
      }
    }
  });
}
