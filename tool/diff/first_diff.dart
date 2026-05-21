import 'dart:io';

void main(List<String> args) {
  final name = args[0];
  final expected = File(
    'test/fixtures/canonical_compiler_output/$name.json',
  ).readAsStringSync();
  final actual = File('/tmp/claude/$name.actual.json').readAsStringSync();
  final exp = expected.startsWith('﻿') ? expected.substring(1) : expected;
  final n = exp.length < actual.length ? exp.length : actual.length;
  int i = 0;
  while (i < n && exp.codeUnitAt(i) == actual.codeUnitAt(i)) i++;
  print('=== $name ===');
  print(
    'first diff at byte $i (expected len=${exp.length}, actual len=${actual.length})',
  );
  final ctxBefore = i < 80 ? 0 : i - 80;
  final ctxAfter = i + 200;
  print('--- expected ---');
  print(
    exp.substring(ctxBefore, ctxAfter > exp.length ? exp.length : ctxAfter),
  );
  print('--- actual ---');
  print(
    actual.substring(
      ctxBefore,
      ctxAfter > actual.length ? actual.length : ctxAfter,
    ),
  );
}
