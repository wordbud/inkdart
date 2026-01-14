import 'package:test/test.dart';
import '../../common/test_utils.dart';

void main() {
  group('Content', () {
    late TestContext context;

    setUp(() {
      context = makeDefaultTestContext('tests', 'inkjs', countAllVisits: true);
      context.story!.allowExternalFunctionFallbacks = true;
    });

    test('should read simple content', () {
      context.story!.choosePathString('content.simple');

      expect(
        context.story!.continue_(),
        equals('Simple content inside a knot\n'),
      );
    });

    test('should read multiline content', () {
      context.story!.choosePathString('content.multiline');

      expect(context.story!.continue_(), equals('First line\n'));
      expect(context.story!.canContinue, isTrue);
      expect(context.story!.continue_(), equals('Second line\n'));
    });

    test('should print a variable', () {
      context.story!.choosePathString('content.variable_text');

      expect(context.story!.continue_(), equals('variable text\n'));
    });

    test('should print a truthy conditional text', () {
      context.story!.choosePathString('content.if_text_truthy');

      expect(
        context.story!.continue_(),
        equals('I… I saw him. Only for a moment.\n'),
      );
    });

    test('should print a falsy conditional text', () {
      context.story!.choosePathString('content.if_text_falsy');
      expect(context.story!.continue_(), equals('I…\n'));
    });

    test('should handle an if/else text', () {
      context.story!.choosePathString('content.if_else_text');

      expect(
        context.story!.continue_(),
        equals('I saw him. Only for a moment.\n'),
      );
      expect(
        context.story!.continue_(),
        equals('I missed him. Was he particularly evil?\n'),
      );
    });
  });

  group('Glue', () {
    late TestContext context;

    setUp(() {
      context = makeDefaultTestContext('tests', 'inkjs', countAllVisits: true);
      context.story!.allowExternalFunctionFallbacks = true;
    });

    test('should glue lines together', () {
      context.story!.choosePathString('glue.simple');

      expect(context.story!.continue_(), equals('Simple glue\n'));
    });

    test('should glue diverts together', () {
      context.story!.choosePathString('glue.diverted_glue');

      expect(context.story!.continue_(), equals('More glue\n'));
    });
  });

  group('Divert', () {
    late TestContext context;

    setUp(() {
      context = makeDefaultTestContext('tests', 'inkjs', countAllVisits: true);
      context.story!.allowExternalFunctionFallbacks = true;
    });

    test('should divert to a knot', () {
      context.story!.choosePathString('divert.divert_knot');

      expect(context.story!.continue_(), equals('Diverted to a knot\n'));
    });

    test('should divert to a stitch', () {
      context.story!.choosePathString('divert.divert_stitch');

      expect(context.story!.continue_(), equals('Diverted to a stitch\n'));
    });

    test('should divert to an internal stitch', () {
      context.story!.choosePathString('divert.internal_stitch');

      expect(
        context.story!.continue_(),
        equals('Diverted to internal stitch\n'),
      );
    });

    test('should divert with a variable', () {
      context.story!.choosePathString('divert.divert_var');

      expect(context.story!.continue_(), equals('Diverted with a variable\n'));
    });
  });

  group('Game Queries', () {
    late TestContext context;

    setUp(() {
      context = makeDefaultTestContext('tests', 'inkjs', countAllVisits: true);
      context.story!.allowExternalFunctionFallbacks = true;
    });

    test('should reuturn a choice count', () {
      context.story!.choosePathString('game_queries.choicecount');
      context.story!.continue_();

      expect(context.story!.currentChoices.length, equals(1));
      expect(context.story!.currentChoices[0].text, equals('count 0'));

      context.story!.chooseChoiceIndex(0);
      context.story!.continue_();

      expect(context.story!.currentChoices.length, equals(2));
      expect(context.story!.currentChoices[1].text, equals('count 1'));

      context.story!.chooseChoiceIndex(0);
      context.story!.continue_();

      expect(context.story!.currentChoices.length, equals(3));
      expect(context.story!.currentChoices[2].text, equals('count 2'));

      context.story!.chooseChoiceIndex(0);
      context.story!.continue_();

      expect(context.story!.currentChoices.length, equals(4));
      expect(context.story!.currentChoices[1].text, equals('count 1'));
      expect(context.story!.currentChoices[3].text, equals('count 3'));
    });

    test('should return a turn since count', () {
      context.story!.choosePathString('game_queries.turnssince_before');
      expect(context.story!.continue_(), equals('-1\n'));
      expect(context.story!.continue_(), equals('0\n'));

      expect(context.story!.currentChoices.length, equals(1));
      context.story!.chooseChoiceIndex(0);
      expect(context.story!.continue_(), equals('1\n'));

      expect(context.story!.currentChoices.length, equals(1));
      context.story!.chooseChoiceIndex(0);
      expect(context.story!.continue_(), equals('2\n'));
    });
  });
}
