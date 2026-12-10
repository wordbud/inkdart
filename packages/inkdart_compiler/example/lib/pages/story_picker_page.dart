import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:inkdart_compiler/inkdart_compiler.dart';

import 'story_runner_page.dart';

class StoryPickerPage extends StatefulWidget {
  const StoryPickerPage({super.key});

  @override
  State<StoryPickerPage> createState() => _StoryPickerPageState();
}

class _StoryPickerPageState extends State<StoryPickerPage> {
  late Future<List<String>> _presetsFuture;

  @override
  void initState() {
    super.initState();
    _presetsFuture = _loadPresetList();
  }

  Future<List<String>> _loadPresetList() async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final inkAssets =
        manifest
            .listAssets()
            .where(
              (path) => path.startsWith('assets/ink/') && path.endsWith('.ink'),
            )
            .toList()
          ..sort();
    return inkAssets;
  }

  String _displayName(String assetPath) {
    final basename = assetPath.split('/').last;
    final stem = basename.endsWith('.ink')
        ? basename.substring(0, basename.length - 4)
        : basename;
    return stem.replaceAll('_', ' ');
  }

  Future<void> _openPreset(String assetPath) async {
    final source = await rootBundle.loadString(assetPath);
    final compiler = Compiler(source);
    final story = compiler.compile();
    if (!mounted) return;
    if (story == null || compiler.errors.isNotEmpty) {
      final message = compiler.errors.isNotEmpty
          ? compiler.errors.first
          : 'Unknown compile error';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Compile error: $message')));
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            StoryRunnerPage(title: _displayName(assetPath), inkSource: source),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pick a preset story')),
      body: FutureBuilder<List<String>>(
        future: _presetsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          final presets = snapshot.data ?? const [];
          if (presets.isEmpty) {
            return const Center(child: Text('No preset stories found.'));
          }
          return ListView.separated(
            itemCount: presets.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final assetPath = presets[index];
              return ListTile(
                leading: const Icon(Icons.auto_stories),
                title: Text(_displayName(assetPath)),
                subtitle: Text(assetPath),
                onTap: () => _openPreset(assetPath),
              );
            },
          );
        },
      ),
    );
  }
}
