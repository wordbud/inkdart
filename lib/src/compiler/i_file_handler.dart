abstract class CompilerIFileHandler {
  String resolveInkFilename(String filename, [String? sourceFilename]);
  String loadInkFileContents(String filename, [String? sourceFilename]);
}
