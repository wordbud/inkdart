import '../i_file_handler.dart';

class JsonFileHandler implements CompilerIFileHandler {
  final Map<String, String> fileHierarchy;

  JsonFileHandler(this.fileHierarchy);

  @override
  String resolveInkFilename(String filename, [String? sourceFilename]) {
    if (fileHierarchy.containsKey(filename)) return filename;
    throw Exception(
      'Cannot locate $filename. Are you trying a relative import ? This is not yet implemented.',
    );
  }

  @override
  String loadInkFileContents(String filename, [String? sourceFilename]) {
    if (fileHierarchy.containsKey(filename)) {
      return fileHierarchy[filename]!;
    } else {
      throw Exception('Cannot open $filename.');
    }
  }
}
