import '../i_file_handler.dart';

// This class replaces upstream's DefaultFileHandler. It doesn't perform
// any resolution and warns the user about providing a proper file handler
// when INCLUDE statements are parsed. Since the JavaScript parser can be
// executed in different environments, we let the user decide which
// FileHandler is best for their use-case. See PosixFileHandler and
// JsonFileHandler.
class DefaultFileHandler implements CompilerIFileHandler {
  //----------------------------
  // PUBLIC METHODS

  @override
  String resolveInkFilename(String filename, [String? sourceFilename]) {
    throw Exception(
      "Can't resolve filename because no FileHandler was provided when "
      "instantiating the parser / compiler.",
    );
  }

  @override
  String loadInkFileContents(String filename, [String? sourceFilename]) {
    throw Exception(
      "Can't load ink content because no FileHandler was provided when "
      "instantiating the parser / compiler.",
    );
  }
}
