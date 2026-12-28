import 'dart:async';
import 'dart:math' as math;

import 'errors.dart';
import 'parser.dart';
import 'pins.dart';
import 'virtual_board.dart';

class _StopSignal implements Exception {
  const _StopSignal();
}

class _ReturnSignal {
  final dynamic value;
  _ReturnSignal(this.value);
}

class _BreakSignal {}

class _ContinueSignal {}

class RtArray {
  final List<dynamic> items;
  RtArray(this.items);
}

class RtObject {
  final String objType;
  int? attachedPin;
  int angle = 0;
  int cols;
  int rows;

  RtObject._(this.objType, {this.cols = 16, this.rows = 2});

  factory RtObject.serial() => RtObject._('serial');
  factory RtObject.servo() => RtObject._('servo');
  factory RtObject.lcd(int cols, int rows) => RtObject._('lcd', cols: cols, rows: rows);
}

const int _high = 1;
const int _low = 0;
const int _input = 0;
const int _output = 1;
const int _inputPullup = 2;

final RegExp _integerType = RegExp(r'^(int|long|short|byte|word|char|unsigned|signed|size_t|uint|int8|int16|int32|uint8|uint16|uint32)');
final RegExp _numberType = RegExp(r'^(float|double)$');

bool _truthy(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) return value.isNotEmpty;
  return true;
}

String _display(dynamic value) {
  if (value is String) return value;
  if (value is bool) return value ? '1' : '0';
  if (value is int) return value.toString();
  if (value is double) {
    if (value == value.roundToDouble()) return value.toInt().toString();
    return value.toStringAsFixed(2);
  }
  if (value is num) {
    if (value == value.round()) return value.toInt().toString();
    return value.toDouble().toStringAsFixed(2);
  }
  if (value is RtArray) return '[${value.items.map(_display).join(', ')}]';
  if (value is RtObject) return '[${value.objType}]';
  return value.toString();
}

num _looseNumber(dynamic value) {
  if (value is num) return value;
  if (value is bool) return value ? 1 : 0;
  if (value is String) return num.tryParse(value) ?? 0;
  return 0;
}

dynamic _coerce(String typeName, dynamic value) {
  if (value is RtArray || value is RtObject) return value;
  final t = typeName.replaceAll(RegExp(r'\b(const|static)\b'), '').trim();
  if (_integerType.hasMatch(t)) {
    final n = _looseNumber(value).toDouble();
    return n.isFinite ? n.truncate() : 0;
  }
  if (_numberType.hasMatch(t)) {
    final n = _looseNumber(value).toDouble();
    return n.isFinite ? n : 0.0;
  }
  if (t == 'bool' || t == 'boolean') return _truthy(value);
  if (t == 'String') return _display(value);
  return value;
}

class _Env {
  final _Env? parent;
  final Map<String, dynamic> _values = {};
  final Set<String> _constants = {};
  final Map<String, String> _types = {};

  _Env([this.parent]);

  void declare(String name, dynamic value, bool isConst, [String typeName = '']) {
    if (_values.containsKey(name)) {
      throw ArduinoError('La variable « $name » est déjà déclarée.', kind: 'runtime');
    }
    _values[name] = _coerce(typeName, value);
    if (isConst) _constants.add(name);
    if (typeName.isNotEmpty) _types[name] = typeName;
  }

  dynamic lookup(String name) {
    if (_values.containsKey(name)) return _values[name];
    return parent?.lookup(name);
  }

  void assign(String name, dynamic value, int line) {
    if (_values.containsKey(name)) {
      if (_constants.contains(name)) {
        throw ArduinoError('Impossible de modifier « $name » : c’est une constante.', line: line, kind: 'runtime');
      }
      _values[name] = _coerce(_types[name] ?? '', value);
      return;
    }
    if (parent != null) {
      parent!.assign(name, value, line);
      return;
    }
    throw ArduinoError('La variable « $name » n’est pas déclarée.', line: line, kind: 'runtime');
  }
}

/// Interprète un croquis Arduino (sous-ensemble du C++) et pilote une VirtualBoard.
class Interpreter {
  Interpreter(this.program, this.board);

  final Program program;
  final VirtualBoard board;
  final _Env _root = _Env();

  bool _stopped = false;
  int _ops = 0;
  void Function()? _cancelDelay;

