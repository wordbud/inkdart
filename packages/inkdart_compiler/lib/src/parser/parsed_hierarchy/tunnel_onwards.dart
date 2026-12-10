import 'package:inkdart_runtime/src/container.dart';
import 'package:inkdart_runtime/src/control_command.dart';
import 'package:inkdart_runtime/src/divert.dart';
import 'package:inkdart_runtime/src/object.dart';
import 'package:inkdart_runtime/src/path.dart';
import 'package:inkdart_runtime/src/value.dart';
import 'package:inkdart_runtime/src/variable_reference.dart';
import 'package:inkdart_runtime/src/void.dart';
import 'package:inkdart_runtime/src/misc_helpers.dart';
import 'divert/divert.dart';
import 'object.dart';
import 'story.dart';

class ParsedTunnelOnwards extends ParsedObject {
  //----------------------------
  // INSTANCE VARIABLES

  RuntimeDivertTargetValue? _overrideDivertTarget;
  ParsedDivert? _divertAfter;

  //----------------------------
  // GETTERS & SETTERS

  ParsedDivert? get divertAfter => _divertAfter;

  set divertAfter(ParsedDivert? value) {
    _divertAfter = value;
    if (_divertAfter != null) {
      addContent(_divertAfter!);
    }
  }

  @override
  String get typeName => 'TunnelOnwards';

  //----------------------------
  // PUBLIC METHODS

  @override
  RuntimeObject? generateRuntimeObject() {
    final container = RuntimeContainer();

    // Set override path for tunnel onwards (or nothing)
    container.addContentObj(RuntimeControlCommand.evalStart());

    if (divertAfter != null) {
      // Generate runtime object's generated code and steal the arguments
      // runtime code
      final returnRuntimeObj = divertAfter!.generateRuntimeObject();
      final returnRuntimeContainer = castOrNull<RuntimeContainer>(
        returnRuntimeObj,
      );
      if (returnRuntimeContainer != null) {
        // Steal all code for generating arguments from the divert
        final args = divertAfter!.args;
        if (args.isNotEmpty) {
          // Steal everything between eval start and eval end
          var evalStart = -1;
          var evalEnd = -1;
          for (
            var ii = 0;
            ii < returnRuntimeContainer.content.length;
            ii += 1
          ) {
            final cmd = castOrNull<RuntimeControlCommand>(
              returnRuntimeContainer.content[ii],
            );
            if (cmd != null) {
              if (evalStart == -1 &&
                  cmd.commandType == RuntimeControlCommandType.evalStart) {
                evalStart = ii;
              } else if (cmd.commandType == RuntimeControlCommandType.evalEnd) {
                evalEnd = ii;
              }
            }
          }

          for (var ii = evalStart + 1; ii < evalEnd; ii += 1) {
            final obj = returnRuntimeContainer.content[ii];
            // prevent error of being moved between owners
            obj.parent = null;
            container.addContentObj(returnRuntimeContainer.content[ii]);
          }
        }
      }
      // Supply the divert target for the tunnel onwards target, either
      // variable or more commonly, the explicit name
      // var returnDivertObj = returnRuntimeObj as Runtime.Divert;
      final returnDivertObj = castOrNull<RuntimeDivert>(returnRuntimeObj);
      if (returnDivertObj != null && returnDivertObj.hasVariableTarget) {
        final runtimeVarRef = RuntimeVariableReference(
          returnDivertObj.variableDivertName,
        );
        container.addContentObj(runtimeVarRef);
      } else {
        _overrideDivertTarget = RuntimeDivertTargetValue(RuntimePath());
        container.addContentObj(_overrideDivertTarget!);
      }
    } else {
      // No divert after tunnel onwards
      container.addContentObj(RuntimeVoid());
    }

    container.addContentObj(RuntimeControlCommand.evalEnd());
    container.addContentObj(RuntimeControlCommand.popTunnel());

    return container;
  }

  @override
  void resolveReferences(ParsedStory context) {
    super.resolveReferences(context);

    if (divertAfter != null && divertAfter!.targetContent != null) {
      _overrideDivertTarget!.targetPath =
          divertAfter!.targetContent!.runtimePath;
    }
  }

  @override
  String toString() => ' -> $_divertAfter';
}
