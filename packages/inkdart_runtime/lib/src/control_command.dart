import 'object.dart';

class RuntimeControlCommand extends RuntimeObject {
  final RuntimeControlCommandType commandType;

  RuntimeControlCommand([this.commandType = RuntimeControlCommandType.notSet]);

  @override
  RuntimeObject copy() {
    return RuntimeControlCommand(commandType);
  }

  // Static methods for creating control commands
  static RuntimeControlCommand evalStart() =>
      RuntimeControlCommand(RuntimeControlCommandType.evalStart);
  static RuntimeControlCommand evalOutput() =>
      RuntimeControlCommand(RuntimeControlCommandType.evalOutput);
  static RuntimeControlCommand evalEnd() =>
      RuntimeControlCommand(RuntimeControlCommandType.evalEnd);
  static RuntimeControlCommand duplicate() =>
      RuntimeControlCommand(RuntimeControlCommandType.duplicate);
  static RuntimeControlCommand popEvaluatedValue() =>
      RuntimeControlCommand(RuntimeControlCommandType.popEvaluatedValue);
  static RuntimeControlCommand popFunction() =>
      RuntimeControlCommand(RuntimeControlCommandType.popFunction);
  static RuntimeControlCommand popTunnel() =>
      RuntimeControlCommand(RuntimeControlCommandType.popTunnel);
  static RuntimeControlCommand beginString() =>
      RuntimeControlCommand(RuntimeControlCommandType.beginString);
  static RuntimeControlCommand endString() =>
      RuntimeControlCommand(RuntimeControlCommandType.endString);
  static RuntimeControlCommand noOp() =>
      RuntimeControlCommand(RuntimeControlCommandType.noOp);
  static RuntimeControlCommand choiceCount() =>
      RuntimeControlCommand(RuntimeControlCommandType.choiceCount);
  static RuntimeControlCommand turns() =>
      RuntimeControlCommand(RuntimeControlCommandType.turns);
  static RuntimeControlCommand turnsSince() =>
      RuntimeControlCommand(RuntimeControlCommandType.turnsSince);
  static RuntimeControlCommand readCount() =>
      RuntimeControlCommand(RuntimeControlCommandType.readCount);
  static RuntimeControlCommand random() =>
      RuntimeControlCommand(RuntimeControlCommandType.random);
  static RuntimeControlCommand seedRandom() =>
      RuntimeControlCommand(RuntimeControlCommandType.seedRandom);
  static RuntimeControlCommand visitIndex() =>
      RuntimeControlCommand(RuntimeControlCommandType.visitIndex);
  static RuntimeControlCommand sequenceShuffleIndex() =>
      RuntimeControlCommand(RuntimeControlCommandType.sequenceShuffleIndex);
  static RuntimeControlCommand startThread() =>
      RuntimeControlCommand(RuntimeControlCommandType.startThread);
  static RuntimeControlCommand done() =>
      RuntimeControlCommand(RuntimeControlCommandType.done);
  static RuntimeControlCommand end() =>
      RuntimeControlCommand(RuntimeControlCommandType.end);
  static RuntimeControlCommand listFromInt() =>
      RuntimeControlCommand(RuntimeControlCommandType.listFromInt);
  static RuntimeControlCommand listRange() =>
      RuntimeControlCommand(RuntimeControlCommandType.listRange);
  static RuntimeControlCommand listRandom() =>
      RuntimeControlCommand(RuntimeControlCommandType.listRandom);
  static RuntimeControlCommand beginTag() =>
      RuntimeControlCommand(RuntimeControlCommandType.beginTag);
  static RuntimeControlCommand endTag() =>
      RuntimeControlCommand(RuntimeControlCommandType.endTag);

  @override
  String toString() => commandType.toString();
}

enum RuntimeControlCommandType {
  notSet(-1),
  evalStart(0),
  evalOutput(1),
  evalEnd(2),
  duplicate(3),
  popEvaluatedValue(4),
  popFunction(5),
  popTunnel(6),
  beginString(7),
  endString(8),
  noOp(9),
  choiceCount(10),
  turns(11),
  turnsSince(12),
  readCount(13),
  random(14),
  seedRandom(15),
  visitIndex(16),
  sequenceShuffleIndex(17),
  startThread(18),
  done(19),
  end(20),
  listFromInt(21),
  listRange(22),
  listRandom(23),
  beginTag(24),
  endTag(25);

  final int value;
  const RuntimeControlCommandType(this.value);
}