  /// Arrête l'exécution en cours. Les temporisations en attente sont débloquées.
  void stop() {
    _stopped = true;
    final cancel = _cancelDelay;
    _cancelDelay = null;
    cancel?.call();
  }

  Future<void> run() async {
    try {
      await _execute();
    } on _StopSignal {
      return;
    } on _BreakSignal {
      board.stopRun('L’instruction break doit être placée dans une boucle.');
    } on _ContinueSignal {
      board.stopRun('L’instruction continue doit être placée dans une boucle.');
    } on _ReturnSignal {
      board.stopRun('L’instruction return doit être placée dans une fonction.');
    } catch (error) {
      board.stopRun(formatArduinoError(error));
    }
  }

  Future<void> _execute() async {
    _installConstants();
    for (final global in program.globals) {
      await _declareGlobal(global);
    }
    if (!program.functions.containsKey('setup')) {
      throw const ArduinoError(
        'La fonction setup() est manquante. Ajoute void setup() { … } à ton programme.',
        kind: 'runtime',
      );
    }
    if (!program.functions.containsKey('loop')) {
      throw const ArduinoError(
        'La fonction loop() est manquante. Ajoute void loop() { … } à ton programme.',
        kind: 'runtime',
      );
    }

    await _callFunction('setup', const [], 0);

    while (!_stopped) {
      _ops = 0;
      await _callFunction('loop', const [], 0);
      // Chaque tour de loop() rend la main à l'interface, même sans delay().
      await _tick(0, forceYield: true);
    }
  }

  void _installConstants() {
    const constants = <String, dynamic>{
      'HIGH': _high,
      'LOW': _low,
      'INPUT': _input,
      'OUTPUT': _output,
      'INPUT_PULLUP': _inputPullup,
      'LED_BUILTIN': 13,
      'A0': 14,
      'A1': 15,
      'A2': 16,
      'A3': 17,
      'A4': 18,
      'A5': 19,
      'DEC': 10,
      'HEX': 16,
      'BIN': 2,
      'OCT': 8,
      'PI': math.pi,
    };
    constants.forEach((name, value) => _root.declare(name, value, true, 'int'));
    _root.declare('Serial', RtObject.serial(), true);
  }

  Future<void> _declareGlobal(GlobalDecl global) async {
    dynamic value = 0;

    if (global.varType == 'Servo') {
      value = RtObject.servo();
    } else if (global.varType == 'LiquidCrystal_I2C' || global.varType == 'LiquidCrystal') {
      final args = <dynamic>[];
      for (final arg in global.ctorArgs ?? const <Expr>[]) {
        args.add(await _evalExpr(arg, _root));
      }
      final cols = args.length >= 2 ? _number(args[1], global.line).toInt() : 16;
      final rows = args.length >= 3 ? _number(args[2], global.line).toInt() : 2;
      value = RtObject.lcd(cols, rows);
    } else if (global.array != null) {
      final items = <dynamic>[];
      for (final item in global.array!) {
        items.add(await _evalExpr(item, _root));
      }
      value = RtArray(items);
    } else if (global.init != null) {
      value = await _evalExpr(global.init!, _root);
    }

    try {
      _root.declare(global.name, value, global.isConst, global.varType);
    } on ArduinoError catch (error) {
      throw ArduinoError(error.message, line: global.line, kind: 'runtime');
    }
  }

  // ---------------------------------------------------------------------------
  // Vérifications et temporisation
  // ---------------------------------------------------------------------------

  ArduinoError _infiniteLoopError(int line) => ArduinoError(
        'Le programme tourne sans jamais s’arrêter. Ajoute un delay(...) dans la boucle pour laisser respirer la carte.',
        line: line,
        kind: 'runtime',
      );

  bool _isAlwaysTrue(Expr? test) => test == null || (test.kind == 'Bool' && test.a == true);

  bool _isEmptyBody(Stmt body) =>
      body.kind == 'Empty' || (body.kind == 'Block' && (body.a as List<Stmt>).isEmpty);

  Future<void> _tick(int line, {bool forceYield = false}) async {
    if (_stopped) throw const _StopSignal();
    if (forceYield) await Future<void>.delayed(Duration.zero);
    _ops += 1;
    if (_ops % 2048 == 0) await Future<void>.delayed(Duration.zero);
    if (_stopped) throw const _StopSignal();
    if (_ops > 80000) throw _infiniteLoopError(line);
  }

