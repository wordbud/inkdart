import 'package:test/test.dart';
import 'package:inkdart_runtime/inkdart_runtime.dart';
import 'common/test_convenience_methods.dart';

// External function implementations
class ExtFunc1 {
  dynamic call(List<dynamic> args) {
    final x = args[0];
    final y = args[1];

    return x - y;
  }
}

class ExtFunc2 {
  dynamic call(List<dynamic> args) {
    return 'Hello world';
  }
}

class ExtFunc3 {
  dynamic call(List<dynamic> args) {
    final value = args[0] as int;
    return value != 1;
  }
}

class ExtFunc4 {
  dynamic call(List<dynamic> args) {
    final value = args[0];
    return !value;
  }
}

class VObserver {
  int expectedValue;

  VObserver(this.expectedValue);

  void changed(String variableName, dynamic newValue) {
    if (variableName != 'x') {
      throw Exception('Unexpected variable name: $variableName');
    }

    expect(newValue, equals(expectedValue));

    expectedValue = 10;
  }
}

void main() {
  group('Runtime Tests', () {
    test('external_function', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/runtime/external-function-2-arg.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      story.bindExternalFunction(
        'externalFunction',
        ExtFunc1().call,
        lookaheadSafe: true,
      );

      nextAll(story, text);
      expect(text.length, equals(1));
      expect(text[0], equals('The value is -1.'));
    });

    test('external_function_zero_arguments', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/runtime/external-function-0-arg.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      story.bindExternalFunction(
        'externalFunction',
        ExtFunc2().call,
        lookaheadSafe: true,
      );

      nextAll(story, text);
      expect(text.length, equals(1));
      expect(text[0], equals('The value is Hello world.'));
    });

    test('external_function_one_arguments', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/runtime/external-function-1-arg.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      story.bindExternalFunction(
        'externalFunction',
        ExtFunc3().call,
        lookaheadSafe: true,
      );

      nextAll(story, text);
      expect(text.length, equals(1));
      expect(text[0], equals('The value is false.'));
    });

    // Skipping this test below (ported from the Rust implementation) since the
    // type coercion is not available in this Dart implementation - see comment
    // in the `Story.tryCoerce` method.

    // test('external_function_coerce_test', () {
    //   final jsonString = getJsonString(
    // 'test/from_blade-ink-rs/inkfiles/runtime/external-function-1-arg.ink.json',
    //   );
    //   final story = RuntimeStory.fromJson(jsonString);
    //   final text = <String>[];

    //   story.bindExternalFunction(
    //     'externalFunction',
    //     ExtFunc4().call,
    //     lookaheadSafe: true,
    //   );

    //   nextAll(story, text);
    //   expect(text.length, equals(1));
    //   expect(text[0], equals('The value is false.'));
    // });

    test('external_function_fallback_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/runtime/external-function-2-arg.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      story.allowExternalFunctionFallbacks = true;

      nextAll(story, text);
      expect(text.length, equals(1));
      expect(text[0], equals('The value is 7.'));
    });

    test('variable_observers_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/runtime/variable-observers.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      story.observeVariable('x', VObserver(5).changed);

      nextAll(story, text);
      story.chooseChoiceIndex(0);
      nextAll(story, text);
    });

    test('set_and_get_variable_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/runtime/set-get-variables.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      expect(story.state.variablesState['x'], equals(10));

      story.state.variablesState['x'] = 15;

      expect(story.state.variablesState['x'], equals(15));

      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('OK'));
    });

    test('set_non_existant_variable_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/runtime/set-get-variables.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);

      expect(
        () => story.state.variablesState['y'] = 'earth',
        throwsA(isA<Exception>()),
      );

      expect(story.state.variablesState['x'], equals(10));

      story.state.variablesState['x'] = 15;

      expect(story.state.variablesState['x'], equals(15));

      story.chooseChoiceIndex(0);

      text.clear();
      nextAll(story, text);

      expect(text.length, equals(1));
      expect(text[0], equals('OK'));
    });

    test('jump_knot_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/runtime/jump-knot.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      story.choosePathString('two');
      nextAll(story, text);
      expect(text[0], equals('Two'));

      text.clear();
      story.choosePathString('three');
      nextAll(story, text);
      expect(text[0], equals('Three'));

      text.clear();
      story.choosePathString('one');
      nextAll(story, text);
      expect(text[0], equals('One'));

      text.clear();
      story.choosePathString('two');
      nextAll(story, text);
      expect(text[0], equals('Two'));
    });

    test('jump_stitch_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/runtime/jump-stitch.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      story.choosePathString('two.sthree');
      nextAll(story, text);
      expect(text[0], equals('Two.3'));

      text.clear();
      story.choosePathString('one.stwo');
      nextAll(story, text);
      expect(text[0], equals('One.2'));

      text.clear();
      story.choosePathString('one.sone');
      nextAll(story, text);
      expect(text[0], equals('One.1'));

      text.clear();
      story.choosePathString('two.stwo');
      nextAll(story, text);
      expect(text[0], equals('Two.2'));
    });

    test('read_visit_counts_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/runtime/read-visit-counts.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      expect(story.state.visitCountAtPathString('two.s2'), equals(4));
      expect(story.state.visitCountAtPathString('two'), equals(5));
    });

    test('load_save_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/runtime/load-save.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);
      final text = <String>[];

      nextAll(story, text);
      expect(text.length, equals(1));
      expect(text[0], equals('We arrived into London at 9.45pm exactly.'));

      // save the game state
      final saveString = story.state.toJson();

      // recreate game and load state
      RuntimeStory.fromJson(jsonString);
      story.state.loadJson(saveString);

      story.chooseChoiceIndex(0);

      nextAll(story, text);
      expect(text[1], equals('"There is not a moment to lose!" I declared.'));
      expect(
        text[2],
        equals('We hurried home to Savile Row as fast as we could.'),
      );

      // check that we are at the end
      expect(story.canContinue, isFalse);
      expect(story.currentChoices.length, equals(0));
    });
  });
}
