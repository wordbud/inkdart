import 'dart:convert';

import 'package:test/test.dart';
import 'package:inkdart/src/compiler/compiler.dart';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

Map<String, dynamic> compileToJson(String inkSource) {
  final compiler = Compiler(inkSource);
  final story = compiler.compile();
  expect(story, isNotNull);
  final jsonStr = story!.toJson();
  return jsonDecode(jsonStr) as Map<String, dynamic>;
}

/// Recursively collects all divert target strings (values of "->", "->t->",
/// "f()" keys) from a decoded JSON structure.
List<String> collectDivertTargets(dynamic json) {
  final targets = <String>[];
  if (json is Map) {
    for (final entry in json.entries) {
      if (entry.key == '->' || entry.key == '->t->' || entry.key == 'f()') {
        if (entry.value is String && (entry.value as String).isNotEmpty) {
          targets.add(entry.value as String);
        }
      } else {
        targets.addAll(collectDivertTargets(entry.value));
      }
    }
  } else if (json is List) {
    for (final item in json) {
      targets.addAll(collectDivertTargets(item));
    }
  }
  return targets;
}

/// Recursively checks whether any object in [json] contains an "#n" key
/// with an empty string value.
bool containsEmptyNameProperty(dynamic json) {
  if (json is Map) {
    if (json.containsKey('#n') && json['#n'] == '') return true;
    for (final value in json.values) {
      if (containsEmptyNameProperty(value)) return true;
    }
  } else if (json is List) {
    for (final item in json) {
      if (containsEmptyNameProperty(item)) return true;
    }
  }
  return false;
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('Compiler JSON output', () {
    group('divert paths use compact representation', () {
      test('sibling knot diverts use relative paths', () {
        // When two knots are siblings, the divert from one to the other
        // should use a relative path (just the knot name) rather than
        // an absolute path (prefixed with root container index).
        final json = compileToJson('''
-> start
=== start
Hello
-> next
=== next
World
-> END
''');

        final targets = collectDivertTargets(json['root']);
        // "start" and "next" are top-level siblings, so diverts between
        // them should be relative (short names like "start", "next")
        // rather than absolute (e.g. "0.start", "0.next" or longer paths).
        for (final target in targets) {
          if (target == 'END' || target == 'Done') continue;
          // Relative paths should not contain dots (which indicate
          // absolute path segments through container hierarchy).
          expect(
            target.contains('.'),
            isFalse,
            reason:
                'Divert target "$target" should be a relative path without dots',
          );
        }
      });

      test('stitch diverts use relative paths when shorter', () {
        final json = compileToJson('''
-> myknot
=== myknot
-> first
= first
Hello
-> second
= second
World
-> END
''');

        final targets = collectDivertTargets(json['root']);
        for (final target in targets) {
          if (target == 'END' || target == 'Done') continue;
          // Within the same knot, stitch diverts should be relative
          // (e.g. "first", "second") not absolute.
          expect(
            target.length,
            lessThan(20),
            reason:
                'Divert target "$target" looks like an absolute path; '
                'expected a compact relative path',
          );
        }
      });

      test('function call paths are compact', () {
        final json = compileToJson('''
=== function add(a, b)
~ return a + b
=== start
The answer is {add(1, 2)}.
-> END
''');

        final targets = collectDivertTargets(json['root']);
        // The function call target for "add" should be compact
        expect(
          targets.any((t) => t == 'add'),
          isTrue,
          reason: 'Function call to "add" should use a relative path',
        );
      });

      test('tunnel divert paths are compact', () {
        final json = compileToJson('''
-> start
=== start
-> tunnel_knot ->
Done.
-> END
=== tunnel_knot
In tunnel.
->->
''');

        final targets = collectDivertTargets(json['root']);
        expect(
          targets.any((t) => t == 'tunnel_knot'),
          isTrue,
          reason: 'Tunnel divert to "tunnel_knot" should use a relative path',
        );
      });
    });

    group('containers with empty names omit #n property', () {
      test('simple story has no empty #n entries', () {
        final json = compileToJson('''
Hello world.
-> END
''');

        expect(
          containsEmptyNameProperty(json),
          isFalse,
          reason: 'No container should have an empty "#n" property',
        );
      });

      test('story with knots has no empty #n entries', () {
        final json = compileToJson('''
-> start
=== start
Hello.
-> middle
=== middle
World.
-> END
''');

        expect(
          containsEmptyNameProperty(json),
          isFalse,
          reason: 'No container should have an empty "#n" property',
        );
      });

      test('story with choices has no empty #n entries', () {
        final json = compileToJson('''
-> start
=== start
What do you do?
* [Go left] You go left. -> END
* [Go right] You go right. -> END
''');

        expect(
          containsEmptyNameProperty(json),
          isFalse,
          reason: 'No container should have an empty "#n" property',
        );
      });

      test('named containers still have #n property', () {
        // Gather points get internal names like "g-0" stored as "#n".
        // Verify our fix didn't break these legitimate "#n" entries.
        final json = compileToJson('''
-> start
=== start
* Choice A
* Choice B
-
Gathered.
-> END
''');

        bool hasNonEmptyName(dynamic node) {
          if (node is Map) {
            if (node.containsKey('#n') && (node['#n'] as String).isNotEmpty) {
              return true;
            }
            return node.values.any((v) => hasNonEmptyName(v));
          } else if (node is List) {
            return node.any((v) => hasNonEmptyName(v));
          }
          return false;
        }

        expect(
          hasNonEmptyName(json['root']),
          isTrue,
          reason:
              'Gather points should still emit "#n" with their name (e.g. "g-0")',
        );
      });

      test('complex story with tunnels and functions has no empty #n', () {
        final json = compileToJson('''
=== function greet(name)
~ return "Hello, " + name
=== start
{greet("World")}
-> passage ->
Done.
-> END
=== passage
In a passage.
->->
''');

        expect(
          containsEmptyNameProperty(json),
          isFalse,
          reason: 'No container should have an empty "#n" property',
        );
      });
    });
  });
}
