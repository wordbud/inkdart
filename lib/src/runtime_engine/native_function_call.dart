import 'dart:math' as math;
import 'object.dart';
import 'value.dart';
import 'path.dart';
import 'story_exception.dart';
import 'ink_list.dart';
import 'list_definition.dart';
import 'void.dart';

typedef BinaryOp<T> = Object Function(T left, T right);
typedef UnaryOp<T> = Object Function(T val);

class RuntimeNativeFunctionCall extends RuntimeObject {
  //----------------------------
  // CONSTANTS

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

  //----------------------------
  // INSTANCE VARIABLES

  String _name = '';
  int _numberOfParameters = 0;

  RuntimeNativeFunctionCall? _prototype;
  bool _isPrototype = false;

  // Operations for each data type, for a single operation (e.g. "+")
  Map<RuntimeValueType, Object>? _operationFuncs;

  static Map<String, RuntimeNativeFunctionCall>? _nativeFunctions;

  //----------------------------
  // GETTERS & SETTERS

  String get name => _name;

  set name(String value) {
    _name = value;
    if (!_isPrototype) {
      _prototype = _nativeFunctions![_name];
    }
  }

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

  //----------------------------
  // CONSTRUCTORS

  static RuntimeNativeFunctionCall callWithName(String functionName) {
    return RuntimeNativeFunctionCall(functionName);
  }

  RuntimeNativeFunctionCall(String name) {
    _generateNativeFunctionsIfNecessary();
    this.name = name;
    // This triggers the setter; necessary to correctly set _prototype
  }

  // Require default constructor for serialization
  RuntimeNativeFunctionCall.empty() {
    _generateNativeFunctionsIfNecessary();
  }

  // Only called internally to generate prototypes
  RuntimeNativeFunctionCall._prototype(this._name, this._numberOfParameters) {
    _isPrototype = true;
  }

  //----------------------------
  // PUBLIC METHODS

  RuntimeObject? call(List<RuntimeObject> parameters) {
    if (_prototype != null) {
      return _prototype!.call(parameters);
    }

    if (numberOfParameters != parameters.length) {
      throw Exception('Unexpected number of parameters');
    }

    bool hasList = false;
    for (var p in parameters) {
      if (p is RuntimeVoid) {
        throw RuntimeStoryException(
          'Attempting to perform $name on a void value. Did you forget to '
          '\'return\' a value from a function you called here?',
        );
      }
      if (p is RuntimeListValue) {
        hasList = true;
      }
    }

    // Binary operations on lists are treated outside of the standard
    // coercion rules
    if (parameters.length == 2 && hasList) {
      return _callBinaryListOperation(parameters);
    }

    var coercedParams = _coerceValuesToSingleType(parameters);
    RuntimeValueType coercedType = coercedParams[0].valueType;

    if (coercedType == RuntimeValueType.intType) {
      return _call<int>(
        coercedParams.map((p) => p as RuntimeValue<int>).toList(),
      );
    } else if (coercedType == RuntimeValueType.floatType) {
      return _call<double>(
        coercedParams.map((p) => p as RuntimeValue<double>).toList(),
      );
    } else if (coercedType == RuntimeValueType.stringType) {
      return _call<String>(
        coercedParams.map((p) => p as RuntimeValue<String>).toList(),
      );
    } else if (coercedType == RuntimeValueType.divertTarget) {
      return _call<RuntimePath>(
        coercedParams.map((p) => p as RuntimeValue<RuntimePath>).toList(),
      );
    } else if (coercedType == RuntimeValueType.listType) {
      return _call<RuntimeInkList>(
        coercedParams.map((p) => p as RuntimeValue<RuntimeInkList>).toList(),
      );
    }

    return null;
  }

  @override
  String toString() {
    return "Native '$name'";
  }

  //----------------------------
  // STATIC METHODS

  static bool callExistsWithName(String functionName) {
    _generateNativeFunctionsIfNecessary();
    return _nativeFunctions!.containsKey(functionName);
  }

  // For defining operations that do nothing to the specific type
  // (but are still supported), such as floor/ceil on int and float
  // cast on float.
  static T identity<T>(T t) => t;

