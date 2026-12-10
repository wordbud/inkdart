import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:test/test.dart';

import 'package:inkdart_compiler/src/compiler.dart';
import 'package:inkdart_compiler/src/compiler_options.dart';

/// Verifies that the inkdart compiler produces JSON byte-identical to the
/// reference compiler's output for a small corpus of canonical .ink stories.
///
/// The .ink/.json fixture pairs in
/// test/fixtures/canonical_compiler_output/ were compiled with Inkle's
/// reference inklecate. Any difference in compiled output indicates a bug
/// in our compiler.
void main() {
  final fixturesDir = path.join(
    Directory.current.path,
    'test',
    'fixtures',
    'canonical_compiler_output',
  );

  group('Canonical compiler output exact-match', () {
    for (final name in const [
      'crime_scene',
      'pontoon_game',
      'swindlestones',
      'the_intercept',
    ]) {
      test('$name.ink compiles to byte-identical JSON', () {
        final inkSource = File(
          path.join(fixturesDir, '$name.ink'),
        ).readAsStringSync();

        var expectedJson = File(
          path.join(fixturesDir, '$name.json'),
        ).readAsStringSync();
        // Strip BOM if present
        if (expectedJson.startsWith('﻿')) {
          expectedJson = expectedJson.substring(1);
        }

        // The reference .json fixtures were produced by inklecate with
        // `--countAllVisits` enabled, so we match that here. Without it,
        // visit-count flags (`#f`) on gathers and functions are omitted
        // and the output won't byte-match the reference even though it's
        // semantically equivalent.
        final compiler = Compiler(
          inkSource,
          CompilerOptions(countAllVisits: true),
        );
        final story = compiler.compile();

        expect(
          compiler.errors,
          isEmpty,
          reason: 'Compiler errors for $name.ink: ${compiler.errors}',
        );
        expect(story, isNotNull);

        final actualJson = story!.toJson();

        expect(
          actualJson,
          equals(expectedJson),
          reason:
              'Compiled JSON for $name.ink does not match reference output. '
              'A diff indicates a bug in the inkdart compiler.',
        );
      });
    }
  });
}
