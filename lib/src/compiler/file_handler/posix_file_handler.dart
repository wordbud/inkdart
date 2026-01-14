import 'dart:io';
import 'package:path/path.dart' as path;
import '../i_file_handler.dart';

// This class replaces upstream's DefaultFileHandler.
class PosixFileHandler implements CompilerIFileHandler {
  //----------------------------
  // INSTANCE VARIABLES

  final String _rootPath;

  //----------------------------
  // CONSTRUCTORS

  PosixFileHandler([this._rootPath = '']);

  //----------------------------
  // PUBLIC METHODS

  @override
  String resolveInkFilename(String filename, [String? sourceFilename]) {
    if (_rootPath.isNotEmpty) {
      return path.absolute(
        path.join(Directory.current.path, _rootPath, filename),
      );
    } else {
      return path.absolute(path.join(Directory.current.path, filename));
    }
  }

  @override
  String loadInkFileContents(String filename, [String? sourceFilename]) {
    return File(filename).readAsStringSync();
  }
}
