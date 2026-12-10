import 'package:flutter/material.dart';
import 'package:inkdart_compiler/inkdart_compiler.dart';
import 'package:inkdart_runtime/inkdart_runtime.dart';

class StoryView extends StatefulWidget {
  const StoryView({super.key, required this.inkSource});

  final String inkSource;

  @override
  State<StoryView> createState() => _StoryViewState();
}

class _StoryViewState extends State<StoryView> {
  late RuntimeStory _story;
  final List<String> _output = [];
  final ScrollController _scrollController = ScrollController();
  String? _runtimeError;

  @override
  void initState() {
    super.initState();
    _resetStory();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _resetStory() {
    final compiler = Compiler(widget.inkSource);
    final story = compiler.compile();
    if (story == null || compiler.errors.isNotEmpty) {
      _runtimeError = compiler.errors.isNotEmpty
          ? compiler.errors.first
          : 'Unknown compile error';
      _output.clear();
      return;
    }
    _story = story;
    _runtimeError = null;
    _output.clear();
    _drainContinuables();
  }

  void _drainContinuables() {
    try {
      while (_story.canContinue) {
        final line = _story.continue_();
        if (line.trim().isNotEmpty) {
          _output.add(line.trimRight());
        }
      }
    } on RuntimeStoryException catch (e) {
      _runtimeError = e.toString();
    }
    _scheduleScrollToBottom();
  }

  void _scheduleScrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  void _choose(int index) {
    setState(() {
      _output.add('› ${_story.currentChoices[index].text ?? ''}');
      _story.chooseChoiceIndex(index);
      _drainContinuables();
    });
  }

  void _restart() {
    setState(_resetStory);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_runtimeError != null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 48, color: theme.colorScheme.error),
            const SizedBox(height: 12),
            SelectableText(
              _runtimeError!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.error,
                fontFamily: 'monospace',
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _restart,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    final choices = _story.currentChoices;
    final ended = !_story.canContinue && choices.isEmpty;

    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.all(16),
            itemCount: _output.length + (ended ? 1 : 0),
            itemBuilder: (context, index) {
              if (index < _output.length) {
                final line = _output[index];
                final isChoiceEcho = line.startsWith('› ');
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SelectableText(
                    line,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontStyle: isChoiceEcho
                          ? FontStyle.italic
                          : FontStyle.normal,
                      color: isChoiceEcho
                          ? theme.colorScheme.primary
                          : theme.textTheme.bodyLarge?.color,
                    ),
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: Text(
                    '— The End —',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.outline,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.all(12),
          child: ended
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _restart,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Restart'),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (int i = 0; i < choices.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: OutlinedButton(
                          onPressed: () => _choose(i),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(choices[i].text ?? ''),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
