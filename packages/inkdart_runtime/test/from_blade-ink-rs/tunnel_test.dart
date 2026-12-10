import 'package:test/test.dart';
import 'package:inkdart_runtime/inkdart_runtime.dart';
import 'common/test_convenience_methods.dart';

void main() {
  group('Tunnel Tests', () {
    test('tunnel_onwards_divert_override_test', () {
      final jsonString = getJsonString(
        'test/from_blade-ink-rs/inkfiles/tunnels/tunnel-onwards-divert-override.ink.json',
      );
      final story = RuntimeStory.fromJson(jsonString);

      expect(story.continueMaximally(), equals('This is A\nNow in B.\n'));
    });
  });
}