  Future<void> _sleep(int ms) {
    if (_stopped) return Future<void>.error(const _StopSignal());
    final completer = Completer<void>();
    late final Timer timer;
    timer = Timer(Duration(milliseconds: ms), () {
      _cancelDelay = null;
      if (!completer.isCompleted) completer.complete();
    });
    _cancelDelay = () {
      timer.cancel();
      if (!completer.isCompleted) completer.completeError(const _StopSignal());
    };
    return completer.future;
  }

  num _number(dynamic value, int line) {
    if (value is num) return value;
    if (value is bool) return value ? 1 : 0;
    if (value is String) return num.tryParse(value) ?? 0;
    throw ArduinoError('Une valeur numérique était attendue ici.', line: line, kind: 'runtime');
  }

  // ---------------------------------------------------------------------------
  // Instructions
  // ---------------------------------------------------------------------------

  Future<dynamic> _callFunction(String name, List<dynamic> args, int line) async {
    final fn = program.functions[name];
    if (fn == null) {
      throw ArduinoError('La fonction $name() n’existe pas. Vérifie son nom et ses parenthèses.', line: line, kind: 'runtime');
    }
    if (args.length != fn.params.length) {
      throw ArduinoError(
        'La fonction $name() attend ${fn.params.length} valeur${fn.params.length > 1 ? 's' : ''}, mais tu lui en donnes ${args.length}.',
        line: line,
        kind: 'runtime',
      );
    }
    final env = _Env(_root);
    for (var i = 0; i < fn.params.length; i++) {
      env.declare(fn.params[i], args[i], false);
    }
    try {
      await _execStmt(fn.body, env);
    } on _ReturnSignal catch (signal) {
      return signal.value;
    }
    return 0;
  }

  Future<void> _execBlock(List<Stmt> statements, _Env parent) async {
    final env = _Env(parent);
    for (final stmt in statements) {
      await _execStmt(stmt, env);
    }
  }

  Future<void> _execStmt(Stmt stmt, _Env env) async {
    switch (stmt.kind) {
      case 'Block':
        await _execBlock(stmt.a as List<Stmt>, env);
        return;
      case 'Empty':
        return;
      case 'VarDecl':
        dynamic value = 0;
        final array = stmt.d as List<Expr>?;
        final init = stmt.c as Expr?;
        final varType = stmt.b as String;
        if (array != null) {
          final items = <dynamic>[];
          for (final item in array) {
            items.add(await _evalExpr(item, env));
          }
          value = RtArray(items);
        } else if (init != null) {
          value = await _evalExpr(init, env);
        } else if (varType == 'String') {
          value = '';
        }
        try {
          env.declare(stmt.a as String, value, stmt.e == true, varType);
        } on ArduinoError catch (error) {
          throw ArduinoError(error.message, line: stmt.line, kind: 'runtime');
        }
        return;
      case 'ExprStmt':
        await _evalExpr(stmt.a as Expr, env);
        return;
      case 'If':
        if (_truthy(await _evalExpr(stmt.a as Expr, env))) {
          await _execStmt(stmt.b as Stmt, env);
        } else if (stmt.c != null) {
          await _execStmt(stmt.c as Stmt, env);
        }
        return;
      case 'While':
        // Une boucle vide dont la condition est toujours vraie ne fait rien : inutile d'attendre.
        if (_isAlwaysTrue(stmt.a as Expr) && _isEmptyBody(stmt.b as Stmt)) {
          throw _infiniteLoopError(stmt.line);
        }
        while (true) {
          await _tick(stmt.line);
          if (!_truthy(await _evalExpr(stmt.a as Expr, env))) break;
          try {
            await _execStmt(stmt.b as Stmt, env);
          } on _BreakSignal {
            break;
          } on _ContinueSignal {
            continue;
          }
        }
        return;
      case 'For':
        if (_isAlwaysTrue(stmt.b as Expr?) && _isEmptyBody(stmt.d as Stmt)) {
          throw _infiniteLoopError(stmt.line);
        }
        final loopEnv = _Env(env);
        final init = stmt.a as Stmt?;
        if (init != null) await _execStmt(init, loopEnv);
        while (true) {
          await _tick(stmt.line);
          final test = stmt.b as Expr?;
          if (test != null && !_truthy(await _evalExpr(test, loopEnv))) break;
          try {
            await _execStmt(stmt.d as Stmt, loopEnv);
          } on _BreakSignal {
            break;
          } on _ContinueSignal {
            // On passe directement à l'expression de mise à jour.
          }
          final update = stmt.c as Expr?;
          if (update != null) await _evalExpr(update, loopEnv);
        }
        return;
      case 'Return':
        final value = stmt.a == null ? 0 : await _evalExpr(stmt.a as Expr, env);
        throw _ReturnSignal(value);
      case 'Break':
        throw _BreakSignal();
      case 'Continue':
        throw _ContinueSignal();
      default:
        return;
    }
  }

