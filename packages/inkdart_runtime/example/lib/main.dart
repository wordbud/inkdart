import 'package:flutter/material.dart';

import 'pages/story_picker_page.dart';

void main() {
  runApp(const InkdartRuntimeExampleApp());
}

class InkdartRuntimeExampleApp extends StatelessWidget {
  const InkdartRuntimeExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'inkdart_runtime Example',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const StoryPickerPage(),
    );
  }
}
