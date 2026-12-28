import 'errors.dart';
import 'lexer.dart';

/// Nœud d'expression générique. Les champs `a`, `b`, `c`, `d` dépendent de `kind`.
class Expr {
  final String kind;
  final int line;
  dynamic a;
  dynamic b;
  dynamic c;
  dynamic d;

  Expr(this.kind, this.line, {this.a, this.b, this.c, this.d});
}

/// Nœud d'instruction générique. Les champs `a` à `e` dépendent de `kind`.
class Stmt {
  final String kind;
  final int line;
  dynamic a;
  dynamic b;
  dynamic c;
  dynamic d;
  dynamic e;

  Stmt(this.kind, this.line, {this.a, this.b, this.c, this.d, this.e});
}

class GlobalDecl {
  final String name;
  final String varType;
  final Expr? init;
  final List<Expr>? array;
  final List<Expr>? ctorArgs;
  final bool isConst;
  final int line;

  GlobalDecl({
    required this.name,
    required this.varType,
    this.init,
    this.array,
    this.ctorArgs,
    required this.isConst,
    required this.line,
  });
}

class FunctionDecl {
  final String name;
  final List<String> params;
  final Stmt body;
  final int line;

  FunctionDecl({required this.name, required this.params, required this.body, required this.line});
}

class Program {
  final List<GlobalDecl> globals;
  final Map<String, FunctionDecl> functions;

  Program({required this.globals, required this.functions});
}

const Set<String> _builtinTypes = {
  'void', 'int', 'long', 'short', 'float', 'double', 'bool', 'boolean', 'char', 'byte', 'word',
  'String', 'size_t', 'uint8_t', 'uint16_t', 'int8_t', 'int16_t'
};
const Set<String> _classTypes = {'Servo', 'LiquidCrystal_I2C', 'LiquidCrystal'};
const Set<String> _assignOps = {'=', '+=', '-=', '*=', '/=', '%='};

const Map<String, int> _binaryPrecedence = {
  '||': 1,
  '&&': 2,
  '|': 3,
  '^': 4,
  '&': 5,
  '==': 6,
  '!=': 6,
  '<': 7,
  '<=': 7,
  '>': 7,
  '>=': 7,
  '<<': 8,
  '>>': 8,
  '+': 9,
  '-': 9,
  '*': 10,
  '/': 10,
  '%': 10,
};

class _Parser {
  _Parser(this.tokens);

  final List<Token> tokens;
  int pos = 0;

  Token _peek([int offset = 0]) => tokens[(pos + offset).clamp(0, tokens.length - 1)];
  Token _advance() => tokens[pos++];

  bool _isOp(String value, [int offset = 0]) {
    final t = _peek(offset);
    return t.type == TokenType.op && t.value == value;
  }

  bool _isKeyword(String value, [int offset = 0]) {
    final t = _peek(offset);
    return t.type == TokenType.ident && t.value == value;
  }

  bool _matchOp(String value) {
    if (_isOp(value)) {
      _advance();
      return true;
    }
    return false;
  }

  bool _matchKeyword(String value) {
    if (_isKeyword(value)) {
      _advance();
      return true;
    }
    return false;
  }

  String _describe(Token token) {
    if (token.type == TokenType.eof) return 'la fin du programme';
    if (token.type == TokenType.string) return 'un texte';
    if (token.type == TokenType.charLiteral) return 'un caractère';
    return '« ${token.value} »';
  }

  Token _expectOp(String value, [String? message]) {
    if (!_isOp(value)) {
      final t = _peek();
      throw ArduinoError(message ?? 'J’attendais « $value » mais j’ai trouvé ${_describe(t)}.', line: t.line);
    }
    return _advance();
  }

  Token _expectIdent(String message) {
    final t = _peek();
    if (t.type != TokenType.ident) {
      throw ArduinoError('$message J’ai trouvé ${_describe(t)}.', line: t.line);
    }
    return _advance();
  }

  bool _isTypeStart([int offset = 0]) {
    final t = _peek(offset);
    if (t.type != TokenType.ident) return false;
    return _builtinTypes.contains(t.value) ||
        _classTypes.contains(t.value) ||
        t.value == 'const' ||
        t.value == 'unsigned' ||
        t.value == 'signed' ||
        t.value == 'static';
  }