  // ---------------------------------------------------------------------------
  // Expressions
  // ---------------------------------------------------------------------------

  Future<void> _assignTarget(Expr target, dynamic value, _Env env, int line) async {
    if (target.kind == 'Var') {
      env.assign(target.a as String, value, line);
      return;
    }
    if (target.kind == 'Index') {
      final array = await _evalExpr(target.a as Expr, env);
      final index = _number(await _evalExpr(target.b as Expr, env), line).toInt();
      if (array is! RtArray) {
        throw ArduinoError('Seul un tableau peut être indexé avec [ ].', line: line, kind: 'runtime');
      }
      if (index < 0 || index >= array.items.length) {
        throw ArduinoError(
          'L’indice $index est en dehors du tableau (taille ${array.items.length}).',
          line: line,
          kind: 'runtime',
        );
      }
      array.items[index] = value;
      return;
    }
    throw ArduinoError('Cette expression ne peut pas recevoir de valeur.', line: line, kind: 'runtime');
  }

  Future<dynamic> _evalExpr(Expr expr, _Env env) async {
    switch (expr.kind) {
      case 'Number':
        return expr.a;
      case 'String':
        return expr.a;
      case 'Bool':
        return expr.a;
      case 'Var':
        final value = env.lookup(expr.a as String);
        if (value == null) {
          throw ArduinoError(
            'La variable « ${expr.a} » n’est pas déclarée. Vérifie son orthographe ou ajoute son type devant (int, const int…).',
            line: expr.line,
            kind: 'runtime',
          );
        }
        return value;
      case 'Unary':
        final value = await _evalExpr(expr.b as Expr, env);
        switch (expr.a as String) {
          case '!':
            return !_truthy(value);
          case '-':
            return -_number(value, expr.line);
          case '+':
            return _number(value, expr.line);
          case '~':
            return ~_number(value, expr.line).toInt();
          default:
            return value;
        }
      case 'Update':
        final oldValue = _number(await _evalExpr(expr.b as Expr, env), expr.line);
        final newValue = (expr.a as String) == '++' ? oldValue + 1 : oldValue - 1;
        await _assignTarget(expr.b as Expr, newValue, env, expr.line);
        return expr.c == true ? newValue : oldValue;
      case 'Binary':
        final op = expr.a as String;
        if (op == '&&') {
          final left = await _evalExpr(expr.b as Expr, env);
          if (!_truthy(left)) return false;
          return _truthy(await _evalExpr(expr.c as Expr, env));
        }
        if (op == '||') {
          final left = await _evalExpr(expr.b as Expr, env);
          if (_truthy(left)) return true;
          return _truthy(await _evalExpr(expr.c as Expr, env));
        }
        final left = await _evalExpr(expr.b as Expr, env);
        final right = await _evalExpr(expr.c as Expr, env);
        return _binary(op, left, right, expr.line);
      case 'Assign':
        final op = expr.a as String;
        final target = expr.b as Expr;
        dynamic value;
        if (op == '=') {
          value = await _evalExpr(expr.c as Expr, env);
        } else {
          final oldValue = await _evalExpr(target, env);
          final rhs = await _evalExpr(expr.c as Expr, env);
          value = _binary(op.substring(0, op.length - 1), oldValue, rhs, expr.line);
        }
        await _assignTarget(target, value, env, expr.line);
        return value;
      case 'Conditional':
        final test = await _evalExpr(expr.a as Expr, env);
        return _truthy(test)
            ? _evalExpr(expr.b as Expr, env)
            : _evalExpr(expr.c as Expr, env);
      case 'Member':
        final object = await _evalExpr(expr.a as Expr, env);
        final property = expr.b as String;
        if (object is RtArray && property == 'length') return object.items.length;
        if (object is String && property == 'length') return object.length;
        throw ArduinoError(
          'La propriété « $property » ne peut être utilisée que dans un appel, par exemple objet.$property(...).',
          line: expr.line,
          kind: 'runtime',
        );
      case 'Index':
        final object = await _evalExpr(expr.a as Expr, env);
        final index = _number(await _evalExpr(expr.b as Expr, env), expr.line).toInt();
        if (object is RtArray) {
          if (index < 0 || index >= object.items.length) {
            throw ArduinoError(
              'L’indice $index est en dehors du tableau (taille ${object.items.length}).',
              line: expr.line,
              kind: 'runtime',
            );
          }
          return object.items[index];
        }
        if (object is String) {
          final chars = object.runes.map(String.fromCharCode).toList();
          if (index < 0 || index >= chars.length) {
            throw ArduinoError('L’indice $index est en dehors du texte.', line: expr.line, kind: 'runtime');
          }
          return chars[index];
        }
        throw ArduinoError('Seuls les tableaux et les textes peuvent être indexés avec [ ].', line: expr.line, kind: 'runtime');
      case 'Call':
        final callee = expr.a as Expr;
        if (callee.kind == 'Member') {
          final object = await _evalExpr(callee.a as Expr, env);
          final args = <dynamic>[];
          for (final arg in expr.b as List<Expr>) {
            args.add(await _evalExpr(arg, env));
          }
          return _callMember(object, callee.b as String, args, expr.line);
        }
        if (callee.kind != 'Var') {
          throw ArduinoError('Je ne sais pas appeler cette expression.', line: expr.line, kind: 'runtime');
        }
        final name = callee.a as String;
        final args = <dynamic>[];
        for (final arg in expr.b as List<Expr>) {
          args.add(await _evalExpr(arg, env));
        }
        return _callByName(name, args, expr.line);
      default:
        throw ArduinoError('Expression non prise en charge par le simulateur.', line: expr.line, kind: 'runtime');
    }
  }

