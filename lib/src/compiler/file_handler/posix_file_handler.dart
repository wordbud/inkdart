import 'dart:io';
import 'package:path/path.dart' as path;
import '../i_file_handler.dart';

// This class replaces upstream's DefaultFileHandler.
class PosixFileHandler implements IFileHandler {
  final String rootPath;

  PosixFileHandler([this.rootPath = '']);

  @override
  String resolveInkFilename(String filename, [String? sourceFilename]) {
    return path.resolve(Directory.current.path, rootPath, filename);
  }

  @override
  String loadInkFileContents(String filename, [String? sourceFilename]) {
    return File(filename).readAsStringSync();
  }
}