  ({String typeName, bool isConst, bool isClass}) _parseTypeSpec() {
    var isConst = false;
    final parts = <String>[];
    while (_peek().type == TokenType.ident && const ['const', 'unsigned', 'signed', 'static'].contains(_peek().value)) {
      final word = _advance().value;
      if (word == 'const') isConst = true;
      if (word != 'const' && word != 'static') parts.add(word);
    }

    final next = _peek();
    if (next.type == TokenType.ident && (next.value == 'long' || next.value == 'short')) {
      parts.add(_advance().value);
      if (_isKeyword('long') || _isKeyword('int')) parts.add(_advance().value);
    } else {
      if (next.type != TokenType.ident || !(_builtinTypes.contains(next.value) || _classTypes.contains(next.value))) {
        throw ArduinoError('Type inconnu ${_describe(next)}.', line: next.line);
      }
      parts.add(_advance().value);
    }

    final typeName = parts.join(' ');
    return (typeName: typeName, isConst: isConst, isClass: _classTypes.contains(typeName));
  }

  Program parseProgram() {
    final globals = <GlobalDecl>[];
    final functions = <String, FunctionDecl>{};

    while (_peek().type != TokenType.eof) {
      if (_matchOp(';')) continue;
      final line = _peek().line;
      final spec = _parseTypeSpec();
      final nameTok = _expectIdent('J’attendais un nom de variable ou de fonction.');
      final name = nameTok.value;

      if (spec.isClass) {
        var ctorArgs = <Expr>[];
        if (_matchOp('(')) {
          ctorArgs = _parseArgList();
          _expectOp(')', 'Parenthèse fermante « ) » attendue après les paramètres de l’objet.');
        }
        _expectOp(';', 'Point-virgule « ; » attendu après la déclaration de l’objet.');
        globals.add(GlobalDecl(
          name: name,
          varType: spec.typeName,
          ctorArgs: ctorArgs,
          isConst: spec.isConst,
          line: line,
        ));
        continue;
      }

      if (_matchOp('(')) {
        final params = <String>[];
        if (!_isOp(')')) {
          if (_isKeyword('void') && _isOp(')', 1)) {
            _advance();
          } else {
            do {
              _parseTypeSpec();
              final param = _expectIdent('J’attendais un nom de paramètre.');
              if (_isOp('[') && _isOp(']', 1)) {
                _advance();
                _advance();
              }
              params.add(param.value);
            } while (_matchOp(','));
          }
        }
        _expectOp(')', 'Parenthèse fermante « ) » attendue après les paramètres de la fonction.');
        if (_matchOp(';')) continue;
        final body = _parseBlock();
        if (functions.containsKey(name)) {
          throw ArduinoError('La fonction $name() est définie plusieurs fois.', line: line);
        }
        functions[name] = FunctionDecl(name: name, params: params, body: body, line: line);
        continue;
      }

      globals.add(_parseVarDeclTail(name, spec.typeName, spec.isConst, line));
    }

    return Program(globals: globals, functions: functions);
  }

  GlobalDecl _parseVarDeclTail(String name, String varType, bool isConst, int line) {
    if (_matchOp('[')) {
      _expectOp(']', 'Crochet fermant « ] » attendu.');
      _expectOp('=', 'Un tableau doit être initialisé : int notes[] = { … };');
      _expectOp('{', 'Accolade ouvrante « { » attendue pour le tableau.');
      final items = <Expr>[];
      if (!_isOp('}')) {
        do {
          items.add(_parseExpression());
        } while (_matchOp(','));
      }
      _expectOp('}', 'Accolade fermante « } » attendue pour fermer le tableau.');
      _expectOp(';', 'Point-virgule « ; » attendu après le tableau.');
      return GlobalDecl(name: name, varType: varType, array: items, isConst: isConst, line: line);
    }

    Expr? init;
    if (_matchOp('=')) init = _parseExpression();
    _expectOp(';', 'Point-virgule « ; » attendu après la déclaration de $name.');
    return GlobalDecl(name: name, varType: varType, init: init, isConst: isConst, line: line);
  }

  Stmt _parseBlock() {
    final line = _peek().line;
    _expectOp('{', 'Accolade ouvrante « { » attendue.');
    final body = <Stmt>[];
    while (!_isOp('}') && _peek().type != TokenType.eof) {
      body.add(_parseStatement());
    }
    _expectOp('}', 'Accolade fermante « } » attendue. Vérifie qu’il y a autant de « { » que de « } ».');
    return Stmt('Block', line, a: body);
  }