  static void _generateNativeFunctionsIfNecessary() {
    if (_nativeFunctions == null) {
      _nativeFunctions = <String, RuntimeNativeFunctionCall>{};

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

      _addIntBinaryOp(pow, (x, y) {
        final result = math.pow(x, y);
        // Return integer if the result is a whole number
        if (result == result.toInt()) {
          return result.toInt();
        }
        // Otherwise cast to double since you could do POW(2, -1)
        return result.toDouble();
      });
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
      _addListBinaryOp(has, (x, y) => x.containsAllItems(y));
      _addListBinaryOp(hasnt, (x, y) => !x.containsAllItems(y));
      _addListBinaryOp(intersect, (x, y) => x.intersect(y));

      _addListBinaryOp(equal, (x, y) => x == y);
      _addListBinaryOp(greater, (x, y) => x.greaterThan(y));
      _addListBinaryOp(less, (x, y) => x.lessThan(y));
      _addListBinaryOp(greaterThanOrEquals, (x, y) => x.greaterThanOrEquals(y));
      _addListBinaryOp(lessThanOrEquals, (x, y) => x.lessThanOrEquals(y));
      _addListBinaryOp(notEquals, (x, y) => x != y);

      _addListBinaryOp(and, (x, y) => x.isNotEmpty && y.isNotEmpty);
      _addListBinaryOp(or, (x, y) => x.isNotEmpty || y.isNotEmpty);

      _addListUnaryOp(not, (x) => x.isEmpty ? 1 : 0);

      // Placeholders to ensure that these special case functions can exist,
      // since these function is never actually run, and is special cased
      // in Call
      _addListUnaryOp(invert, (x) => x.inverse);
      _addListUnaryOp(all, (x) => x.all);
      _addListUnaryOp(listMin, (x) => x.minAsList());
      _addListUnaryOp(listMax, (x) => x.maxAsList());
      _addListUnaryOp(count, (x) => x.length);
      _addListUnaryOp(valueOfList, (x) => x.maxItem.value);

      // Special case: The only operations you can do on divert target values
      divertTargetsEqual(RuntimePath d1, RuntimePath d2) => d1 == d2;
      divertTargetsNotEqual(RuntimePath d1, RuntimePath d2) => d1 != d2;
      _addOpToNativeFunc(
        equal,
        2,
        RuntimeValueType.divertTarget,
        divertTargetsEqual,
      );
      _addOpToNativeFunc(
        notEquals,
        2,
        RuntimeValueType.divertTarget,
        divertTargetsNotEqual,
      );
    }
  }

  static void _addOpToNativeFunc(
    String name,
    int args,
    RuntimeValueType valType,
    Object op,
  ) {
    var nativeFunc = _nativeFunctions![name];
    if (nativeFunc == null) {
      nativeFunc = RuntimeNativeFunctionCall._prototype(name, args);
      _nativeFunctions![name] = nativeFunc;
    }

    nativeFunc._addOpFuncForType(valType, op);
  }

  static void _addIntBinaryOp(String name, BinaryOp<int> op) {
    _addOpToNativeFunc(name, 2, RuntimeValueType.intType, op);
  }

  static void _addIntUnaryOp(String name, UnaryOp<int> op) {
    _addOpToNativeFunc(name, 1, RuntimeValueType.intType, op);
  }

  static void _addFloatBinaryOp(String name, BinaryOp<double> op) {
    _addOpToNativeFunc(name, 2, RuntimeValueType.floatType, op);
  }

  static void _addStringBinaryOp(String name, BinaryOp<String> op) {
    _addOpToNativeFunc(name, 2, RuntimeValueType.stringType, op);
  }

  static void _addListBinaryOp(String name, BinaryOp<RuntimeInkList> op) {
    _addOpToNativeFunc(name, 2, RuntimeValueType.listType, op);
  }

  static void _addListUnaryOp(String name, UnaryOp<RuntimeInkList> op) {
    _addOpToNativeFunc(name, 1, RuntimeValueType.listType, op);
  }

  static void _addFloatUnaryOp(String name, UnaryOp<double> op) {
    _addOpToNativeFunc(name, 1, RuntimeValueType.floatType, op);
  }

  //----------------------------
  // PRIVATE METHODS

  RuntimeValue? _call<T extends Object>(
    List<RuntimeValue<T>> parametersOfSingleType,
  ) {
    RuntimeValue<T> param1 = parametersOfSingleType[0];
    RuntimeValueType valType = param1.valueType;

    var val1 = param1;

    int paramCount = parametersOfSingleType.length;

    if (paramCount == 2 || paramCount == 1) {
      var opForTypeObj = _operationFuncs![valType];
      if (opForTypeObj == null) {
        throw RuntimeStoryException(
          'Cannot perform operation \'$name\' on $valType',
        );
      }

      // Binary
      if (paramCount == 2) {
        RuntimeValue<T> param2 = parametersOfSingleType[1];
        var val2 = param2;
        var opForType = opForTypeObj as BinaryOp<T>;
        var resultVal = opForType(val1.value, val2.value);
        return RuntimeAbstractValue.create(resultVal);
      }
      // Unary
      else {
        var opForType = opForTypeObj as UnaryOp<T>;
        var resultVal = opForType(val1.value);
        return RuntimeAbstractValue.create(resultVal);
      }
    } else {
      throw Exception(
        'Unexpected number of parameters to NativeFunctionCall: '
        '${parametersOfSingleType.length}',
      );
    }
  }

