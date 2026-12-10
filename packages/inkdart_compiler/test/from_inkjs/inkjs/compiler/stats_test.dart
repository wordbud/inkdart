import 'package:test/test.dart';
import 'package:inkdart_compiler/src/compiler.dart';
import 'package:inkdart_compiler/src/stats.dart';

CompilerStats getStats(String inkSource) {
  final compiler = Compiler(inkSource);
  compiler.compile();
  final stats = compiler.generateStats();
  expect(stats, isNotNull);
  return stats!;
}

void main() {
  group('Stat Generation', () {
    test('basic word count', () {
      final stats = getStats('this is an ink story.');
      expect(stats.words, equals(5));
    });
    test('word count doesn\'t include divert or variable names', () {
      final stats = getStats(
        'VAR MyVariable = 3\n->start\n=== start\nthis is an ink story.\n->END',
      );
      expect(stats.words, equals(5));
    });
    test('count functions, knots, and stitches', () {
      final stats = getStats(
        '->start\n=== function myFunc()\n~ return 0\n=== start\n= stitch\nHello world!',
      );
      expect(stats.functions, equals(1));
      expect(stats.knots, equals(2));
      expect(stats.stitches, equals(1));
    });
    test('count diverts', () {
      final stats = getStats('->go\n- (go)\n->next\n-(next)');
      expect(stats.diverts, equals(2));
    });
    test('end counts as a divert', () {
      final stats = getStats('->go\n- (go)\n->next\n-(next)\n->END');
      expect(stats.diverts, equals(3));
    });
    test('count gathers', () {
      final stats = getStats('->go\n- (go)\n->next\n-(next)');
      expect(stats.gathers, equals(2));
    });
  });
}
