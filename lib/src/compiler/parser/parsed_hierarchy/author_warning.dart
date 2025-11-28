import '../../../runtime_engine/object.dart';
import 'object.dart';

class AuthorWarning extends ParsedObject {
  final String warningMessage;

  AuthorWarning(this.warningMessage) : super();

  @override
  String get typeName => 'AuthorWarning';

  @override
  RuntimeObject? generateRuntimeObject() {
    warning(warningMessage);
    return null;
  }
}
