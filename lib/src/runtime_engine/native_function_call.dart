import 'dart:math' as math;
import 'package:inkdart/src/runtime_engine/object.dart';
import 'package:inkdart/src/runtime_engine/value.dart';
import 'package:inkdart/src/runtime_engine/list_value.dart';
import 'package:inkdart/src/runtime_engine/path.dart';
import 'package:inkdart/src/runtime_engine/story_exception.dart';
import 'package:inkdart/src/runtime_engine/value_type.dart';
import 'package:inkdart/src/runtime_engine/ink_list.dart';
import 'package:inkdart/src/runtime_engine/list_definition.dart';

class NativeFunctionCall extends Object {
  static const String add = '+';
  static const String subtract = '-';
  static const String divide = '/';
  static const String multiply = '*';
  static const String mod = '%';
  static const String negate = '_'; // distinguish from "-" for subtraction

  static const String equal = '==';
  static const String greater = '>';
  static const String less = '<';
  static const String greaterThanOrEquals = '>=';
  static const String lessThanOrEquals = '<=';
  static const String notEquals = '!=';
  static const String not = '!';

  static const String and = '&&';
  static const String or = '||';

  static const String min = 'MIN';
  static const String max = 'MAX';

  static const String pow = 'POW';
  static const String floor = 'FLOOR';
  static const String ceiling = 'CEILING';
  static const String int_ = 'INT';
  static const String float = 'FLOAT';

  static const String has = '?';
  static const String hasnt = '!?';
  static const String intersect = '^';

  static const String listMin = 'LIST_MIN';
  static const String listMax = 'LIST_MAX';
  static const String all = 'LIST_ALL';
  static const String count = 'LIST_COUNT';
  static const String valueOfList = 'LIST_VALUE';
  static const String invert = 'LIST_INVERT';

  static NativeFunctionCall callWithName(String functionName) {
    return NativeFunctionCall(functionName);
  }

  static bool callExistsWithName(String functionName) {
    _generateNativeFunctionsIfNecessary();
    return _nativeFunctions!.containsKey(functionName);
  }

  String _name;
  String get name => _name;
  set name(String value) {
    _name = value;
    if (!_isPrototype) {
      _prototype = _nativeFunctions![_name];
    }
  }

  int _numberOfParameters;
  int get numberOfParameters {
    if (_prototype != null) {
      return _prototype!.numberOfParameters;
    } else {
      return _numberOfParameters;
    }
  }

  set numberOfParameters(int value) {
    _numberOfParameters = value;
  }

  Object call(List<Object> parameters) {
    if (_prototype != null) {
      return _prototype!.call(parameters);
    }

    if (numberOfParameters != parameters.length) {
      throw Exception('Unexpected number of parameters');
    }

    bool hasList = false;
    for (var p in parameters) {
      if (p is Void) {
        throw StoryException(
          'Attempting to perform $name on a void value. Did you forget to \'return\' a value from a function you called here?',
        );
      }
      if (p is ListValue) {
        hasList = true;
      }
    }

    // Binary operations on lists are treated outside of the standard coercion rules
    if (parameters.length == 2 && hasList) {
      return _callBinaryListOperation(parameters);
    }

    var coercedParams = _coerceValuesToSingleType(parameters);
    ValueType coercedType = coercedParams[0].valueType;

    if (coercedType == ValueType.int_) {
      return _call<int>(coercedParams);
    } else if (coercedType == ValueType.float) {
      return _call<double>(coercedParams);
    } else if (coercedType == ValueType.string) {
      return _call<String>(coercedParams);
    } else if (coercedType == ValueType.divertTarget) {
      return _call<Path>(coercedParams);
    } else if (coercedType == ValueType.list) {
      return _call<InkList>(coercedParams);
    }

    return null;
  }

  Value _call<T>(List<Value> parametersOfSingleType) {
    Value param1 = parametersOfSingleType[0];
    ValueType valType = param1.valueType;

    var val1 = param1 as Value<T>;

    int paramCount = parametersOfSingleType.length;

    if (paramCount == 2 || paramCount == 1) {
      var opForTypeObj = _operationFuncs![valType];
      if (opForTypeObj == null) {
        throw StoryException('Cannot perform operation \'$name\' on $valType');
      }

      // Binary
      if (paramCount == 2) {
        Value param2 = parametersOfSingleType[1];
        var val2 = param2 as Value<T>;
        var opForType = opForTypeObj as BinaryOp<T>;
        var resultVal = opForType(val1.value, val2.value);
        return Value.create(resultVal);
      }
      // Unary
      else {
        var opForType = opForTypeObj as UnaryOp<T>;
        var resultVal = opForType(val1.value);
        return Value.create(resultVal);
      }
    } else {
      throw Exception(
        'Unexpected number of parameters to NativeFunctionCall: ${parametersOfSingleType.length}',
      );
    }
  }

