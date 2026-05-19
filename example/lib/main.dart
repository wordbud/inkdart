import 'package:flutter/material.dart';

import 'pages/home_page.dart';

void main() {
  runApp(const InkdartExampleApp());
}

class InkdartExampleApp extends StatelessWidget {
  const InkdartExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Inkdart Example',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}
