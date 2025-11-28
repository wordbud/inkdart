import 'dart:core';

import 'call_stack.dart';
import 'control_command.dart';

/// Simple ink profiler that logs every instruction in the story and counts
/// frequency and timing.
///
/// To use:
///
///   var profiler = story.startProfiling();
///
///   (play your story for a bit)
///
///   var reportStr = profiler.report();
///
///   story.endProfiling();
class RuntimeProfiler {
  static final double _millisecsPerTick = 1000.0 / Stopwatch().frequency;

  //----------------------------
  // INSTANCE VARIABLES

  final _continueWatch = Stopwatch();
  final _stepWatch = Stopwatch();
  final _snapWatch = Stopwatch();

  double _continueTotal = 0;
  double _snapTotal = 0;
  double _stepTotal = 0;

  List<String>? _currStepStack;
  _RuntimeStepDetails? _currStepDetails;
  late RuntimeProfileNode _rootNode;
  int _numContinues = 0;

  final List<_RuntimeStepDetails> _stepDetails = [];

  //----------------------------
  // GETTERS & SETTERS

  /// The root node in the hierarchical tree of recorded ink timings.
  RuntimeProfileNode get rootNode => _rootNode;

  //----------------------------
  // CONSTRUCTORS

  RuntimeProfiler() {
    _rootNode = RuntimeProfileNode();
  }

  //----------------------------
  // PUBLIC METHODS

  /// Generate a printable report based on the data recording during profiling.
  String report() {
    final sb = StringBuffer();
    sb.writeln('$_numContinues CONTINUES / LINES:');
    sb.writeln('TOTAL TIME: ${formatMillisecs(_continueTotal)}');
    sb.writeln('SNAPSHOTTING: ${formatMillisecs(_snapTotal)}');
    sb.writeln(
      'OTHER: ${formatMillisecs(_continueTotal - (_stepTotal + _snapTotal))}',
    );
    sb.write(_rootNode.toString());
    return sb.toString();
  }

  void preContinue() {
    _continueWatch.reset();
    _continueWatch.start();
  }

  void postContinue() {
    _continueWatch.stop();
    _continueTotal += _millisecs(_continueWatch);
    _numContinues++;
  }

  void preStep() {
    _currStepStack = null;
    _stepWatch.reset();
    _stepWatch.start();
  }

  void step(RuntimeCallStack callstack) {
    _stepWatch.stop();

    final stack = List<String>.filled(callstack.elements.length, '');
    for (var i = 0; i < stack.length; i++) {
      String stackElementName = '';
      if (!callstack.elements[i].currentPointer.isNull) {
        final objPath = callstack.elements[i].currentPointer.path!;

        for (var c = 0; c < objPath.length; c++) {
          final comp = objPath.getComponent(c);
          if (!comp.isIndex) {
            stackElementName = comp.name ?? 'null';
            break;
          }
        }
      }
      stack[i] = stackElementName;
    }

    _currStepStack = stack;

    final currObj = callstack.currentElement.currentPointer.resolve();

    String stepType;
    if (currObj is RuntimeControlCommand) {
      stepType = '${currObj.commandType} CC';
    } else {
      stepType = currObj.runtimeType.toString();
    }

    _currStepDetails = _RuntimeStepDetails(type: stepType, obj: currObj!);

    _stepWatch.start();
  }

  void postStep() {
    _stepWatch.stop();

    final duration = _millisecs(_stepWatch);
    _stepTotal += duration;

    _rootNode.addSample(_currStepStack!, duration);

    _currStepDetails!.time = duration;
    _stepDetails.add(_currStepDetails!);
  }

  /// Generate a printable report specifying the average and maximum times spent
  /// stepping over different internal ink instruction types.
  /// This report type is primarily used to profile the ink engine itself rather
  /// than your own specific ink.
  String stepLengthReport() {
    final sb = StringBuffer();

    sb.writeln('TOTAL: ${_rootNode.totalMillisecs}ms');

    final averageStepTimes =
        _stepDetails
            ._groupBy((s) => s.type)
            .entries
            .map((e) => MapEntry(e.key, e.value.map((d) => d.time)._average))
            .toList()
          ..sort((a, b) => b.value.compareTo(a.value));

    sb.writeln(
      'AVERAGE STEP TIMES: ${averageStepTimes.map((e) => '${e.key}: ${e.value}ms').join(', ')}',
    );

    final accumStepTimes =
        _stepDetails
            ._groupBy((s) => s.type)
            .entries
            .map(
              (e) => MapEntry(
                '${e.key} (x${e.value.length})',
                e.value.map((d) => d.time)._sum,
              ),
            )
            .toList()
          ..sort((a, b) => b.value.compareTo(a.value));

    sb.writeln(
      'ACCUMULATED STEP TIMES: ${accumStepTimes.map((e) => '${e.key}: ${e.value}').join(', ')}',
    );

    return sb.toString();
  }

  /// Create a large log of all the internal instructions that were evaluated
  /// while profiling was active. Log is in a tab-separated format, for easy
  /// loading into a spreadsheet application.
  String megalog() {
    final sb = StringBuffer();

    sb.writeln('Step type\tDescription\tPath\tTime');

    for (final step in _stepDetails) {
      sb.writeln(
        '${step.type}\t${step.obj}\t${(step.obj as dynamic).path}\t${step.time.toStringAsFixed(8)}',
      );
    }

    return sb.toString();
  }

  void preSnapshot() {
    _snapWatch.reset();
    _snapWatch.start();
  }

