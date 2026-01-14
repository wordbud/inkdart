import 'package:test/test.dart';
import '../common/test_utils.dart';

void main() {
  group('Extra', () {
    late TestContext context;

    void compileStory({
      required String name,
      bool countAllVisits = false,
      bool testingErrors = false,
    }) {
      context = makeDefaultTestContext(
        name,
        'extra',
        countAllVisits: countAllVisits,
        testingErrors: testingErrors,
      );
    }

    tearDown(() {
      context = TestContext();
    });

    test('tests arithmetic', () {
      compileStory(name: 'arithmetic_2');

      expect(
        context.story!.continueMaximally(),
        equals('2\n2.3333333\n2.3333333\n2.3333333\n2.3333333\n2.3333333\n'),
      );
    });
  });
}