  dynamic _binary(String op, dynamic left, dynamic right, int line) {
    if (op == '+' && (left is String || right is String)) {
      return _display(left) + _display(right);
    }
    if (op == '==' || op == '!=') {
      final bool equal;
      if (left is String && right is String) {
        equal = left == right;
      } else {
        equal = _number(left, line) == _number(right, line);
      }
      return op == '==' ? equal : !equal;
    }
    if (op == '<' || op == '<=' || op == '>' || op == '>=') {
      if (left is String && right is String) {
        final cmp = left.compareTo(right);
        if (op == '<') return cmp < 0;
        if (op == '<=') return cmp <= 0;
        if (op == '>') return cmp > 0;
        return cmp >= 0;
      }
      final a = _number(left, line);
      final b = _number(right, line);
      if (op == '<') return a < b;
      if (op == '<=') return a <= b;
      if (op == '>') return a > b;
      return a >= b;
    }

    final a = _number(left, line);
    final b = _number(right, line);
    switch (op) {
      case '+':
        return a + b;
      case '-':
        return a - b;
      case '*':
        return a * b;
      case '/':
        if (b == 0) {
          throw ArduinoError('Division par zéro. Vérifie le diviseur avant de diviser.', line: line, kind: 'runtime');
        }
        if (a is int && b is int) return a ~/ b;
        return a / b;
      case '%':
        if (b == 0) {
          throw ArduinoError('Reste d’une division par zéro impossible.', line: line, kind: 'runtime');
        }
        return a % b;
      case '&':
        return a.toInt() & b.toInt();
      case '|':
        return a.toInt() | b.toInt();
      case '^':
        return a.toInt() ^ b.toInt();
      case '<<':
        return a.toInt() << b.toInt();
      case '>>':
        return a.toInt() >> b.toInt();
      default:
        throw ArduinoError('Opérateur « $op » non pris en charge.', line: line, kind: 'runtime');
    }
  }

  // ---------------------------------------------------------------------------
  // Fonctions intégrées
  // ---------------------------------------------------------------------------

