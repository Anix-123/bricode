import { ArduinoError } from './errors';
import { tokenize, type Token } from './lexer';

export type Expr =
  | { type: 'Number'; value: number; line: number }
  | { type: 'String'; value: string; line: number }
  | { type: 'Bool'; value: boolean; line: number }
  | { type: 'Var'; name: string; line: number }
  | { type: 'Unary'; op: string; arg: Expr; line: number }
  | { type: 'Update'; op: '++' | '--'; arg: Expr; prefix: boolean; line: number }
  | { type: 'Binary'; op: string; left: Expr; right: Expr; line: number }
  | { type: 'Assign'; op: string; target: Expr; value: Expr; line: number }
  | { type: 'Conditional'; test: Expr; consequent: Expr; alternate: Expr; line: number }
  | { type: 'Call'; callee: Expr; args: Expr[]; line: number }
  | { type: 'Member'; object: Expr; property: string; line: number }
  | { type: 'Index'; object: Expr; index: Expr; line: number };

export type Stmt =
  | { type: 'Block'; body: Stmt[]; line: number }
  | { type: 'VarDecl'; name: string; varType: string; init: Expr | null; array: Expr[] | null; isConst: boolean; line: number }
  | { type: 'ExprStmt'; expr: Expr; line: number }
  | { type: 'If'; test: Expr; then: Stmt; else: Stmt | null; line: number }
  | { type: 'For'; init: Stmt | null; test: Expr | null; update: Expr | null; body: Stmt; line: number }
  | { type: 'While'; test: Expr; body: Stmt; line: number }
  | { type: 'Return'; value: Expr | null; line: number }
  | { type: 'Break'; line: number }
  | { type: 'Continue'; line: number }
  | { type: 'Empty'; line: number };

export interface FunctionDecl {
  name: string;
  params: string[];
  body: Stmt;
  line: number;
}

export interface GlobalDecl {
  name: string;
  varType: string;
  init: Expr | null;
  array: Expr[] | null;
  ctorArgs: Expr[] | null;
  isConst: boolean;
  line: number;
}

export interface Program {
  globals: GlobalDecl[];
  functions: Map<string, FunctionDecl>;
}

const BUILTIN_TYPES = new Set([
  'void', 'int', 'long', 'short', 'float', 'double', 'bool', 'boolean', 'char', 'byte', 'word', 'String', 'size_t', 'uint8_t', 'uint16_t', 'int8_t', 'int16_t'
]);
const CLASS_TYPES = new Set(['Servo', 'LiquidCrystal_I2C', 'LiquidCrystal']);
const ASSIGN_OPS = new Set(['=', '+=', '-=', '*=', '/=', '%=']);

const BINARY_PRECEDENCE: Record<string, number> = {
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
  '%': 10
};

class Parser {
  private pos = 0;

  constructor(private readonly tokens: Token[]) {}

  private peek(offset = 0): Token {
    return this.tokens[Math.min(this.pos + offset, this.tokens.length - 1)];
  }

  private advance(): Token {
    return this.tokens[this.pos++];
  }

  private isOp(value: string, offset = 0): boolean {
    const t = this.peek(offset);
    return t.type === 'op' && t.value === value;
  }

  private isKeyword(value: string, offset = 0): boolean {
    const t = this.peek(offset);
    return t.type === 'ident' && t.value === value;
  }

  private matchOp(value: string): boolean {
    if (this.isOp(value)) {
      this.advance();
      return true;
    }
    return false;
  }

  private matchKeyword(value: string): boolean {
    if (this.isKeyword(value)) {
      this.advance();
      return true;
    }
    return false;
  }

  private describe(token: Token): string {
    if (token.type === 'eof') return 'la fin du programme';
    if (token.type === 'string') return 'un texte';
    if (token.type === 'char') return 'un caractère';
    return `« ${token.value} »`;
  }