  void postSnapshot() {
    _snapWatch.stop();
    _snapTotal += _millisecs(_snapWatch);
  }

  //----------------------------
  // STATIC METHODS

  static String formatMillisecs(double num) {
    if (num > 5000) {
      return '${(num / 1000.0).toStringAsFixed(1)} secs';
    } else if (num > 1000) {
      return '${(num / 1000.0).toStringAsFixed(2)} secs';
    } else if (num > 100) {
      return '${num.toStringAsFixed(0)} ms';
    } else if (num > 1) {
      return '${num.toStringAsFixed(1)} ms';
    } else if (num > 0.01) {
      return '${num.toStringAsFixed(3)} ms';
    } else {
      return '${num.toStringAsFixed(0)} ms';
    }
  }

  //----------------------------
  // PRIVATE METHODS

  double _millisecs(Stopwatch watch) {
    final ticks = watch.elapsedTicks;
    return ticks * _millisecsPerTick;
  }
}

/// Node used in the hierarchical tree of timings used by the Profiler.
/// Each node corresponds to a single line viewable in a UI-based
/// representation.
class RuntimeProfileNode {
  //----------------------------
  // INSTANCE VARIABLES

  Map<String, RuntimeProfileNode>? _nodes;
  double _selfMillisecs = 0;
  double _totalMillisecs = 0;
  int _selfSampleCount = 0;
  int _totalSampleCount = 0;

  //----------------------------
  // GETTERS & SETTERS

  /// The key for the node corresponds to the printable name of the
  /// callstack element.
  final String? key;

  /// Whether this node contains any sub-nodes - i.e. does it call anything else
  /// that has been recorded?
  bool get hasChildren => _nodes != null && _nodes!.isNotEmpty;

  /// Total number of milliseconds this node has been active for.
  int get totalMillisecs => _totalMillisecs.toInt();

  /// Returns a sorted list of the nodes in descending order of
  /// how long they took to run.
  List<MapEntry<String, RuntimeProfileNode>> get descendingOrderedNodes {
    if (_nodes == null) return [];
    return _nodes!.entries.toList()..sort(
      (a, b) => b.value._totalMillisecs.compareTo(a.value._totalMillisecs),
    );
  }

  /// Generates a string giving timing information for this single node,
  /// including total milliseconds spent on the piece of ink, the time spent
  /// within itself (v.s. spent in children), as well as the number of samples
  /// (instruction steps) recorded for both too.
  String get ownReport {
    final sb = StringBuffer();
    sb.write('total ');
    sb.write(RuntimeProfiler.formatMillisecs(_totalMillisecs));
    sb.write(', self ');
    sb.write(RuntimeProfiler.formatMillisecs(_selfMillisecs));
    sb.write(' (');
    sb.write(_selfSampleCount);
    sb.write(' self samples, ');
    sb.write(_totalSampleCount);
    sb.write(' total)');
    return sb.toString();
  }

  //----------------------------
  // CONSTRUCTORS

  RuntimeProfileNode([this.key]);

  //----------------------------
  // PUBLIC METHODS

  void addSample(List<String> stack, double duration) {
    _addSample(stack, -1, duration);
  }

  /// String is a report of the sub-tree from this node, but without any of the
  /// header information that's prepended by the Profiler in its report()
  /// method.
  @override
  String toString() {
    final sb = StringBuffer();
    _printHierarchy(sb, 0);
    return sb.toString();
  }

  //----------------------------
  // PRIVATE METHODS

  void _addSample(List<String> stack, int stackIdx, double duration) {
    _totalSampleCount++;
    _totalMillisecs += duration;

    if (stackIdx == stack.length - 1) {
      _selfSampleCount++;
      _selfMillisecs += duration;
    }

    if (stackIdx + 1 < stack.length) {
      _addSampleToNode(stack, stackIdx + 1, duration);
    }
  }

  void _addSampleToNode(List<String> stack, int stackIdx, double duration) {
    final nodeKey = stack[stackIdx];
    _nodes ??= {};

    var node = _nodes![nodeKey];
    if (node == null) {
      node = RuntimeProfileNode(nodeKey);
      _nodes![nodeKey] = node;
    }

    node._addSample(stack, stackIdx, duration);
  }

  void _printHierarchy(StringBuffer sb, int indent) {
    _pad(sb, indent);

    sb.write(key);
    sb.write(': ');
    sb.writeln(ownReport);

    if (_nodes == null) return;

    for (final keyNode in descendingOrderedNodes) {
      keyNode.value._printHierarchy(sb, indent + 1);
    }
  }

  void _pad(StringBuffer sb, int spaces) {
    for (var i = 0; i < spaces; i++) {
      sb.write('   ');
    }
  }
}

// ============ASSOCIATED DEFINITIONS============

class _RuntimeStepDetails {
  final String type;
  final Object obj;
  double time = 0;

  _RuntimeStepDetails({required this.type, required this.obj});
}

extension on List<_RuntimeStepDetails> {
  Map<String, List<_RuntimeStepDetails>> _groupBy(
    String Function(_RuntimeStepDetails) keySelector,
  ) {
    final result = <String, List<_RuntimeStepDetails>>{};
    for (final item in this) {
      final key = keySelector(item);
      result.putIfAbsent(key, () => []).add(item);
    }
    return result;
  }
}

extension on Iterable<double> {
  double get _average => isEmpty ? 0 : _sum / length;
  double get _sum => fold(0, (a, b) => a + b);
}
