import '../i_file_handler.dart';

class JsonFileHandler implements CompilerIFileHandler {
  //----------------------------
  // INSTANCE VARIABLES

  final Map<String, String> _fileHierarchy;

  //----------------------------
  // CONSTRUCTORS

  JsonFileHandler(this._fileHierarchy);

  //----------------------------
  // PUBLIC METHODS

  @override
  String resolveInkFilename(String filename, [String? sourceFilename]) {
    if (_fileHierarchy.containsKey(filename)) return filename;
    throw Exception(
      'Cannot locate $filename. Are you trying a relative import ? '
      'This is not yet implemented.',
    );
  }

  @override
  String loadInkFileContents(String filename, [String? sourceFilename]) {
    if (_fileHierarchy.containsKey(filename)) {
      return _fileHierarchy[filename]!;
    } else {
      throw Exception('Cannot open $filename.');
    }
  }
}
