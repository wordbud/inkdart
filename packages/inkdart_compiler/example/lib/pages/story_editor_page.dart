import 'package:flutter/material.dart';
import 'package:inkdart_compiler/inkdart_compiler.dart';

import 'story_runner_page.dart';

const String _sampleInk = '''
You stand at a fork in the road.
* [Take the left path] -> left
* [Take the right path] -> right

== left ==
The left path winds through dark woods.
-> END

== right ==
The right path leads to a sunlit meadow.
-> END
''';

class StoryEditorPage extends StatefulWidget {
  const StoryEditorPage({super.key});

  @override
  State<StoryEditorPage> createState() => _StoryEditorPageState();
}

class _StoryEditorPageState extends State<StoryEditorPage> {
  final TextEditingController _controller = TextEditingController(
    text: _sampleInk.trim(),
  );
  List<String> _errors = const [];
  List<String> _warnings = const [];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _compileAndRun() {
    final source = _controller.text;
    final compiler = Compiler(source);
    final story = compiler.compile();
    setState(() {
      _errors = List.unmodifiable(compiler.errors);
      _warnings = List.unmodifiable(compiler.warnings);
    });
    if (story == null || compiler.errors.isNotEmpty) {
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StoryRunnerPage(title: 'Your Story', inkSource: source),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Write an Ink story'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: _compileAndRun,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Compile & Run'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                controller: _controller,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 14),
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: 'Type your Ink source here…',
                  alignLabelWithHint: true,
                ),
              ),
            ),
          ),
          if (_errors.isNotEmpty || _warnings.isNotEmpty)
            _DiagnosticsPanel(
              errors: _errors,
              warnings: _warnings,
              onDismiss: () => setState(() {
                _errors = const [];
                _warnings = const [];
              }),
              theme: theme,
            ),
        ],
      ),
    );
  }
}

class _DiagnosticsPanel extends StatelessWidget {
  const _DiagnosticsPanel({
    required this.errors,
    required this.warnings,
    required this.onDismiss,
    required this.theme,
  });

  final List<String> errors;
  final List<String> warnings;
  final VoidCallback onDismiss;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final hasErrors = errors.isNotEmpty;
    final color = hasErrors
        ? theme.colorScheme.errorContainer
        : Colors.amber.shade100;
    final onColor = hasErrors
        ? theme.colorScheme.onErrorContainer
        : Colors.amber.shade900;
    return Container(
      width: double.infinity,
      color: color,
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                hasErrors ? Icons.error_outline : Icons.warning_amber,
                color: onColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  hasErrors
                      ? '${errors.length} compile error${errors.length == 1 ? '' : 's'}'
                      : '${warnings.length} warning${warnings.length == 1 ? '' : 's'}',
                  style: theme.textTheme.titleSmall?.copyWith(color: onColor),
                ),
              ),
              IconButton(
                icon: Icon(Icons.close, color: onColor),
                onPressed: onDismiss,
              ),
            ],
          ),
          const SizedBox(height: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 160),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final e in errors)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: SelectableText(
                        e,
                        style: TextStyle(
                          color: onColor,
                          fontFamily: 'monospace',
                          fontSize: 13,
                        ),
                      ),
                    ),
                  for (final w in warnings)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: SelectableText(
                        'warning: $w',
                        style: TextStyle(
                          color: onColor,
                          fontFamily: 'monospace',
                          fontSize: 13,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
