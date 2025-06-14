import 'object.dart';

class ControlCommand extends RuntimeObject {
  final ControlCommandType commandType;

  ControlCommand([this.commandType = ControlCommandType.notSet]);

  @override
  RuntimeObject copy() {
    return ControlCommand(commandType);
  }

  // Static methods for creating control commands
  static ControlCommand evalStart() =>
      ControlCommand(ControlCommandType.evalStart);
  static ControlCommand evalOutput() =>
      ControlCommand(ControlCommandType.evalOutput);
  static ControlCommand evalEnd() => ControlCommand(ControlCommandType.evalEnd);
  static ControlCommand duplicate() =>
      ControlCommand(ControlCommandType.duplicate);
  static ControlCommand popEvaluatedValue() =>
      ControlCommand(ControlCommandType.popEvaluatedValue);
  static ControlCommand popFunction() =>
      ControlCommand(ControlCommandType.popFunction);
  static ControlCommand popTunnel() =>
      ControlCommand(ControlCommandType.popTunnel);
  static ControlCommand beginString() =>
      ControlCommand(ControlCommandType.beginString);
  static ControlCommand endString() =>
      ControlCommand(ControlCommandType.endString);
  static ControlCommand noOp() => ControlCommand(ControlCommandType.noOp);
  static ControlCommand choiceCount() =>
      ControlCommand(ControlCommandType.choiceCount);
  static ControlCommand turns() => ControlCommand(ControlCommandType.turns);
  static ControlCommand turnsSince() =>
      ControlCommand(ControlCommandType.turnsSince);
  static ControlCommand readCount() =>
      ControlCommand(ControlCommandType.readCount);
  static ControlCommand random() => ControlCommand(ControlCommandType.random);
  static ControlCommand seedRandom() =>
      ControlCommand(ControlCommandType.seedRandom);
  static ControlCommand visitIndex() =>
      ControlCommand(ControlCommandType.visitIndex);
  static ControlCommand sequenceShuffleIndex() =>
      ControlCommand(ControlCommandType.sequenceShuffleIndex);
  static ControlCommand startThread() =>
      ControlCommand(ControlCommandType.startThread);
  static ControlCommand done() => ControlCommand(ControlCommandType.done);
  static ControlCommand end() => ControlCommand(ControlCommandType.end);
  static ControlCommand listFromInt() =>
      ControlCommand(ControlCommandType.listFromInt);
  static ControlCommand listRange() =>
      ControlCommand(ControlCommandType.listRange);
  static ControlCommand listRandom() =>
      ControlCommand(ControlCommandType.listRandom);
  static ControlCommand beginTag() =>
      ControlCommand(ControlCommandType.beginTag);
  static ControlCommand endTag() => ControlCommand(ControlCommandType.endTag);

  @override
  String toString() => commandType.toString();
}

enum ControlCommandType {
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
  const ControlCommandType(this.value);
}