  Stmt _parseLocalVar() {
    final line = _peek().line;
    final spec = _parseTypeSpec();
    if (spec.isClass) {
      throw ArduinoError('Un objet comme Servo ou LiquidCrystal doit être déclaré en dehors des fonctions.', line: line);
    }
    final nameTok = _expectIdent('J’attendais un nom de variable.');
    if (_isOp('[')) {
      _advance();
      _expectOp(']', 'Crochet fermant « ] » attendu.');
      _expectOp('=', 'Un tableau doit être initialisé : int notes[] = { … };');
      _expectOp('{', 'Accolade ouvrante « { » attendue pour le tableau.');
      final items = <Expr>[];
      if (!_isOp('}')) {
        do {
          items.add(_parseExpression());
        } while (_matchOp(','));
      }
      _expectOp('}', 'Accolade fermante « } » attendue pour fermer le tableau.');
      _expectOp(';', 'Point-virgule « ; » attendu après le tableau.');
      return Stmt('VarDecl', line, a: nameTok.value, b: spec.typeName, c: null, d: items, e: spec.isConst);
    }
    Expr? init;
    if (_matchOp('=')) init = _parseExpression();
    _expectOp(';', 'Point-virgule « ; » attendu après la déclaration de ${nameTok.value}.');
    return Stmt('VarDecl', line, a: nameTok.value, b: spec.typeName, c: init, d: null, e: spec.isConst);
  }

  Stmt _parseStatement() {
    final line = _peek().line;
    if (_isOp('{')) return _parseBlock();
    if (_matchOp(';')) return Stmt('Empty', line);

    if (_isKeyword('if')) {
      _advance();
      _expectOp('(', 'Parenthèse ouvrante « ( » attendue après if.');
      final test = _parseExpression();
      _expectOp(')', 'Parenthèse fermante « ) » attendue après la condition.');
      final thenBranch = _parseStatement();
      Stmt? elseBranch;
      if (_matchKeyword('else')) elseBranch = _parseStatement();
      return Stmt('If', line, a: test, b: thenBranch, c: elseBranch);
    }

    if (_isKeyword('while')) {
      _advance();
      _expectOp('(', 'Parenthèse ouvrante « ( » attendue après while.');
      final test = _parseExpression();
      _expectOp(')', 'Parenthèse fermante « ) » attendue après la condition.');
      final body = _parseStatement();
      return Stmt('While', line, a: test, b: body);
    }

    if (_isKeyword('for')) {
      _advance();
      _expectOp('(', 'Parenthèse ouvrante « ( » attendue après for.');
      Stmt? init;
      if (_matchOp(';')) {
        init = null;
      } else if (_isTypeStart()) {
        init = _parseLocalVar();
      } else {
        init = Stmt('ExprStmt', line, a: _parseExpression());
        _expectOp(';', 'Point-virgule « ; » attendu dans la boucle for.');
      }
      Expr? test;
      if (!_isOp(';')) test = _parseExpression();
      _expectOp(';', 'Point-virgule « ; » attendu dans la boucle for.');
      Expr? update;
      if (!_isOp(')')) update = _parseExpression();
      _expectOp(')', 'Parenthèse fermante « ) » attendue dans la boucle for.');
      final body = _parseStatement();
      return Stmt('For', line, a: init, b: test, c: update, d: body);
    }

    if (_isKeyword('return')) {
      _advance();
      Expr? value;
      if (!_isOp(';')) value = _parseExpression();
      _expectOp(';', 'Point-virgule « ; » attendu après return.');
      return Stmt('Return', line, a: value);
    }
    if (_isKeyword('break')) {
      _advance();
      _expectOp(';', 'Point-virgule « ; » attendu après break.');
      return Stmt('Break', line);
    }
    if (_isKeyword('continue')) {
      _advance();
      _expectOp(';', 'Point-virgule « ; » attendu après continue.');
      return Stmt('Continue', line);
    }
    if (_isKeyword('do') || _isKeyword('switch') || _isKeyword('goto')) {
      throw ArduinoError('Cette boucle ou ce test n’est pas disponible dans le simulateur. Utilise if, for ou while.', line: line);
    }

    if (_isTypeStart()) return _parseLocalVar();

    final expr = _parseExpression();
    _expectOp(';', 'Point-virgule « ; » attendu à la fin de l’instruction.');
    return Stmt('ExprStmt', line, a: expr);
  }

  Expr _parseExpression() => _parseAssignment();

  Expr _parseAssignment() {
    final left = _parseConditional();
    final t = _peek();
    if (t.type == TokenType.op && _assignOps.contains(t.value)) {
      _advance();
      final value = _parseAssignment();
      if (left.kind != 'Var' && left.kind != 'Index') {
        throw ArduinoError('On ne peut affecter une valeur qu’à une variable ou à une case de tableau.', line: t.line);
      }
      return Expr('Assign', t.line, a: t.value, b: left, c: value);
    }
    return left;
  }