  private expectOp(value: string, message?: string): Token {
    if (!this.isOp(value)) {
      const t = this.peek();
      throw new ArduinoError(message ?? `J’attendais « ${value} » mais j’ai trouvé ${this.describe(t)}.`, t.line);
    }
    return this.advance();
  }

  private expectIdent(message: string): Token {
    const t = this.peek();
    if (t.type !== 'ident') {
      throw new ArduinoError(`${message} J’ai trouvé ${this.describe(t)}.`, t.line);
    }
    return this.advance();
  }

  private isTypeStart(offset = 0): boolean {
    const t = this.peek(offset);
    if (t.type !== 'ident') return false;
    return (
      BUILTIN_TYPES.has(t.value) ||
      CLASS_TYPES.has(t.value) ||
      t.value === 'const' ||
      t.value === 'unsigned' ||
      t.value === 'signed' ||
      t.value === 'static'
    );
  }

  private parseTypeSpec(): { typeName: string; isConst: boolean; isClass: boolean } {
    let isConst = false;
    const parts: string[] = [];
    while (this.peek().type === 'ident' && ['const', 'unsigned', 'signed', 'static'].includes(this.peek().value)) {
      const word = this.advance().value;
      if (word === 'const') isConst = true;
      if (word !== 'const' && word !== 'static') parts.push(word);
    }

    const next = this.peek();
    if (next.type === 'ident' && (next.value === 'long' || next.value === 'short')) {
      parts.push(this.advance().value);
      if (this.isKeyword('long') || this.isKeyword('int')) parts.push(this.advance().value);
    } else {
      if (next.type !== 'ident' || !(BUILTIN_TYPES.has(next.value) || CLASS_TYPES.has(next.value))) {
        throw new ArduinoError(`Type inconnu ${this.describe(next)}.`, next.line);
      }
      parts.push(this.advance().value);
    }

    const typeName = parts.join(' ');
    return { typeName, isConst, isClass: CLASS_TYPES.has(typeName) };
  }

  parseProgram(): Program {
    const globals: GlobalDecl[] = [];
    const functions = new Map<string, FunctionDecl>();

    while (this.peek().type !== 'eof') {
      if (this.matchOp(';')) continue;
      const line = this.peek().line;
      const spec = this.parseTypeSpec();
      const nameTok = this.expectIdent('J’attendais un nom de variable ou de fonction.');
      const name = nameTok.value;

      if (spec.isClass) {
        let ctorArgs: Expr[] = [];
        if (this.matchOp('(')) {
          ctorArgs = this.parseArgList();
          this.expectOp(')', 'Parenthèse fermante « ) » attendue après les paramètres de l’objet.');
        }
        this.expectOp(';', 'Point-virgule « ; » attendu après la déclaration de l’objet.');
        globals.push({ name, varType: spec.typeName, init: null, array: null, ctorArgs, isConst: spec.isConst, line });
        continue;
      }

      if (this.matchOp('(')) {
        const params: string[] = [];
        if (!this.isOp(')')) {
          if (this.isKeyword('void') && this.isOp(')', 1)) {
            this.advance();
          } else {
            do {
              this.parseTypeSpec();
              const param = this.expectIdent('J’attendais un nom de paramètre.');
              // Certains croquis écrivent « int pin[] » : on ignore les crochets.
              if (this.isOp('[') && this.isOp(']', 1)) {
                this.advance();
                this.advance();
              }
              params.push(param.value);
            } while (this.matchOp(','));
          }
        }
        this.expectOp(')', 'Parenthèse fermante « ) » attendue après les paramètres de la fonction.');
        if (this.matchOp(';')) {
          // Prototype de fonction : on l'ignore, la définition viendra plus tard.
          continue;
        }
        const body = this.parseBlock();
        if (functions.has(name)) {
          throw new ArduinoError(`La fonction ${name}() est définie plusieurs fois.`, line);
        }
        functions.set(name, { name, params, body, line });
        continue;
      }

      globals.push(this.parseVarDeclTail(name, spec.typeName, spec.isConst, line, null));
    }

    return { globals, functions };
  }

