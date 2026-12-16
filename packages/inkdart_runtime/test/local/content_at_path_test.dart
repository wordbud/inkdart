import 'package:inkdart_runtime/object_model.dart';
import 'package:test/test.dart';

/// Compiled from:
///
/// ```ink
/// -> DONE
/// === baker ===
/// Hi.
/// -> DONE
/// ```
const _bakerStory =
    '{"inkVersion":21,"root":[["done",["done",{"#n":"g-0"}],null],"done",'
    '{"baker":["^Hi.","\\n","done",null]}],"listDefs":{}}';

/// Compiled from:
///
/// ```ink
/// -> baker.greet
/// === baker ===
/// = greet
/// Hi.
/// Bye.
/// -> DONE
/// ```
const _storyWithStitch =
    '{"inkVersion":21,"root":[[{"->":"baker.greet"},["done",{"#n":"g-0"}],'
    'null],"done",{"baker":[{"->":".^.greet"},{"greet":["^Hi.","\\n",'
    '"^Bye.","\\n","done",null]}]}],"listDefs":{}}';

/// [_storyWithStitch] edited so that `baker` no longer has the `greet` stitch.
/// Compiled from:
///
/// ```ink
/// -> baker
/// === baker ===
/// Hi.
/// Bye.
/// -> DONE
/// ```
const _storyWithoutStitch =
    '{"inkVersion":21,"root":[[{"->":"baker"},["done",{"#n":"g-0"}],null],'
    '"done",{"baker":["^Hi.","\\n","^Bye.","\\n","done",null]}],'
    '"listDefs":{}}';

void main() {
  group('RuntimeStory.contentAtPath', () {
    test('finds content at a path that resolves', () {
      final story = RuntimeStory.fromJson(_bakerStory);

      final result = story.contentAtPath(
        RuntimePath.fromComponentsString('baker'),
      );

      expect(result.approximate, isFalse);
      expect(result.correctObj, isA<RuntimeContainer>());
      expect(result.container?.name, 'baker');
    });

    test('approximates a path whose first component is missing', () {
      final story = RuntimeStory.fromJson(_bakerStory);

      final result = story.contentAtPath(
        RuntimePath.fromComponentsString('old_friend'),
      );

      expect(result.approximate, isTrue);
      expect(result.correctObj, isNull);
    });

    test('approximates a missing path to its deepest existing container', () {
      final story = RuntimeStory.fromJson(_bakerStory);

      final result = story.contentAtPath(
        RuntimePath.fromComponentsString('baker.gone'),
      );

      expect(result.approximate, isTrue);
      expect(result.correctObj, isNull);
      expect(result.container?.name, 'baker');
    });

    test('approximates a path that runs through content that is no '
        'container', () {
      final story = RuntimeStory.fromJson(_bakerStory);

      final result = story.contentAtPath(
        RuntimePath.fromComponentsString('baker.0.x'),
      );

      expect(result.approximate, isTrue);
      expect(result.correctObj, isNull);
    });
  });

  test('a state saved in a story loads into an edited version of it, '
      'approximating the location it was at', () {
    final original = RuntimeStory.fromJson(_storyWithStitch);
    expect(original.continue_(), 'Hi.\n');
    final savedState = original.state.toJson();

    final warnings = <String>[];
    final edited = RuntimeStory.fromJson(_storyWithoutStitch)
      ..onError = (message, type) {
        if (type == InkErrorType.warning) warnings.add(message);
      };
    edited.state.loadJson(savedState);

    expect(edited.continue_(), 'Bye.\n');
    expect(warnings, contains(contains("'baker.greet'")));
  });
}
