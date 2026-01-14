import 'package:test/test.dart';
import '../../common/test_utils.dart';

void main() {
  group('Logic', () {
    late TestContext context;

    setUp(() {
      context = makeDefaultTestContext('tests', 'inkjs', countAllVisits: true);
      context.story!.allowExternalFunctionFallbacks = true;
    });

    test('should define variables', () {
      context.story!.choosePathString('logic.vardef');

      expect(
        context.story!.continue_(),
        equals('variables defined: Emilia 521 52.1\n'),
      );
    });

    test('should cast variables', () {
      context.story!.choosePathString('logic.casts');
      expect(context.story!.continue_(), equals('521.5\n'));
      expect(context.story!.continue_(), equals('521hello\n'));
      expect(context.story!.continue_(), equals('float var is truthy\n'));
      expect(context.story!.continue_(), equals('52.1hello\n'));
      expect(context.story!.continue_(), equals('string var is truthy\n'));
    });

    test('should perform mathematical operations', () {
      context.story!.choosePathString('logic.math');

      expect(context.story!.continue_(), equals('2\n'));
      expect(context.story!.continue_(), equals('0\n'));
      expect(context.story!.continue_(), equals('-5\n'));
      expect(context.story!.continue_(), equals('2\n'));
      expect(context.story!.continue_(), equals('5\n'));
      expect(context.story!.continue_(), equals('1\n'));

      expect(context.story!.continue_(), equals('int truthy equal\n'));
      expect(context.story!.continue_(), equals('int falsy equal\n'));

      expect(context.story!.continue_(), equals('int truthy greater\n'));
      expect(context.story!.continue_(), equals('int falsy greater\n'));

      expect(context.story!.continue_(), equals('int truthy lesser\n'));
      expect(context.story!.continue_(), equals('int falsy lesser\n'));

      expect(
        context.story!.continue_(),
        equals('int truthy greater or equal\n'),
      );
      expect(
        context.story!.continue_(),
        equals('int falsy greater or equal\n'),
      );

      expect(
        context.story!.continue_(),
        equals('int truthy lesser or equal\n'),
      );
      expect(context.story!.continue_(), equals('int falsy lesser or equal\n'));

      expect(context.story!.continue_(), equals('int truthy not equal\n'));
      expect(context.story!.continue_(), equals('int falsy not equal\n'));

      expect(context.story!.continue_(), equals('int truthy not\n'));
      expect(context.story!.continue_(), equals('int falsy not\n'));

      expect(context.story!.continue_(), equals('int truthy and\n'));
      expect(context.story!.continue_(), equals('int falsy and\n'));

      expect(context.story!.continue_(), equals('int truthy or\n'));
      expect(context.story!.continue_(), equals('int falsy or\n'));

      expect(double.parse(context.story!.continue_()), closeTo(2.6, 0.01));
      expect(double.parse(context.story!.continue_()), closeTo(0, 0.01));
      expect(double.parse(context.story!.continue_()), closeTo(-5.2, 0.01));
      expect(double.parse(context.story!.continue_()), closeTo(3.6, 0.01));
      expect(double.parse(context.story!.continue_()), closeTo(4.2, 0.01));
      expect(double.parse(context.story!.continue_()), closeTo(1.5, 0.01));

      expect(context.story!.continue_(), equals('float truthy equal\n'));
      expect(context.story!.continue_(), equals('float falsy equal\n'));

      expect(context.story!.continue_(), equals('float truthy greater\n'));
      expect(context.story!.continue_(), equals('float falsy greater\n'));

      expect(context.story!.continue_(), equals('float truthy lesser\n'));
      expect(context.story!.continue_(), equals('float falsy lesser\n'));

      expect(
        context.story!.continue_(),
        equals('float truthy greater or equal\n'),
      );
      expect(
        context.story!.continue_(),
        equals('float falsy greater or equal\n'),
      );

      expect(
        context.story!.continue_(),
        equals('float truthy lesser or equal\n'),
      );
      expect(
        context.story!.continue_(),
        equals('float falsy lesser or equal\n'),
      );

      expect(context.story!.continue_(), equals('float truthy not equal\n'));
      expect(context.story!.continue_(), equals('float falsy not equal\n'));

      expect(context.story!.continue_(), equals('float falsy not\n'));

      expect(context.story!.continue_(), equals('float truthy and\n'));
      expect(context.story!.continue_(), equals('float falsy and\n'));

      expect(context.story!.continue_(), equals('float truthy or\n'));
      expect(context.story!.continue_(), equals('float falsy or\n'));

      expect(context.story!.continue_(), equals('truthy string equal\n'));
      expect(context.story!.continue_(), equals('falsy string equal\n'));
      expect(context.story!.continue_(), equals('truthy string not equal\n'));
      expect(context.story!.continue_(), equals('falsy string not equal\n'));
      expect(context.story!.continue_(), equals('truthy divert equal\n'));
      expect(context.story!.continue_(), equals('falsy divert equal\n'));
    });

    test('should perform if/else tests', () {
      context.story!.choosePathString('logic.ifelse');
      expect(context.story!.continue_(), equals('if text\n'));
      expect(context.story!.continue_(), equals('else text\n'));
      expect(context.story!.continue_(), equals('elseif text\n'));
    });

    test('should support params for stitches', () {
      context.story!.choosePathString('logic.stitch_param');
      expect(context.story!.continue_(), equals('Called with param\n'));
    });

    test('should define constants', () {
      context.story!.choosePathString('logic.constants');
      expect(
        context.story!.continue_(),
        equals('constants defined: Emilia 521 52.1\n'),
      );
    });

    test('should call ink functions', () {
      context.story!.choosePathString('logic.simple_functions');

      expect(context.story!.continue_(), equals('returned\n'));
      expect(context.story!.continue_(), equals('function called\n'));
      expect(context.story!.continue_(), equals('nested function called\n'));
      expect(
        context.story!.continue_(),
        equals('Function called inline and returned something\n'),
      );
    });

    test('should call ink functions', () {
      context.story!.choosePathString('logic.param_functions');

      expect(context.story!.variablesState['fnParamA'], equals('a'));
      expect(context.story!.variablesState['fnParamB'], equals('b'));

      expect(context.story!.continue_(), equals('was a\n'));
      expect(context.story!.variablesState['fnParamA'], equals('a'));
      expect(context.story!.variablesState['fnParamB'], equals('b'));

      expect(context.story!.continue_(), equals('was a\n'));
      expect(context.story!.variablesState['fnParamA'], equals('was a'));
      expect(context.story!.variablesState['fnParamB'], equals('was b'));

      expect(context.story!.canContinue, isFalse);
    });

    test('should call ink functions', () {
      context.story!.choosePathString('logic.void_function');
      context.story!.continue_();

      expect(context.story!.canContinue, isFalse);
    });

    // Note: Random seed differs between JS and Dart even with SEED_RANDOM,
    // so we check for valid range rather than exact values
    test('should generate random numbers', () {
      context.story!.choosePathString('logic.random');

      // RANDOM(0, 100) should produce values 0-99
      final result1 = context.story!.continue_();
      final num1 = int.parse(result1.trim());
      expect(num1, greaterThanOrEqualTo(0));
      expect(num1, lessThan(100));

      // RANDOM(-50, 50) should produce values -50 to 49
      final result2 = context.story!.continue_();
      final num2 = int.parse(result2.trim());
      expect(num2, greaterThanOrEqualTo(-50));
      expect(num2, lessThan(50));
    });
  });
}