  private parseVarDeclTail(
    name: string,
    varType: string,
    isConst: boolean,
    line: number,
    ctorArgs: Expr[] | null
  ): GlobalDecl {
    if (this.matchOp('[')) {
      this.expectOp(']', 'Crochet fermant « ] » attendu.');
      this.expectOp('=', 'Un tableau doit être initialisé : int notes[] = { … };');
      this.expectOp('{', 'Accolade ouvrante « { » attendue pour le tableau.');
      const items: Expr[] = [];
      if (!this.isOp('}')) {
        do {
          items.push(this.parseExpression());
        } while (this.matchOp(','));
      }
      this.expectOp('}', 'Accolade fermante « } » attendue pour fermer le tableau.');
      this.expectOp(';', 'Point-virgule « ; » attendu après le tableau.');
      return { name, varType, init: null, array: items, ctorArgs, isConst, line };
    }

    let init: Expr | null = null;
    if (this.matchOp('=')) {
      init = this.parseExpression();
    }
    this.expectOp(';', `Point-virgule « ; » attendu après la déclaration de ${name}.`);
    return { name, varType, init, array: null, ctorArgs, isConst, line };
  }

  private parseBlock(): Stmt {
    const line = this.peek().line;
    this.expectOp('{', 'Accolade ouvrante « { » attendue.');
    const body: Stmt[] = [];
    while (!this.isOp('}') && this.peek().type !== 'eof') {
      body.push(this.parseStatement());
    }
    this.expectOp('}', 'Accolade fermante « } » attendue. Vérifie qu’il y a autant de « { » que de « } »');
    return { type: 'Block', body, line };
  }

  private parseLocalVar(): Stmt {
    const line = this.peek().line;
    const spec = this.parseTypeSpec();
    if (spec.isClass) {
      throw new ArduinoError('Un objet comme Servo ou LiquidCrystal doit être déclaré en dehors des fonctions.', line);
    }
    const nameTok = this.expectIdent('J’attendais un nom de variable.');
    if (this.isOp('[')) {
      this.advance();
      this.expectOp(']', 'Crochet fermant « ] » attendu.');
      this.expectOp('=', 'Un tableau doit être initialisé : int notes[] = { … };');
      this.expectOp('{', 'Accolade ouvrante « { » attendue pour le tableau.');
      const items: Expr[] = [];
      if (!this.isOp('}')) {
        do {
          items.push(this.parseExpression());
        } while (this.matchOp(','));
      }
      this.expectOp('}', 'Accolade fermante « } » attendue pour fermer le tableau.');
      this.expectOp(';', 'Point-virgule « ; » attendu après le tableau.');
      return { type: 'VarDecl', name: nameTok.value, varType: spec.typeName, init: null, array: items, isConst: spec.isConst, line };
    }
    let init: Expr | null = null;
    if (this.matchOp('=')) init = this.parseExpression();
    this.expectOp(';', `Point-virgule « ; » attendu après la déclaration de ${nameTok.value}.`);
    return { type: 'VarDecl', name: nameTok.value, varType: spec.typeName, init, array: null, isConst: spec.isConst, line };
  }

