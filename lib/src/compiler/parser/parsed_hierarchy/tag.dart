import '../../../../runtime_engine/control_command.dart';
import '../../../../runtime_engine/object.dart' as runtime;
import '../../../../runtime_engine/tag.dart';
import 'object.dart';
import 'wrap.dart';

class Tag extends ParsedObject {
  bool isStart;
  bool inChoice;

  Tag(this.isStart, [this.inChoice = false]) : super();

  @override
  String get typeName => 'Tag';

  @override
  RuntimeObject? generateRuntimeObject() {
    if (isStart) {
      return RuntimeControlCommand.beginTag();
    } else {
      return RuntimeControlCommand.endTag();
    }
  }

  @override
  String toString() {
    if (isStart) {
      return '#StartTag';
    } else {
      return '#EndTag';
    }
  }
}

class LegacyTag extends Wrap<RuntimeTag> {
  LegacyTag(RuntimeTag tag) : super(tag);

  @override
  String get typeName => 'Tag';
}