  Value _callBinaryListOperation(List<Object> parameters) {
    // List-Int addition/subtraction returns a List (e.g. "alpha" + 1 = "beta")
    if ((name == add || name == subtract) &&
        parameters[0] is ListValue &&
        parameters[1] is IntValue) {
      return _callListIncrementOperation(parameters);
    }

    var v1 = parameters[0] as Value;
    var v2 = parameters[1] as Value;

    // And/or with any other type requires coercion to bool (int)
    if ((name == and || name == or) &&
        (v1.valueType != ValueType.list || v2.valueType != ValueType.list)) {
      var op = _operationFuncs![ValueType.int_] as BinaryOp<int>;
      var result = op(v1.isTruthy ? 1 : 0, v2.isTruthy ? 1 : 0) as bool;
      return BoolValue(result);
    }

    // Normal (list • list) operation
    if (v1.valueType == ValueType.list && v2.valueType == ValueType.list) {
      return _call<InkList>([v1, v2]);
    }

    throw StoryException(
      'Can not call use \'$name\' operation on ${v1.valueType} and ${v2.valueType}',
    );
  }

  Value _callListIncrementOperation(List<Object> listIntParams) {
    var listVal = listIntParams[0] as ListValue;
    var intVal = listIntParams[1] as IntValue;

    var resultRawList = InkList();

    for (var entry in listVal.value._items.entries) {
      var listItem = entry.key;
      var listItemValue = entry.value;

      // Find + or - operation
      var intOp = _operationFuncs![ValueType.int_] as BinaryOp<int>;

      // Return value unknown until it's evaluated
      int targetInt = intOp(listItemValue, intVal.value) as int;

      // Find this item's origin (linear search should be ok, should be short haha)
      ListDefinition? itemOrigin;
      for (var origin in listVal.value.origins) {
        if (origin.name == listItem.originName) {
          itemOrigin = origin;
          break;
        }
      }
      if (itemOrigin != null) {
        var incrementedItem = itemOrigin.tryGetItemWithValue(targetInt);
        if (incrementedItem != null) {
          resultRawList.add(incrementedItem, targetInt);
        }
      }
    }

    return ListValue(resultRawList);
  }

  List<Value> _coerceValuesToSingleType(List<Object> parametersIn) {
    ValueType valType = ValueType.int_;

    ListValue? specialCaseList;

    // Find out what the output type is
    // "higher level" types infect both so that binary operations
    // use the same type on both sides. e.g. binary operation of
    // int and float causes the int to be casted to a float.
    for (var obj in parametersIn) {
      var val = obj as Value;
      if (val.valueType.index > valType.index) {
        valType = val.valueType;
      }

      if (val.valueType == ValueType.list) {
        specialCaseList = val as ListValue;
      }
    }

    // Coerce to this chosen type
    var parametersOut = <Value>[];

    // Special case: Coercing to Ints to Lists
    // We have to do it early when we have both parameters
    // to hand - so that we can make use of the List's origin
    if (valType == ValueType.list) {
      for (Value val in parametersIn) {
        if (val.valueType == ValueType.list) {
          parametersOut.add(val);
        } else if (val.valueType == ValueType.int_) {
          int intVal = val.valueObject as int;
          var list = specialCaseList!.value.originOfMaxItem;

          var item = list.tryGetItemWithValue(intVal);
          if (item != null) {
            var castedValue = ListValue(item, intVal);
            parametersOut.add(castedValue);
          } else {
            throw StoryException(
              'Could not find List item with the value $intVal in ${list.name}',
            );
          }
        } else {
          throw StoryException(
            'Cannot mix Lists and ${val.valueType} values in this operation',
          );
        }
      }
    }
    // Normal Coercing (with standard casting)
    else {
      for (Value val in parametersIn) {
        var castedValue = val.cast(valType);
        parametersOut.add(castedValue);
      }
    }

    return parametersOut;
  }

  NativeFunctionCall(this._name) {
    _generateNativeFunctionsIfNecessary();
  }

