import 'object.dart';

class ControlCommand extends Object {
  final CommandType commandType;

  ControlCommand(this.commandType);

  // Default constructor for serialization
  ControlCommand.notSet() : this(CommandType.notSet);

  @override
  Object copy() {
    return ControlCommand(commandType);
  }

  // Factory methods for creating control commands
  static ControlCommand evalStart() => ControlCommand(CommandType.evalStart);
  static ControlCommand evalOutput() => ControlCommand(CommandType.evalOutput);
  static ControlCommand evalEnd() => ControlCommand(CommandType.evalEnd);
  static ControlCommand duplicate() => ControlCommand(CommandType.duplicate);
  static ControlCommand popEvaluatedValue() =>
      ControlCommand(CommandType.popEvaluatedValue);
  static ControlCommand popFunction() =>
      ControlCommand(CommandType.popFunction);
  static ControlCommand popTunnel() => ControlCommand(CommandType.popTunnel);
  static ControlCommand beginString() =>
      ControlCommand(CommandType.beginString);
  static ControlCommand endString() => ControlCommand(CommandType.endString);
  static ControlCommand noOp() => ControlCommand(CommandType.noOp);
  static ControlCommand choiceCount() =>
      ControlCommand(CommandType.choiceCount);
  static ControlCommand turns() => ControlCommand(CommandType.turns);
  static ControlCommand turnsSince() => ControlCommand(CommandType.turnsSince);
  static ControlCommand readCount() => ControlCommand(CommandType.readCount);
  static ControlCommand random() => ControlCommand(CommandType.random);
  static ControlCommand seedRandom() => ControlCommand(CommandType.seedRandom);
  static ControlCommand visitIndex() => ControlCommand(CommandType.visitIndex);
  static ControlCommand sequenceShuffleIndex() =>
      ControlCommand(CommandType.sequenceShuffleIndex);
  static ControlCommand startThread() =>
      ControlCommand(CommandType.startThread);
  static ControlCommand done() => ControlCommand(CommandType.done);
  static ControlCommand end() => ControlCommand(CommandType.end);
  static ControlCommand listFromInt() =>
      ControlCommand(CommandType.listFromInt);
  static ControlCommand listRange() => ControlCommand(CommandType.listRange);
  static ControlCommand listRandom() => ControlCommand(CommandType.listRandom);
  static ControlCommand beginTag() => ControlCommand(CommandType.beginTag);
  static ControlCommand endTag() => ControlCommand(CommandType.endTag);

  @override
  String toString() => commandType.toString();
}

enum CommandType {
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
  const CommandType(this.value);
}
