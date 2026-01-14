import 'package:test/test.dart';
import '../../common/test_utils.dart';

void main() {
  group('Flow control', () {
    late TestContext context;

    setUp(() {
      context = makeDefaultTestContext('tests', 'inkjs', countAllVisits: true);
      context.story!.allowExternalFunctionFallbacks = true;
    });

    test('should go through a tunnel', () {
      context.story!.choosePathString('flow_control.tunnel_call');
      expect(context.story!.continue_(), equals('tunnel end\n'));
      expect(context.story!.canContinue, isFalse);
    });

    test('should follow threads', () {
      context.story!.choosePathString('flow_control.thread');
      expect(context.story!.continue_(), equals('thread start\n'));
      expect(context.story!.continue_(), equals('threaded text\n'));
      expect(context.story!.continue_(), equals('thread end\n'));

      expect(context.story!.canContinue, isFalse);
      expect(context.story!.currentChoices.length, equals(2));
      expect(
        context.story!.currentChoices[0].text,
        equals('first threaded choice'),
      );
      expect(
        context.story!.currentChoices[1].text,
        equals('second threaded choice'),
      );

      context.story!.chooseChoiceIndex(0);
      expect(context.story!.continue_(), equals('first threaded choice\n'));
      expect(context.story!.canContinue, isFalse);
    });
  });
}