  Future<dynamic> _callByName(String name, List<dynamic> args, int line) async {
    dynamic arg(int i) {
      if (i >= args.length) {
        throw ArduinoError('Il manque un argument pour $name().', line: line, kind: 'runtime');
      }
      return args[i];
    }

    num n(int i) => _number(arg(i), line);

    switch (name) {
      case 'pinMode':
        board.setPinMode(normalizePin(n(0)), n(1).toInt());
        return 0;
      case 'digitalWrite':
        board.digitalWrite(normalizePin(n(0)), _truthy(arg(1)));
        return 0;
      case 'digitalRead':
        return board.digitalRead(normalizePin(n(0)));
      case 'analogRead':
        return board.analogRead(normalizePin(n(0)));
      case 'analogWrite':
        board.analogWrite(normalizePin(n(0)), n(1));
        return 0;
      case 'delay':
        final ms = n(0).round().clamp(0, 600000).toInt();
        await _sleep(ms);
        if (_stopped) throw const _StopSignal();
        _ops = 0;
        board.advanceTime(ms);
        return 0;
      case 'delayMicroseconds':
        final us = n(0).clamp(0, 10000);
        await _sleep((us / 1000).round());
        if (_stopped) throw const _StopSignal();
        board.advanceTime((us / 1000).round());
        return 0;
      case 'millis':
        return board.time;
      case 'micros':
        return board.time * 1000;
      case 'tone':
        final pin = normalizePin(n(0));
        final frequency = n(1).toDouble();
        final duration = args.length >= 3 ? n(2).round() : 0;
        board.tone(pin, frequency, duration);
        return 0;
      case 'noTone':
        board.noTone(normalizePin(n(0)));
        return 0;
      case 'map':
        final value = n(0);
        final inMin = n(1);
        final inMax = n(2);
        final outMin = n(3);
        final outMax = n(4);
        if (inMax == inMin) return outMin;
        return ((value - inMin) * (outMax - outMin)) / (inMax - inMin) + outMin;
      case 'constrain':
        final value = n(0);
        final low = n(1);
        final high = n(2);
        return math.max(low, math.min(high, value));
      case 'min':
        return math.min(n(0), n(1));
      case 'max':
        return math.max(n(0), n(1));
      case 'abs':
        return n(0).abs();
      case 'sq':
        return n(0) * n(0);
      case 'sqrt':
        return math.sqrt(math.max(0, n(0)));
      case 'pow':
        return math.pow(n(0), n(1));
      case 'round':
        return n(0).round();
      case 'floor':
        return n(0).floor();
      case 'ceil':
        return n(0).ceil();
      case 'random':
        final random = math.Random();
        if (args.length >= 2) {
          final low = n(0).toInt();
          final high = n(1).toInt();
          if (high <= low) return low;
          return low + random.nextInt(high - low);
        }
        final maxValue = n(0).toInt();
        if (maxValue <= 0) return 0;
        return random.nextInt(maxValue);
      case 'randomSeed':
        return 0;
      case 'String':
        return args.isEmpty ? '' : _display(arg(0));
      case 'int':
      case 'long':
      case 'short':
      case 'byte':
      case 'char':
      case 'size_t':
      case 'unsigned':
      case 'word':
        return n(0).toInt();
      case 'float':
      case 'double':
        return n(0).toDouble();
      case 'bool':
      case 'boolean':
        return _truthy(arg(0));
      case 'noInterrupts':
      case 'interrupts':
        return 0;
      default:
        if (program.functions.containsKey(name)) {
          return _callFunction(name, args, line);
        }
        throw ArduinoError(
          'La fonction $name() n’existe pas dans le simulateur. Vérifie son orthographe.',
          line: line,
          kind: 'runtime',
        );
    }
  }

  // ---------------------------------------------------------------------------
  // Méthodes d'objets : Serial, Servo, LCD
  // ---------------------------------------------------------------------------

