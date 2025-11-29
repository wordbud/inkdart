import '../runtime_engine/error.dart';
import 'i_file_handler.dart';

class CompilerOptions {
  final String? sourceFilename;
  final List<String> pluginNames;
  final bool countAllVisits;
  final InkErrorHandler? errorHandler;
  final CompilerIFileHandler? fileHandler;

  CompilerOptions({
    this.sourceFilename,
    List<String>? pluginNames,
    this.countAllVisits = false,
    this.errorHandler,
    this.fileHandler,
  }) : pluginNames = pluginNames ?? [];
}
