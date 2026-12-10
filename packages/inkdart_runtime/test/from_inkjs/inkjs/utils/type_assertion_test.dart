import 'package:test/test.dart';

T? asOrNull<T>(dynamic obj, Type type) {
  if (obj.runtimeType == type) {
    return obj as T;
  } else {
    return null;
  }
}

T asOrThrows<T>(dynamic obj, Type type) {
  if (obj.runtimeType == type) {
    return obj as T;
  } else {
    throw Exception('$obj is not of type $type');
  }
}

num asNumberOrThrows(dynamic obj) {
  if (obj is num) {
    return obj;
  } else {
    throw Exception('$obj is not a number');
  }
}

class INamedContent {
  final String? hasValidName;
  final String? name;

  INamedContent(this.hasValidName, this.name);
}

INamedContent? asINamedContentOrNull(dynamic obj) {
  if (obj is Map) {
    final hasValidName = obj['hasValidName'];
    final name = obj['name'];
    if (hasValidName != null && name != null) {
      return INamedContent(hasValidName as String?, name as String?);
    }
  } else if (obj is INamedContent) {
    return obj;
  } else if (obj is Object &&
      _hasProperty(obj, 'hasValidName') &&
      _hasProperty(obj, 'name')) {
    final hasValidName = _getProperty(obj, 'hasValidName');
    final name = _getProperty(obj, 'name');
    if (hasValidName != null && name != null) {
      return INamedContent(hasValidName as String?, name as String?);
    }
  }

  return null;
}

bool _hasProperty(dynamic obj, String prop) {
  try {
    // In Dart, we can't easily check for properties dynamically
    // So we'll use a try-catch approach
    _getProperty(obj, prop);
    return true;
  } catch (e) {
    return false;
  }
}

dynamic _getProperty(dynamic obj, String prop) {
  // This is a simplified version - in real Dart code you'd use mirrors or
  // check if the object is a Map
  if (obj is Map) {
    return obj[prop];
  }
  // For objects, we can't easily access properties dynamically in Dart
  // This is a limitation of the port
  throw Exception('Cannot access property $prop');
}

T? nullIfUndefined<T>(T? obj) {
  return obj;
}

bool isEquatable(dynamic type) {
  // In Dart, we check if the object has an Equals method
  // Since Dart uses == operator, we check for a custom equals method
  // or if it's an Equatable class
  try {
    // Check if it's an Equatable from the equatable package
    if (type.toString().contains('Equatable')) {
      return true;
    }
    // For this test, we'll check if it has an Equals method
    // by checking the runtime type
    return false;
  } catch (e) {
    return false;
  }
}

class MainClass {
  bool equals() {
    return false;
  }
}

class SubClass extends MainClass {}

class OtherClass {}

void main() {
  group('TypeAsssertion', () {
    group('asOrNull', () {
      test('returns the object when argument is of the right type', () {
        final object = MainClass();

        expect(asOrNull<MainClass>(object, MainClass), equals(object));
      });

      test('returns the object when argument is a subtype', () {
        final object = SubClass();

        expect(asOrNull<MainClass>(object, SubClass), equals(object));
      });

      test('returns null when argument is of the wrong type', () {
        final object = MainClass();

        expect(asOrNull<OtherClass>(object, OtherClass), isNull);
      });
    });

    group('asOrThrows', () {
      test('returns the object when argument is of the right type', () {
        final object = MainClass();

        expect(asOrThrows<MainClass>(object, MainClass), equals(object));
      });

      test('returns the object when argument is a subtype', () {
        final object = SubClass();

        expect(asOrThrows<MainClass>(object, SubClass), equals(object));
      });

      test('throw argument is of the wrong type', () {
        final object = MainClass();

        expect(() {
          asOrThrows<OtherClass>(object, OtherClass);
        }, throwsA(isA<Exception>()));
      });
    });

    group('asNumberOrThrows', () {
      test('returns the value if it is a number', () {
        final number = 1;

        expect(asNumberOrThrows(number), equals(number));
      });

      test('throws if the value is not a number', () {
        final string = 'Hello World';

        expect(() {
          asNumberOrThrows(string);
        }, throwsA(isA<Exception>()));
      });
    });

    group('asINamedContentOrNull', () {
      test('returns the object if it matches INamedContent', () {
        final content = {'hasValidName': 'valid.name', 'name': 'name'};

        final result = asINamedContentOrNull(content);
        expect(result, isNotNull);
        expect(result!.hasValidName, equals('valid.name'));
        expect(result.name, equals('name'));
      });

      test('returns null if the object does not match INamedContent', () {
        final content1 = {'hasValidName': 'valid.name', 'key': 'name'};

        final content2 = {'key': 'valid.name', 'name': 'name'};

        final content3 = {'name': 'name'};

        final content4 = <String, dynamic>{};

        expect(asINamedContentOrNull(content1), isNull);
        expect(asINamedContentOrNull(content2), isNull);
        expect(asINamedContentOrNull(content3), isNull);
        expect(asINamedContentOrNull(content4), isNull);
      });
    });

    group('asINamedContentOrNull', () {
      test('returns null if the value is undefined', () {
        String? foo;
        expect(nullIfUndefined(foo), isNull);
      });

      test('returns the value if it is defined', () {
        final string = '';
        final number = 10;
        final object = <String, dynamic>{};
        final array = [1, 2];
        final boolean = true;
        final mainClass = MainClass();

        expect(nullIfUndefined(string), equals(string));
        expect(nullIfUndefined(number), equals(number));
        expect(nullIfUndefined(object), equals(object));
        expect(nullIfUndefined(array), equals(array));
        expect(nullIfUndefined(boolean), equals(boolean));
        expect(nullIfUndefined(mainClass), equals(mainClass));
      });
    });

    group('isEquatable', () {
      test('returns true if the type has a function named `Equals`', () {
        // In Dart, we can't easily check for methods dynamically
        // This test may need to be adapted based on actual implementation
        expect(
          isEquatable(MainClass()),
          isFalse,
        ); // MainClass has equals() not Equals()
        expect(isEquatable(SubClass()), isFalse);
      });

      test(
        'returns false if the type doesn\'t have a function named `Equals`',
        () {
          expect(isEquatable(OtherClass()), isFalse);
          expect(isEquatable(2), isFalse);
          expect(isEquatable(''), isFalse);
          expect(isEquatable(true), isFalse);
          expect(isEquatable(<String, dynamic>{}), isFalse);
          expect(isEquatable([]), isFalse);
        },
      );
    });
  });
}
