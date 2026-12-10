import 'package:inkdart_runtime/inkdart_runtime.dart';
import 'package:test/test.dart';

/// A story whose root prints one line and then runs out of content, with no
/// `-> DONE` or `-> END`, so continuing it raises a runtime error.
const _storyWithoutEnd =
    '{"inkVersion":21,"root":[["^Hello","\\n",null],null],'
    '"listDefs":{}}';

void main() {
  group('RuntimeStory.onError through the public library', () {
    test('reports a runtime error to an InkErrorHandler as InkErrorType', () {
      final reported = <(String, InkErrorType)>[];
      void record(String message, InkErrorType type) {
        reported.add((message, type));
      }

      final InkErrorHandler handler = record;
      final story = RuntimeStory.fromJson(_storyWithoutEnd)..onError = handler;

      expect(story.continue_(), 'Hello\n');

      expect(reported, hasLength(1));
      expect(reported.single.$1, contains('ran out of content'));
      expect(reported.single.$2, InkErrorType.error);
    });

    test('throws RuntimeStoryException when no handler is set', () {
      final story = RuntimeStory.fromJson(_storyWithoutEnd);

      expect(story.continue_, throwsA(isA<RuntimeStoryException>()));
    });
  });
}
