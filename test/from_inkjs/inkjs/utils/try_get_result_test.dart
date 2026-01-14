import 'package:test/test.dart';

class TryGetResult<T> {
  final T result;
  final bool exists;

  TryGetResult(this.result, this.exists);
}

TryGetResult<V> tryGetValueFromMap<K, V>(
  Map<K, V>? map,
  K key,
  V defaultValue,
) {
  if (map == null) {
    return TryGetResult(defaultValue, false);
  }

  if (map.containsKey(key)) {
    return TryGetResult(map[key] as V, true);
  } else {
    return TryGetResult(defaultValue, false);
  }
}

TryGetResult<int> tryParseInt(dynamic value, [int defaultValue = 0]) {
  if (value is int) {
    return TryGetResult(value, true);
  } else if (value is double) {
    return TryGetResult(value.toInt(), true);
  } else if (value is String) {
    // JavaScript's parseInt stops at first non-numeric character
    // So '3e+3' becomes 3, not 3000
    // We need to parse manually to match this behavior
    int? val;
    if (value.isEmpty) {
      val = null;
    } else {
      // Parse just the numeric prefix (like parseInt does)
      // This stops at first non-numeric character (including 'e', '.', etc.)
      final buffer = StringBuffer();
      for (int i = 0; i < value.length; i++) {
        final char = value[i];
        if (char == '-' && buffer.isEmpty) {
          buffer.write(char);
        } else if (char.codeUnitAt(0) >= 48 && char.codeUnitAt(0) <= 57) {
          buffer.write(char);
        } else {
          break;
        }
      }
      if (buffer.isNotEmpty) {
        val = int.tryParse(buffer.toString());
      }
    }
    if (val != null) {
      return TryGetResult(val, true);
    } else {
      return TryGetResult(defaultValue, false);
    }
  } else {
    return TryGetResult(defaultValue, false);
  }
}

TryGetResult<double> tryParseFloat(dynamic value, [double defaultValue = 0.0]) {
  if (value is double) {
    return TryGetResult(value, true);
  } else if (value is int) {
    return TryGetResult(value.toDouble(), true);
  } else if (value is String) {
    final val = double.tryParse(value);
    if (val != null) {
      return TryGetResult(val, true);
    } else {
      return TryGetResult(defaultValue, false);
    }
  } else {
    return TryGetResult(defaultValue, false);
  }
}

void main() {
  group('TryGetResult', () {
    group('tryGetValueFromMap', () {
      test('returns an empty result if the map is null', () {
        final attempt = tryGetValueFromMap<String, String?>(null, 'key', null);

        expect(attempt.result, isNull);
        expect(attempt.exists, isFalse);
      });

      test('returns an empty result if the value is not in the map', () {
        final map = <String, String>{};
        map['otherKey'] = 'value';

        final attempt = tryGetValueFromMap(map, 'key', '');

        expect(attempt.result, equals(''));
        expect(attempt.exists, isFalse);
      });

      test('returns a result if the value is in the map', () {
        final map = <String, String>{};
        map['key'] = 'value';

        final attempt = tryGetValueFromMap(map, 'key', '');

        expect(attempt.result, equals('value'));
        expect(attempt.exists, isTrue);
      });

      test('returns a result if the falsy value is in the map', () {
        final map = <String, int>{};
        map['key'] = 0;

        final attempt = tryGetValueFromMap(map, 'key', -1);

        expect(attempt.result, equals(0));
        expect(attempt.exists, isTrue);
      });
    });

    group('tryParseFloat', () {
      test('returns an empty result if the value is not a number', () {
        var attempt = tryParseFloat('', 0);
        expect(attempt.result, equals(0));
        expect(attempt.exists, isFalse);

        attempt = tryParseFloat('abc', 0);
        expect(attempt.result, equals(0));
        expect(attempt.exists, isFalse);

        attempt = tryParseFloat(<String, dynamic>{}, 0);
        expect(attempt.result, equals(0));
        expect(attempt.exists, isFalse);

        attempt = tryParseFloat(false, 0);
        expect(attempt.result, equals(0));
        expect(attempt.exists, isFalse);
      });

      test(
        'returns a valid result if the value can be converted to a float',
        () {
          var attempt = tryParseFloat('3', 0);
          expect(attempt.result, equals(3));
          expect(attempt.exists, isTrue);

          attempt = tryParseFloat('0003.756', 0);
          expect(attempt.result, equals(3.756));
          expect(attempt.exists, isTrue);

          attempt = tryParseFloat('3e+3', 0);
          expect(attempt.result, equals(3000));
          expect(attempt.exists, isTrue);

          attempt = tryParseFloat(4, 0);
          expect(attempt.result, equals(4));
          expect(attempt.exists, isTrue);
        },
      );
    });

    group('tryParseInt', () {
      test('returns an empty result if the value is not a number', () {
        var attempt = tryParseInt('', 0);
        expect(attempt.result, equals(0));
        expect(attempt.exists, isFalse);

        attempt = tryParseInt('abc', 0);
        expect(attempt.result, equals(0));
        expect(attempt.exists, isFalse);

        attempt = tryParseInt(<String, dynamic>{}, 0);
        expect(attempt.result, equals(0));
        expect(attempt.exists, isFalse);

        attempt = tryParseInt(false, 0);
        expect(attempt.result, equals(0));
        expect(attempt.exists, isFalse);
      });

      test(
        'returns a valid result if the value can be converted to an integer',
        () {
          var attempt = tryParseInt('3', 0);
          expect(attempt.result, equals(3));
          expect(attempt.exists, isTrue);

          attempt = tryParseInt('0003.756', 0);
          expect(attempt.result, equals(3));
          expect(attempt.exists, isTrue);

          attempt = tryParseInt('3e+3', 0);
          expect(attempt.result, equals(3));
          expect(attempt.exists, isTrue);

          attempt = tryParseInt(4.5, 0);
          expect(attempt.result, equals(4));
          expect(attempt.exists, isTrue);
        },
      );
    });
  });
}