  Expr _parseConditional() {
    final test = _parseBinary(1);
    if (_matchOp('?')) {
      final consequent = _parseAssignment();
      _expectOp(':', 'Deux-points « : » attendu dans l’expression conditionnelle.');
      final alternate = _parseConditional();
      return Expr('Conditional', test.line, a: test, b: consequent, c: alternate);
    }
    return test;
  }

  Expr _parseBinary(int minPrecedence) {
    var left = _parseUnary();
    while (true) {
      final t = _peek();
      if (t.type != TokenType.op) break;
      final precedence = _binaryPrecedence[t.value];
      if (precedence == null || precedence < minPrecedence) break;
      _advance();
      final right = _parseBinary(precedence + 1);
      left = Expr('Binary', t.line, a: t.value, b: left, c: right);
    }
    return left;
  }

  Expr _parseUnary() {
    final t = _peek();
    if (t.type == TokenType.op && const ['!', '-', '+', '~'].contains(t.value)) {
      _advance();
      return Expr('Unary', t.line, a: t.value, b: _parseUnary());
    }
    if (t.type == TokenType.op && (t.value == '++' || t.value == '--')) {
      _advance();
      final arg = _parseUnary();
      if (arg.kind != 'Var' && arg.kind != 'Index') {
        throw ArduinoError('Les opérateurs ++ et -- s’appliquent à une variable.', line: t.line);
      }
      return Expr('Update', t.line, a: t.value, b: arg, c: true);
    }
    return _parsePostfix();
  }

  Expr _parsePostfix() {
    var expr = _parsePrimary();
    while (true) {
      final t = _peek();
      if (t.type != TokenType.op) break;
      if (t.value == '(') {
        _advance();
        final args = _parseArgList();
        _expectOp(')', 'Parenthèse fermante « ) » attendue après les arguments.');
        expr = Expr('Call', t.line, a: expr, b: args);
        continue;
      }
      if (t.value == '.' || t.value == '->') {
        _advance();
        final prop = _expectIdent('J’attendais un nom après le point.');
        expr = Expr('Member', t.line, a: expr, b: prop.value);
        continue;
      }
      if (t.value == '[') {
        _advance();
        final index = _parseExpression();
        _expectOp(']', 'Crochet fermant « ] » attendu.');
        expr = Expr('Index', t.line, a: expr, b: index);
        continue;
      }
      if (t.value == '++' || t.value == '--') {
        if (expr.kind != 'Var' && expr.kind != 'Index') {
          throw ArduinoError('Les opérateurs ++ et -- s’appliquent à une variable.', line: t.line);
        }
        _advance();
        expr = Expr('Update', t.line, a: t.value, b: expr, c: false);
        continue;
      }
      break;
    }
    return expr;
  }

  List<Expr> _parseArgList() {
    final args = <Expr>[];
    if (_isOp(')')) return args;
    do {
      args.add(_parseAssignment());
    } while (_matchOp(','));
    return args;
  }

  Expr _parsePrimary() {
    final t = _advance();
    if (t.type == TokenType.number) return Expr('Number', t.line, a: t.number ?? 0);
    if (t.type == TokenType.string) return Expr('String', t.line, a: t.value);
    if (t.type == TokenType.charLiteral) return Expr('Number', t.line, a: t.value.codeUnitAt(0));
    if (t.type == TokenType.ident) {
      if (t.value == 'true' || t.value == 'false') return Expr('Bool', t.line, a: t.value == 'true');
      if (_builtinTypes.contains(t.value) && _isOp('(')) {
        _advance();
        final inner = _parseExpression();
        _expectOp(')', 'Parenthèse fermante « ) » attendue après la conversion.');
        return Expr('Call', t.line, a: Expr('Var', t.line, a: t.value), b: [inner]);
      }
      return Expr('Var', t.line, a: t.value);
    }
    if (t.type == TokenType.op && t.value == '(') {
      final inner = _parseExpression();
      _expectOp(')', 'Parenthèse fermante « ) » attendue.');
      return inner;
    }
    if (t.type == TokenType.eof) {
      throw ArduinoError('Le programme se termine trop tôt. Il manque probablement une accolade « } ».', line: t.line);
    }
    throw ArduinoError('Je ne comprends pas ${_describe(t)} à cet endroit.', line: t.line);
  }
}

Program parseProgram(String source) {
  if (source.trim().isEmpty) {
    throw const ArduinoError('Le programme est vide. Écris au moins setup() et loop().', line: 1);
  }
  return _Parser(tokenize(source)).parseProgram();
}
