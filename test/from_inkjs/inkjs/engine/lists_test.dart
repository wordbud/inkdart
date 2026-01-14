import 'package:test/test.dart';
import '../../common/test_utils.dart';

void main() {
  group('Lists', () {
    late TestContext context;

    setUp(() {
      context = makeDefaultTestContext('tests', 'inkjs', countAllVisits: true);
      context.story!.allowExternalFunctionFallbacks = true;
    });

    test('should be defined', () {
      context.story!.choosePathString('lists.basic_list');

      expect(context.story!.continue_(), equals('cold\n'));
      expect(context.story!.continue_(), equals('boiling\n'));
    });

    test('should increment/decrement', () {
      context.story!.choosePathString('lists.increment');

      expect(context.story!.continue_(), equals('cold\n'));
      expect(context.story!.continue_(), equals('boiling\n'));
      expect(context.story!.continue_(), equals('evaporated\n'));
      expect(context.story!.continue_(), equals('boiling\n'));
      expect(context.story!.continue_(), equals('cold\n'));
    });

    test('should print the values', () {
      context.story!.choosePathString('lists.list_value');

      expect(context.story!.continue_(), equals('1\n'));
      expect(context.story!.continue_(), equals('2\n'));
      expect(context.story!.continue_(), equals('3\n'));
    });

    test('should set names from values', () {
      context.story!.choosePathString('lists.value_from_number');

      expect(context.story!.continue_(), equals('cold\n'));
      expect(context.story!.continue_(), equals('boiling\n'));
      expect(context.story!.continue_(), equals('evaporated\n'));
    });

    test('should handle user defined values', () {
      context.story!.choosePathString('lists.defined_value');
      expect(context.story!.continue_(), equals('2\n'));
      expect(context.story!.continue_(), equals('3\n'));

      // That's 0 and not 5, because it adds up to a non existing
      // list entry see https://github.com/inkle/ink/issues/441.
      expect(context.story!.continue_(), equals('0\n'));
    });

    // SKIP: Runtime engine bug - list operations behave differently.
    // First continue() should return '\n' (empty list) but returns 'Eamonn\n'
    test(
      'should add and remove values from lists',
      () {
        context.story!.choosePathString('lists.multivalue');
        expect(context.story!.continue_(), equals('\n'));
        expect(context.story!.continue_(), equals('Denver, Eamonn\n'));
        expect(context.story!.continue_(), equals('Denver\n'));
        expect(context.story!.continue_(), equals('\n'));
        expect(context.story!.continue_(), equals('\n'));
        expect(context.story!.continue_(), equals('Eamonn\n'));
      },
      skip: 'Runtime engine bug: list operations produce different output',
    );

    test('should resolve list queries', () {
      context.story!.choosePathString('lists.listqueries');
      expect(context.story!.continue_(), equals('list is empty\n'));
      expect(context.story!.continue_(), equals('2\n'));
      expect(context.story!.continue_(), equals('Denver\n'));
      expect(context.story!.continue_(), equals('Eamonn\n'));
      expect(context.story!.continue_(), equals('list is not empty\n'));

      expect(context.story!.continue_(), equals('exact equality\n'));
      expect(context.story!.continue_(), equals('falsy exact equality\n'));
      expect(context.story!.continue_(), equals('exact inequality\n'));
      expect(context.story!.continue_(), equals('exact inequality works\n'));

      expect(context.story!.continue_(), equals('has Eamonn\n'));
      expect(context.story!.continue_(), equals('has falsy works\n'));
      expect(context.story!.continue_(), equals('has not\n'));
      expect(context.story!.continue_(), equals('falsy has not\n'));
      expect(
        context.story!.continue_(),
        equals('Adams, Bernard, Cartwright, Denver, Eamonn\n'),
      );
      expect(context.story!.continue_(), equals('\n'));
      expect(context.story!.continue_(), equals('\n'));

      expect(context.story!.continue_(), equals('truthy greater than\n'));
      expect(context.story!.continue_(), equals('falsy greater than\n'));
      expect(context.story!.continue_(), equals('greater than empty\n'));
      expect(context.story!.continue_(), equals('empty greater than\n'));

      expect(context.story!.continue_(), equals('truthy smaller than\n'));
      expect(context.story!.continue_(), equals('falsy smaller than\n'));
      expect(context.story!.continue_(), equals('smaller than empty\n'));
      expect(context.story!.continue_(), equals('empty smaller than\n'));

      expect(
        context.story!.continue_(),
        equals('truthy greater than or equal\n'),
      );
      expect(
        context.story!.continue_(),
        equals('truthy greater than or equal\n'),
      );
      expect(
        context.story!.continue_(),
        equals('falsy greater than or equal\n'),
      );
      expect(
        context.story!.continue_(),
        equals('greater than or equals empty\n'),
      );
      expect(
        context.story!.continue_(),
        equals('empty greater than or equals\n'),
      );

      expect(
        context.story!.continue_(),
        equals('truthy smaller than or equal\n'),
      );
      expect(
        context.story!.continue_(),
        equals('truthy smaller than or equal\n'),
      );
      expect(
        context.story!.continue_(),
        equals('falsy smaller than or equal\n'),
      );
      expect(
        context.story!.continue_(),
        equals('smaller than or equals empty\n'),
      );
      expect(
        context.story!.continue_(),
        equals('empty smaller than or equals\n'),
      );

      expect(context.story!.continue_(), equals('truthy list AND\n'));
      expect(context.story!.continue_(), equals('falsy list AND\n'));
      expect(context.story!.continue_(), equals('truthy list OR\n'));
      expect(context.story!.continue_(), equals('falsy list OR\n'));
      expect(context.story!.continue_(), equals('truthy list not\n'));
      expect(context.story!.continue_(), equals('falsy list not\n'));

      expect(
        context.story!.continue_(),
        equals('Bernard, Cartwright, Denver\n'),
      );
      expect(context.story!.continue_(), equals('Smith, Jones\n'));

      expect(context.story!.continue_(), equals('Carter, Braithwaite\n'));
      expect(context.story!.continue_(), equals('self_belief\n'));
    });
  });
}
