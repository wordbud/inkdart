import 'package:flutter/material.dart';
import 'package:inkdart_runtime/inkdart_runtime.dart';

import '../widgets/story_view.dart';

class StoryRunnerPage extends StatelessWidget {
  const StoryRunnerPage({
    super.key,
    required this.title,
    required this.createStory,
  });

  final String title;
  final RuntimeStory Function() createStory;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: StoryView(createStory: createStory),
    );
  }
}