  private parseStatement(): Stmt {
    const line = this.peek().line;

    if (this.isOp('{')) return this.parseBlock();
    if (this.matchOp(';')) return { type: 'Empty', line };

    if (this.isKeyword('if')) {
      this.advance();
      this.expectOp('(', 'Parenthèse ouvrante « ( » attendue après if.');
      const test = this.parseExpression();
      this.expectOp(')', 'Parenthèse fermante « ) » attendue après la condition.');
      const then = this.parseStatement();
      let otherwise: Stmt | null = null;
      if (this.matchKeyword('else')) otherwise = this.parseStatement();
      return { type: 'If', test, then, else: otherwise, line };
    }

    if (this.isKeyword('while')) {
      this.advance();
      this.expectOp('(', 'Parenthèse ouvrante « ( » attendue après while.');
      const test = this.parseExpression();
      this.expectOp(')', 'Parenthèse fermante « ) » attendue après la condition.');
      const body = this.parseStatement();
      return { type: 'While', test, body, line };
    }

    if (this.isKeyword('for')) {
      this.advance();
      this.expectOp('(', 'Parenthèse ouvrante « ( » attendue après for.');
      let init: Stmt | null = null;
      if (this.matchOp(';')) {
        init = null;
      } else if (this.isTypeStart()) {
        init = this.parseLocalVar();
      } else {
        init = { type: 'ExprStmt', expr: this.parseExpression(), line };
        this.expectOp(';', 'Point-virgule « ; » attendu dans la boucle for.');
      }
      let test: Expr | null = null;
      if (!this.isOp(';')) test = this.parseExpression();
      this.expectOp(';', 'Point-virgule « ; » attendu dans la boucle for.');
      let update: Expr | null = null;
      if (!this.isOp(')')) update = this.parseExpression();
      this.expectOp(')', 'Parenthèse fermante « ) » attendue dans la boucle for.');
      const body = this.parseStatement();
      return { type: 'For', init, test, update, body, line };
    }

    if (this.isKeyword('return')) {
      this.advance();
      let value: Expr | null = null;
      if (!this.isOp(';')) value = this.parseExpression();
      this.expectOp(';', 'Point-virgule « ; » attendu après return.');
      return { type: 'Return', value, line };
    }
    if (this.isKeyword('break')) {
      this.advance();
      this.expectOp(';', 'Point-virgule « ; » attendu après break.');
      return { type: 'Break', line };
    }
    if (this.isKeyword('continue')) {
      this.advance();
      this.expectOp(';', 'Point-virgule « ; » attendu après continue.');
      return { type: 'Continue', line };
    }
    if (this.isKeyword('do') || this.isKeyword('switch') || this.isKeyword('goto')) {
      throw new ArduinoError('Cette boucle ou ce test n’est pas disponible dans le simulateur. Utilise if, for ou while.', line);
    }

    if (this.isTypeStart()) return this.parseLocalVar();

    const expr = this.parseExpression();
    this.expectOp(';', 'Point-virgule « ; » attendu à la fin de l’instruction.');
    return { type: 'ExprStmt', expr, line };
  }

  private parseExpression(): Expr {
    return this.parseAssignment();
  }

  private parseAssignment(): Expr {
    const left = this.parseConditional();
    const t = this.peek();
    if (t.type === 'op' && ASSIGN_OPS.has(t.value)) {
      this.advance();
      const value = this.parseAssignment();
      if (left.type !== 'Var' && left.type !== 'Index') {
        throw new ArduinoError('On ne peut affecter une valeur qu’à une variable ou à une case de tableau.', t.line);
      }
      return { type: 'Assign', op: t.value, target: left, value, line: t.line };
    }
    return left;
  }

  private parseConditional(): Expr {
    const test = this.parseBinary(1);
    if (this.matchOp('?')) {
      const consequent = this.parseAssignment();
      this.expectOp(':', 'Deux-points « : » attendu dans l’expression conditionnelle.');
      const alternate = this.parseConditional();
      return { type: 'Conditional', test, consequent, alternate, line: test.line };
    }
    return test;
  }

  private parseBinary(minPrecedence: number): Expr {
    let left = this.parseUnary();
    for (;;) {
      const t = this.peek();
      if (t.type !== 'op') break;
      const precedence = BINARY_PRECEDENCE[t.value];
      if (precedence === undefined || precedence < minPrecedence) break;
      this.advance();
      const right = this.parseBinary(precedence + 1);
      left = { type: 'Binary', op: t.value, left, right, line: t.line };
    }
    return left;
  }