  dynamic _callMember(dynamic object, String property, List<dynamic> args, int line) {
    if (object is RtArray) {
      if (property == 'length') return object.items.length;
      throw ArduinoError('La méthode « $property » n’existe pas sur un tableau.', line: line, kind: 'runtime');
    }
    if (object is String) {
      if (property == 'length') return object.length;
      if (property == 'toUpperCase') return object.toUpperCase();
      if (property == 'toLowerCase') return object.toLowerCase();
      throw ArduinoError('La méthode « $property » n’existe pas sur un texte.', line: line, kind: 'runtime');
    }
    if (object is! RtObject) {
      throw ArduinoError('Impossible d’appeler « $property » sur cette valeur.', line: line, kind: 'runtime');
    }

    num n(int i) {
      if (i >= args.length) {
        throw ArduinoError('Il manque un argument pour $property().', line: line, kind: 'runtime');
      }
      return _number(args[i], line);
    }

    String s(int i) => i < args.length ? _display(args[i]) : '';

    if (object.objType == 'serial') {
      switch (property) {
        case 'begin':
        case 'end':
        case 'flush':
          return 0;
        case 'print':
        case 'println':
          final newline = property == 'println';
          if (args.isEmpty) {
            if (newline) board.serialPrint('', true);
            return 0;
          }
          var text = _formatSerial(args[0], args.length >= 2 ? args[1] : null);
          if (args.length > 2) text += _formatSerial(args[1], args[2]);
          board.serialPrint(text, newline);
          return 0;
        case 'write':
          board.serialPrint(args.isNotEmpty && args[0] is num ? String.fromCharCode((args[0] as num).toInt()) : s(0), false);
          return 0;
        case 'available':
          return 0;
        case 'read':
          return -1;
        default:
          throw ArduinoError('La méthode Serial.$property() n’existe pas dans le simulateur.', line: line, kind: 'runtime');
      }
    }

    if (object.objType == 'servo') {
      switch (property) {
        case 'attach':
          final pin = normalizePin(n(0));
          object.attachedPin = pin;
          board.servoAttach(pin);
          return 0;
        case 'detach':
          object.attachedPin = null;
          board.servoDetach();
          return 0;
        case 'write':
          final angle = n(0).round().clamp(0, 180).toInt();
          if (object.attachedPin != null) {
            object.angle = angle;
            board.servoWrite(angle);
          }
          return 0;
        case 'read':
          return object.angle;
        default:
          throw ArduinoError('La méthode Servo.$property() n’existe pas dans le simulateur.', line: line, kind: 'runtime');
      }
    }

    if (object.objType == 'lcd') {
      switch (property) {
        case 'init':
        case 'begin':
          if (args.length >= 2) {
            object.cols = n(0).toInt();
            object.rows = n(1).toInt();
          }
          board.lcdInit();
          return 0;
        case 'backlight':
          board.lcdBacklight(true);
          return 0;
        case 'noBacklight':
          board.lcdBacklight(false);
          return 0;
        case 'clear':
          board.lcdClear();
          return 0;
        case 'home':
          board.lcdHome();
          return 0;
        case 'setCursor':
          board.lcdSetCursor(n(0).toInt(), n(1).toInt());
          return 0;
        case 'print':
          final text = args.isNotEmpty ? _formatSerial(args[0], args.length >= 2 ? args[1] : null) : '';
          board.lcdPrint(text);
          return 0;
        case 'println':
          final text = args.isNotEmpty ? _formatSerial(args[0], args.length >= 2 ? args[1] : null) : '';
          board.lcdPrint('$text\n');
          return 0;
        case 'write':
          board.lcdPrint(args.isNotEmpty && args[0] is num ? String.fromCharCode((args[0] as num).toInt()) : s(0));
          return 0;
        case 'createChar':
        case 'blink':
        case 'noBlink':
        case 'cursor':
        case 'noCursor':
        case 'display':
        case 'noDisplay':
        case 'scrollDisplayLeft':
        case 'scrollDisplayRight':
          return 0;
        default:
          throw ArduinoError('La méthode LCD.$property() n’existe pas dans le simulateur.', line: line, kind: 'runtime');
      }
    }

    throw ArduinoError('La méthode « $property » n’existe pas sur cet objet.', line: line, kind: 'runtime');
  }

  String _formatSerial(dynamic value, [dynamic baseArg]) {
    if (value is num && baseArg != null) {
      final base = _number(baseArg, 0).toInt();
      if (const [2, 8, 10, 16].contains(base)) {
        return value.toInt().toRadixString(base).toUpperCase();
      }
    }
    return _display(value);
  }
}
