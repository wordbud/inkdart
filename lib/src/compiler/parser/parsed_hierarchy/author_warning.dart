import '../../../runtime_engine/object.dart';
import 'object.dart';

class ParsedAuthorWarning extends ParsedObject {
  final String warningMessage;

  ParsedAuthorWarning(this.warningMessage) : super();

  @override
  String get typeName => 'AuthorWarning';

  @override
  RuntimeObject? generateRuntimeObject() {
    warning(warningMessage);
    return null;
  }
}