  // Require default constructor for serialization
  NativeFunctionCall.empty() {
    _generateNativeFunctionsIfNecessary();
  }

  // Only called internally to generate prototypes
  NativeFunctionCall._prototype(this._name, this._numberOfParameters) {
    _isPrototype = true;
  }

  // For defining operations that do nothing to the specific type
  // (but are still supported), such as floor/ceil on int and float
  // cast on float.
  static T identity<T>(T t) => t;

  static void _generateNativeFunctionsIfNecessary() {
    if (_nativeFunctions == null) {
      _nativeFunctions = <String, NativeFunctionCall>{};

      // Why no bool operations?
      // Before evaluation, all bools are coerced to ints in
      // CoerceValuesToSingleType (see default value for valType at top).
      // So, no operations are ever directly done in bools themselves.
      // This also means that 1 == true works, since true is always converted
      // to 1 first.
      // However, many operations return a "native" bool (equals, etc).

      // Int operations
      _addIntBinaryOp(add, (x, y) => x + y);
      _addIntBinaryOp(subtract, (x, y) => x - y);
      _addIntBinaryOp(multiply, (x, y) => x * y);
      _addIntBinaryOp(divide, (x, y) => x ~/ y);
      _addIntBinaryOp(mod, (x, y) => x % y);
      _addIntUnaryOp(negate, (x) => -x);

      _addIntBinaryOp(equal, (x, y) => x == y);
      _addIntBinaryOp(greater, (x, y) => x > y);
      _addIntBinaryOp(less, (x, y) => x < y);
      _addIntBinaryOp(greaterThanOrEquals, (x, y) => x >= y);
      _addIntBinaryOp(lessThanOrEquals, (x, y) => x <= y);
      _addIntBinaryOp(notEquals, (x, y) => x != y);
      _addIntUnaryOp(not, (x) => x == 0);

      _addIntBinaryOp(and, (x, y) => x != 0 && y != 0);
      _addIntBinaryOp(or, (x, y) => x != 0 || y != 0);

      _addIntBinaryOp(max, (x, y) => math.max(x, y));
      _addIntBinaryOp(min, (x, y) => math.min(x, y));

      // Have to cast to float since you could do POW(2, -1)
      _addIntBinaryOp(pow, (x, y) => math.pow(x, y).toDouble());
      _addIntUnaryOp(floor, (x) => x);
      _addIntUnaryOp(ceiling, (x) => x);
      _addIntUnaryOp(int_, (x) => x);
      _addIntUnaryOp(float, (x) => x.toDouble());

      // Float operations
      _addFloatBinaryOp(add, (x, y) => x + y);
      _addFloatBinaryOp(subtract, (x, y) => x - y);
      _addFloatBinaryOp(multiply, (x, y) => x * y);
      _addFloatBinaryOp(divide, (x, y) => x / y);
      _addFloatBinaryOp(mod, (x, y) => x % y);
      _addFloatUnaryOp(negate, (x) => -x);

      _addFloatBinaryOp(equal, (x, y) => x == y);
      _addFloatBinaryOp(greater, (x, y) => x > y);
      _addFloatBinaryOp(less, (x, y) => x < y);
      _addFloatBinaryOp(greaterThanOrEquals, (x, y) => x >= y);
      _addFloatBinaryOp(lessThanOrEquals, (x, y) => x <= y);
      _addFloatBinaryOp(notEquals, (x, y) => x != y);
      _addFloatUnaryOp(not, (x) => x == 0.0);

      _addFloatBinaryOp(and, (x, y) => x != 0.0 && y != 0.0);
      _addFloatBinaryOp(or, (x, y) => x != 0.0 || y != 0.0);

      _addFloatBinaryOp(max, (x, y) => math.max(x, y));
      _addFloatBinaryOp(min, (x, y) => math.min(x, y));

      _addFloatBinaryOp(pow, (x, y) => math.pow(x, y).toDouble());
      _addFloatUnaryOp(floor, (x) => x.floor().toDouble());
      _addFloatUnaryOp(ceiling, (x) => x.ceil().toDouble());
      _addFloatUnaryOp(int_, (x) => x.toInt());
      _addFloatUnaryOp(float, (x) => x);

      // String operations
      _addStringBinaryOp(add, (x, y) => x + y); // concat
      _addStringBinaryOp(equal, (x, y) => x == y);
      _addStringBinaryOp(notEquals, (x, y) => x != y);
      _addStringBinaryOp(has, (x, y) => x.contains(y));
      _addStringBinaryOp(hasnt, (x, y) => !x.contains(y));

      // List operations
      _addListBinaryOp(add, (x, y) => x.union(y));
      _addListBinaryOp(subtract, (x, y) => x.without(y));
      _addListBinaryOp(has, (x, y) => x.contains(y));
      _addListBinaryOp(hasnt, (x, y) => !x.contains(y));
      _addListBinaryOp(intersect, (x, y) => x.intersect(y));

      _addListBinaryOp(equal, (x, y) => x == y);
      _addListBinaryOp(greater, (x, y) => x.greaterThan(y));
      _addListBinaryOp(less, (x, y) => x.lessThan(y));
      _addListBinaryOp(greaterThanOrEquals, (x, y) => x.greaterThanOrEquals(y));
      _addListBinaryOp(lessThanOrEquals, (x, y) => x.lessThanOrEquals(y));
      _addListBinaryOp(notEquals, (x, y) => x != y);

      _addListBinaryOp(and, (x, y) => x.length > 0 && y.length > 0);
      _addListBinaryOp(or, (x, y) => x.length > 0 || y.length > 0);

      _addListUnaryOp(not, (x) => x.length == 0 ? 1 : 0);

      // Placeholders to ensure that these special case functions can exist,
      // since these function is never actually run, and is special cased in Call
      _addListUnaryOp(invert, (x) => x.inverse);
      _addListUnaryOp(all, (x) => x.all);
      _addListUnaryOp(listMin, (x) => x.minAsList());
      _addListUnaryOp(listMax, (x) => x.maxAsList());
      _addListUnaryOp(count, (x) => x.length);
      _addListUnaryOp(valueOfList, (x) => x.maxItem.value);

      // Special case: The only operations you can do on divert target values
      BinaryOp<Path> divertTargetsEqual = (Path d1, Path d2) => d1 == d2;
      BinaryOp<Path> divertTargetsNotEqual = (Path d1, Path d2) => d1 != d2;
      _addOpToNativeFunc(equal, 2, ValueType.divertTarget, divertTargetsEqual);
      _addOpToNativeFunc(
        notEquals,
        2,
        ValueType.divertTarget,
        divertTargetsNotEqual,
      );
    }
  }

