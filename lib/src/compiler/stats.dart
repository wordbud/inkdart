import 'parser/parsed_hierarchy/choice.dart';
import 'parser/parsed_hierarchy/divert/divert.dart';
import 'parser/parsed_hierarchy/gather/gather.dart';
import 'parser/parsed_hierarchy/knot.dart';
import 'parser/parsed_hierarchy/stitch.dart';
import 'parser/parsed_hierarchy/story.dart';
import 'parser/parsed_hierarchy/text.dart';

class Stats {
  final int words;
  final int knots;
  final int stitches;
  final int functions;
  final int choices;
  final int gathers;
  final int diverts;

  Stats({
    required this.words,
    required this.knots,
    required this.stitches,
    required this.functions,
    required this.choices,
    required this.gathers,
    required this.diverts,
  });
}

Stats generateStoryStats(Story story) {
  final allText = story.findAll<Text>(Text);
  var words = 0;
  for (final text in allText) {
    var wordsInThisStr = 0;
    var wasWhiteSpace = true;
    for (final c in text.text.split('')) {
      if (c == " " || c == "\t" || c == "\n" || c == "\r") {
        wasWhiteSpace = true;
      } else if (wasWhiteSpace) {
        wordsInThisStr++;
        wasWhiteSpace = false;
      }
    }

    words += wordsInThisStr;
  }

  final knots = story.findAll<Knot>(Knot);
  final stitches = story.findAll<Stitch>(Stitch);
  final choices = story.findAll<Choice>(Choice);
  final gathers = story.findAll<Gather>(Gather, (g) => g.debugMetadata != null);
  final diverts = story.findAll<Divert>(Divert);

  return Stats(
    words: words,
    knots: knots.length,
    functions: knots.where((k) => k.isFunction).length,
    stitches: stitches.length,
    gathers: gathers.length,
    diverts: diverts.length - 1,
    choices: choices.length,
  );
}

