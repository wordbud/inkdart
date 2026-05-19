import 'package:flutter/material.dart';

import '../widgets/story_view.dart';

class StoryRunnerPage extends StatelessWidget {
  const StoryRunnerPage({
    super.key,
    required this.title,
    required this.inkSource,
  });

  final String title;
  final String inkSource;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: StoryView(inkSource: inkSource),
    );
  }
}
