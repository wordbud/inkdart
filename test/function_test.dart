import 'package:test/test.dart';
import 'package:inkdart/inkdart.dart';
import 'common/mod.dart';

void main() {
  group('Function Tests', () {
    test('fun basic test', () {
      final jsonString = getJsonString(
        'test/inkfiles/function/func-basic.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('The value of x is 4.4.'));
    });

    test('fun none test', () {
      final jsonString = getJsonString(
        'test/inkfiles/function/func-none.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('The value of x is 3.8.'));
    });

    test('fun inline test', () {
      final jsonString = getJsonString(
        'test/inkfiles/function/func-inline.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('The value of x is 4.4.'));
    });

    test('setvar test', () {
      final jsonString = getJsonString(
        'test/inkfiles/function/setvar-func.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('The value is 6.'));
    });

    test('complex func1 test', () {
      final jsonString = getJsonString(
        'test/inkfiles/function/complex-func1.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('The values are 6 and 10.'));
    });

    test('complex func2 test', () {
      final jsonString = getJsonString(
        'test/inkfiles/function/complex-func2.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('The values are -1 and 0 and 1.'));
    });

    test('complex func3 test', () {
      final jsonString = getJsonString(
        'test/inkfiles/function/complex-func3.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(
        text[0],
        equals(
          '"I will pay you 120 reales if you get the goods to their destination. The goods will take up 20 cargo spaces."',
        ),
      );
    });

    test('rnd', () {
      final jsonString = getJsonString(
        'test/inkfiles/function/rnd-func.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];
      nextAll(story, text);

      expect(text.length, equals(4));
      // TODO: Find a way to test the random numbers since
      //  "SEED_RANDOM(number)" in the ink file can be used for testing;
      //  the values below in the rust code are different than what's produced
      //  using Dart Random class.
      // expect(text[0], equals('Rolling dice 1: 1.'));
      // expect(text[1], equals('Rolling dice 2: 4.'));
      // expect(text[2], equals('Rolling dice 3: 4.'));
      // expect(text[3], equals('Rolling dice 4: 1.'));
    });

    test('evaluating function variable state bug test', () {
      final jsonString = getJsonString(
        'test/inkfiles/function/evaluating-function-variablestate-bug.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      expect(story.continue_(), equals('Start\n'));
      expect(story.continue_(), equals('In tunnel.\n'));

      final result = story.evaluateFunction('function_to_evaluate');

      expect(result, equals('RIGHT'));

      expect(story.continue_(), equals('End\n'));
    });
  });
}