  RuntimeValue _callBinaryListOperation(List<RuntimeObject> parameters) {
    // List-Int addition/subtraction returns a List (e.g. "alpha" + 1 = "beta")
    if ((name == add || name == subtract) &&
        parameters[0] is RuntimeListValue &&
        parameters[1] is RuntimeIntValue) {
      return _callListIncrementOperation(parameters);
    }

    var v1 = parameters[0] as RuntimeValue;
    var v2 = parameters[1] as RuntimeValue;

    // And/or with any other type requires coercion to bool (int)
    if ((name == and || name == or) &&
        (v1.valueType != RuntimeValueType.listType ||
            v2.valueType != RuntimeValueType.listType)) {
      var op = _operationFuncs![RuntimeValueType.intType] as BinaryOp<int>;
      var result = op(v1.isTruthy ? 1 : 0, v2.isTruthy ? 1 : 0) as bool;
      return RunimteBoolValue(result);
    }

    // Normal (list • list) operation
    if (v1.valueType == RuntimeValueType.listType &&
        v2.valueType == RuntimeValueType.listType) {
      return _call<RuntimeInkList>([
        v1 as RuntimeValue<RuntimeInkList>,
        v2 as RuntimeValue<RuntimeInkList>,
      ])!;
    }

    throw RuntimeStoryException(
      'Can not call use \'$name\' operation on ${v1.valueType} and '
      '${v2.valueType}',
    );
  }

  RuntimeValue _callListIncrementOperation(List<RuntimeObject> listIntParams) {
    var listVal = listIntParams[0] as RuntimeListValue;
    var intVal = listIntParams[1] as RuntimeIntValue;

    var resultRawList = RuntimeInkList();

    for (var entry in listVal.value.entries) {
      var listItem = entry.key;
      var listItemValue = entry.value;

      // Find + or - operation
      var intOp = _operationFuncs![RuntimeValueType.intType] as BinaryOp<int>;

      // Return value unknown until it's evaluated
      int targetInt = intOp(listItemValue, intVal.value) as int;

      // Find this item's origin
      // (linear search should be ok, should be short haha)
      RuntimeListDefinition? itemOrigin;
      for (var origin in listVal.value.origins!) {
        if (origin.name == listItem.originName) {
          itemOrigin = origin;
          break;
        }
      }
      if (itemOrigin != null) {
        var incrementedItem = itemOrigin.tryGetItemWithValue(targetInt);
        if (incrementedItem != null) {
          resultRawList[incrementedItem] = targetInt;
        }
      }
    }

    return RuntimeListValue.fromInkList(resultRawList);
  }

  List<RuntimeValue> _coerceValuesToSingleType(
    List<RuntimeObject> parametersIn,
  ) {
    RuntimeValueType valType = RuntimeValueType.intType;

    RuntimeListValue? specialCaseList;

    // Find out what the output type is
    // "higher level" types infect both so that binary operations
    // use the same type on both sides. e.g. binary operation of
    // int and float causes the int to be casted to a float.
    for (var obj in parametersIn) {
      var val = obj as RuntimeValue;
      if (val.valueType.index > valType.index) {
        valType = val.valueType;
      }

      if (val.valueType == RuntimeValueType.listType) {
        specialCaseList = val as RuntimeListValue;
      }
    }

    // Coerce to this chosen type
    var parametersOut = <RuntimeValue>[];

    // Special case: Coercing to Ints to Lists
    // We have to do it early when we have both parameters
    // to hand - so that we can make use of the List's origin
    if (valType == RuntimeValueType.listType) {
      for (var obj in parametersIn) {
        var val = obj as RuntimeValue;
        if (val.valueType == RuntimeValueType.listType) {
          parametersOut.add(val);
        } else if (val.valueType == RuntimeValueType.intType) {
          int intVal = val.valueObject as int;
          var list = specialCaseList!.value.originOfMaxItem;

          var item = list?.tryGetItemWithValue(intVal);
          if (item != null) {
            var castedValue = RuntimeListValue.fromInkListItem(item, intVal);
            parametersOut.add(castedValue);
          } else {
            throw RuntimeStoryException(
              'Could not find List item with the value $intVal in ${list?.name}',
            );
          }
        } else {
          throw RuntimeStoryException(
            'Cannot mix Lists and ${val.valueType} values in this operation',
          );
        }
      }
    }
    // Normal Coercing (with standard casting)
    else {
      for (var obj in parametersIn) {
        var val = obj as RuntimeValue;
        var castedValue = val.cast(valType) as RuntimeValue<Object>;
        parametersOut.add(castedValue);
      }
    }

    return parametersOut;
  }

  void _addOpFuncForType(RuntimeValueType valType, Object op) {
    _operationFuncs ??= <RuntimeValueType, Object>{};

    _operationFuncs![valType] = op;
  }
}