  void _addOpFuncForType(ValueType valType, Object op) {
    if (_operationFuncs == null) {
      _operationFuncs = <ValueType, Object>{};
    }

    _operationFuncs![valType] = op;
  }

  static void _addOpToNativeFunc(
    String name,
    int args,
    ValueType valType,
    Object op,
  ) {
    var nativeFunc = _nativeFunctions![name];
    if (nativeFunc == null) {
      nativeFunc = NativeFunctionCall._prototype(name, args);
      _nativeFunctions![name] = nativeFunc;
    }

    nativeFunc._addOpFuncForType(valType, op);
  }

  static void _addIntBinaryOp(String name, BinaryOp<int> op) {
    _addOpToNativeFunc(name, 2, ValueType.int_, op);
  }

  static void _addIntUnaryOp(String name, UnaryOp<int> op) {
    _addOpToNativeFunc(name, 1, ValueType.int_, op);
  }

  static void _addFloatBinaryOp(String name, BinaryOp<double> op) {
    _addOpToNativeFunc(name, 2, ValueType.float, op);
  }

  static void _addStringBinaryOp(String name, BinaryOp<String> op) {
    _addOpToNativeFunc(name, 2, ValueType.string, op);
  }

  static void _addListBinaryOp(String name, BinaryOp<InkList> op) {
    _addOpToNativeFunc(name, 2, ValueType.list, op);
  }

  static void _addListUnaryOp(String name, UnaryOp<InkList> op) {
    _addOpToNativeFunc(name, 1, ValueType.list, op);
  }

  static void _addFloatUnaryOp(String name, UnaryOp<double> op) {
    _addOpToNativeFunc(name, 1, ValueType.float, op);
  }

  @override
  String toString() {
    return "Native '$name'";
  }

  NativeFunctionCall? _prototype;
  bool _isPrototype = false;

  // Operations for each data type, for a single operation (e.g. "+")
  Map<ValueType, Object>? _operationFuncs;

  static Map<String, NativeFunctionCall>? _nativeFunctions;
}

typedef BinaryOp<T> = Object Function(T left, T right);
typedef UnaryOp<T> = Object Function(T val);