  private parseUnary(): Expr {
    const t = this.peek();
    if (t.type === 'op' && ['!', '-', '+', '~'].includes(t.value)) {
      this.advance();
      return { type: 'Unary', op: t.value, arg: this.parseUnary(), line: t.line };
    }
    if (t.type === 'op' && (t.value === '++' || t.value === '--')) {
      this.advance();
      const arg = this.parseUnary();
      if (arg.type !== 'Var' && arg.type !== 'Index') {
        throw new ArduinoError('Les opérateurs ++ et -- s’appliquent à une variable.', t.line);
      }
      return { type: 'Update', op: t.value, arg, prefix: true, line: t.line };
    }
    return this.parsePostfix();
  }

  private parsePostfix(): Expr {
    let expr = this.parsePrimary();
    for (;;) {
      const t = this.peek();
      if (t.type !== 'op') break;
      if (t.value === '(') {
        this.advance();
        const args = this.parseArgList();
        this.expectOp(')', 'Parenthèse fermante « ) » attendue après les arguments.');
        expr = { type: 'Call', callee: expr, args, line: t.line };
        continue;
      }
      if (t.value === '.' || t.value === '->') {
        this.advance();
        const prop = this.expectIdent('J’attendais un nom après le point.');
        expr = { type: 'Member', object: expr, property: prop.value, line: t.line };
        continue;
      }
      if (t.value === '[') {
        this.advance();
        const index = this.parseExpression();
        this.expectOp(']', 'Crochet fermant « ] » attendu.');
        expr = { type: 'Index', object: expr, index, line: t.line };
        continue;
      }
      if (t.value === '++' || t.value === '--') {
        if (expr.type !== 'Var' && expr.type !== 'Index') {
          throw new ArduinoError('Les opérateurs ++ et -- s’appliquent à une variable.', t.line);
        }
        this.advance();
        expr = { type: 'Update', op: t.value, arg: expr, prefix: false, line: t.line };
        continue;
      }
      break;
    }
    return expr;
  }

  private parseArgList(): Expr[] {
    const args: Expr[] = [];
    if (this.isOp(')')) return args;
    do {
      args.push(this.parseAssignment());
    } while (this.matchOp(','));
    return args;
  }

  private parsePrimary(): Expr {
    const t = this.advance();
    if (t.type === 'number') return { type: 'Number', value: t.num ?? Number(t.value), line: t.line };
    if (t.type === 'string') return { type: 'String', value: t.value, line: t.line };
    if (t.type === 'char') return { type: 'Number', value: t.value.charCodeAt(0), line: t.line };
    if (t.type === 'ident') {
      if (t.value === 'true' || t.value === 'false') return { type: 'Bool', value: t.value === 'true', line: t.line };
      // Conversion explicite : (int) x, (float) x…
      if (BUILTIN_TYPES.has(t.value) && this.isOp('(')) {
        this.advance();
        const inner = this.parseExpression();
        this.expectOp(')', 'Parenthèse fermante « ) » attendue après la conversion.');
        return { type: 'Call', callee: { type: 'Var', name: t.value, line: t.line }, args: [inner], line: t.line };
      }
      return { type: 'Var', name: t.value, line: t.line };
    }
    if (t.type === 'op' && t.value === '(') {
      const inner = this.parseExpression();
      this.expectOp(')', 'Parenthèse fermante « ) » attendue.');
      return inner;
    }
    if (t.type === 'eof') {
      throw new ArduinoError('Le programme se termine trop tôt. Il manque probablement une accolade « } ».', t.line);
    }
    throw new ArduinoError(`Je ne comprends pas ${this.describe(t)} à cet endroit.`, t.line);
  }
}

export function parseProgram(source: string): Program {
  if (!source.trim()) {
    throw new ArduinoError('Le programme est vide. Écris au moins setup() et loop().', 1);
  }
  const tokens = tokenize(source);
  return new Parser(tokens).parseProgram();
}
