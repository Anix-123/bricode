import { ArduinoError, formatArduinoError } from './errors';
import { parseProgram, type Expr, type FunctionDecl, type GlobalDecl, type Program, type Stmt } from './parser';
import { normalizePin } from './pins';
import type { VirtualBoard } from './virtual-board';

type Value = number | string | boolean | RtArray | RtObject;

class RtArray {
  constructor(public items: Value[]) {}
}

interface RtObject {
  kind: 'object';
  objType: 'serial' | 'servo' | 'lcd';
  servo?: { attachedPin: number | null; angle: number };
  lcd?: { cols: number; rows: number };
}

const STOP = Symbol('bricode-stop');

class ReturnSignal {
  constructor(public value: Value) {}
}
class BreakSignal {}
class ContinueSignal {}

const SERIAL_OBJECT: RtObject = { kind: 'object', objType: 'serial' };

const HIGH = 1;
const LOW = 0;
const INPUT = 0;
const OUTPUT = 1;
const INPUT_PULLUP = 2;

const INTEGER_TYPE = /^(int|long|short|byte|word|char|unsigned|signed|size_t|uint|int8|int16|int32|uint8|uint16|uint32)/;
const NUMBER_TYPE = /^(float|double)$/;

function isObject(value: Value): value is RtObject {
  return typeof value === 'object' && value !== null && !(value instanceof RtArray) && 'objType' in value;
}

function truthy(value: Value): boolean {
  if (typeof value === 'boolean') return value;
  if (typeof value === 'number') return value !== 0;
  return value instanceof RtArray || isObject(value) || value.length > 0;
}

function display(value: Value): string {
  if (typeof value === 'string') return value;
  if (typeof value === 'boolean') return value ? '1' : '0';
  if (typeof value === 'number') {
    if (Number.isInteger(value)) return String(value);
    return value.toFixed(2);
  }
  if (value instanceof RtArray) return `[${value.items.map(display).join(', ')}]`;
  return `[${value.objType}]`;
}

function coerce(typeName: string, value: Value): Value {
  if (value instanceof RtArray || isObject(value)) return value;
  const t = typeName.replace(/\b(const|static)\b/g, '').trim();
  if (INTEGER_TYPE.test(t)) {
    const n = Number(value);
    return Number.isFinite(n) ? Math.trunc(n) : 0;
  }
  if (NUMBER_TYPE.test(t)) {
    const n = Number(value);
    return Number.isFinite(n) ? n : 0;
  }
  if (t === 'bool' || t === 'boolean') return truthy(value);
  if (t === 'String') return display(value);
  return value;
}

class Environment {
  private readonly values = new Map<string, Value>();
  private readonly constants = new Set<string>();
  private readonly types = new Map<string, string>();

  constructor(private readonly parent: Environment | null = null) {}

  declare(name: string, value: Value, isConst: boolean, typeName = ''): void {
    if (this.values.has(name)) {
      throw new ArduinoError(`La variable « ${name} » est déjà déclarée.`, undefined, 'runtime');
    }
    this.values.set(name, coerce(typeName, value));
    if (isConst) this.constants.add(name);
    if (typeName) this.types.set(name, typeName);
  }

  get(name: string): Value | undefined {
    if (this.values.has(name)) return this.values.get(name);
    return this.parent?.get(name);
  }

  assign(name: string, value: Value, line: number): void {
    if (this.values.has(name)) {
      if (this.constants.has(name)) {
        throw new ArduinoError(`Impossible de modifier « ${name} » : c’est une constante.`, line, 'runtime');
      }
      const typeName = this.types.get(name) ?? '';
      this.values.set(name, coerce(typeName, value));
      return;
    }
    if (this.parent) {
      this.parent.assign(name, value, line);
      return;
    }
    throw new ArduinoError(`La variable « ${name} » n’est pas déclarée.`, line, 'runtime');
  }
}

function error(message: string, line: number): ArduinoError {
  return new ArduinoError(message, line, 'runtime');
}

function wait(ms: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

/**
 * Interprète un croquis Arduino (sous-ensemble du C++) et pilote une VirtualBoard.
 * L'exécution est asynchrone pour que l'interface reste réactive pendant delay().
 */
export class Interpreter {
  private readonly root = new Environment(null);
  private stopped = false;
  private ops = 0;
  private cancelDelay: (() => void) | null = null;

  constructor(
    private readonly program: Program,
    private readonly board: VirtualBoard
  ) {}

  /** Arrête l'exécution en cours. Les promesses en attente sont débloquées. */
  stop(): void {
    this.stopped = true;
    const cancel = this.cancelDelay;
    this.cancelDelay = null;
    if (cancel) cancel();
  }

  async run(): Promise<void> {
    try {
      await this.execute();
    } catch (err) {
      if (err === STOP) return;
      if (err instanceof BreakSignal) {
        this.board.stopRun('L’instruction break doit être placée dans une boucle.');
        return;
      }
      if (err instanceof ContinueSignal) {
        this.board.stopRun('L’instruction continue doit être placée dans une boucle.');
        return;
      }
      if (err instanceof ReturnSignal) {
        this.board.stopRun('L’instruction return doit être placée dans une fonction.');
        return;
      }
      this.board.stopRun(formatArduinoError(err));
    }
  }

  private async execute(): Promise<void> {
    this.installConstants();

    for (const global of this.program.globals) {
      await this.declareGlobal(global);
    }

    if (!this.program.functions.has('setup')) {
      throw new ArduinoError('La fonction setup() est manquante. Ajoute void setup() { … } à ton programme.', undefined, 'runtime');
    }
    if (!this.program.functions.has('loop')) {
      throw new ArduinoError('La fonction loop() est manquante. Ajoute void loop() { … } à ton programme.', undefined, 'runtime');
    }

    await this.callFunction('setup', [], 0);

    while (!this.stopped) {
      this.ops = 0;
      await this.callFunction('loop', [], 0);
      // Chaque tour de loop() rend la main au navigateur, même sans delay().
      await this.tick(0, true);
    }
  }

  private installConstants(): void {
    const constants: Array<[string, Value]> = [
      ['HIGH', HIGH],
      ['LOW', LOW],
      ['INPUT', INPUT],
      ['OUTPUT', OUTPUT],
      ['INPUT_PULLUP', INPUT_PULLUP],
      ['LED_BUILTIN', 13],
      ['A0', 14],
      ['A1', 15],
      ['A2', 16],
      ['A3', 17],
      ['A4', 18],
      ['A5', 19],
      ['DEC', 10],
      ['HEX', 16],
      ['BIN', 2],
      ['OCT', 8],
      ['PI', Math.PI]
    ];
    for (const [name, value] of constants) {
      this.root.declare(name, value, true, 'int');
    }
    this.root.declare('Serial', SERIAL_OBJECT, true);
  }

  private async declareGlobal(global: GlobalDecl): Promise<void> {
    let value: Value = 0;

    if (global.varType === 'Servo') {
      value = {
        kind: 'object',
        objType: 'servo',
        servo: { attachedPin: null, angle: 0 }
      };
    } else if (global.varType === 'LiquidCrystal_I2C' || global.varType === 'LiquidCrystal') {
      const args: Value[] = [];
      for (const arg of global.ctorArgs ?? []) args.push(await this.evalExpr(arg, this.root));
      const cols = args.length >= 2 ? Math.trunc(this.num(args[1], global.line)) : 16;
      const rows = args.length >= 3 ? Math.trunc(this.num(args[2], global.line)) : 2;
      value = { kind: 'object', objType: 'lcd', lcd: { cols, rows } };
    } else if (global.array) {
      const items: Value[] = [];
      for (const item of global.array) items.push(await this.evalExpr(item, this.root));
      value = new RtArray(items);
    } else if (global.init) {
      value = await this.evalExpr(global.init, this.root);
    }

    try {
      this.root.declare(global.name, value, global.isConst, global.varType);
    } catch (err) {
      if (err instanceof ArduinoError) throw new ArduinoError(err.message, global.line, 'runtime');
      throw err;
    }
  }

  // ---------------------------------------------------------------------------
  // Vérifications et temporisation
  // ---------------------------------------------------------------------------

  private async tick(line: number, forceYield = false): Promise<void> {
    if (this.stopped) throw STOP;
    if (forceYield) await wait(0);
    this.ops += 1;
    if (this.ops % 2048 === 0) await wait(0);
    if (this.stopped) throw STOP;
    if (this.ops > 250000) {
      throw error('Le programme tourne sans jamais s’arrêter. Ajoute un delay(...) dans la boucle pour laisser respirer la carte.', line);
    }
  }

  private sleep(ms: number): Promise<void> {
    return new Promise((resolve, reject) => {
      if (this.stopped) {
        reject(STOP);
        return;
      }
      const timer = setTimeout(() => {
        this.cancelDelay = null;
        resolve();
      }, ms);
      this.cancelDelay = () => {
        clearTimeout(timer);
        reject(STOP);
      };
    });
  }

  private num(value: Value, line: number): number {
    if (typeof value === 'number') return value;
    if (typeof value === 'boolean') return value ? 1 : 0;
    if (typeof value === 'string') {
      const n = Number(value);
      return Number.isFinite(n) ? n : 0;
    }
    throw error('Une valeur numérique était attendue ici.', line);
  }

  // ---------------------------------------------------------------------------
  // Instructions
  // ---------------------------------------------------------------------------

  private async callFunction(name: string, args: Value[], line: number): Promise<Value> {
    const fn: FunctionDecl | undefined = this.program.functions.get(name);
    if (!fn) {
      throw error(`La fonction ${name}() n’existe pas. Vérifie son nom et ses parenthèses.`, line);
    }
    if (args.length !== fn.params.length) {
      throw error(
        `La fonction ${name}() attend ${fn.params.length} valeur${fn.params.length > 1 ? 's' : ''}, mais tu lui en donnes ${args.length}.`,
        line
      );
    }
    const env = new Environment(this.root);
    fn.params.forEach((param, i) => env.declare(param, args[i], false));
    try {
      await this.execStmt(fn.body, env);
    } catch (signal) {
      if (signal instanceof ReturnSignal) return signal.value;
      throw signal;
    }
    return 0;
  }

  private async execBlock(stmts: Stmt[], parent: Environment): Promise<void> {
    const env = new Environment(parent);
    for (const stmt of stmts) {
      await this.execStmt(stmt, env);
    }
  }

  private async execStmt(stmt: Stmt, env: Environment): Promise<void> {
    switch (stmt.type) {
      case 'Block': {
        await this.execBlock(stmt.body, env);
        return;
      }
      case 'Empty':
        return;
      case 'VarDecl': {
        let value: Value = 0;
        if (stmt.array) {
          const items: Value[] = [];
          for (const item of stmt.array) items.push(await this.evalExpr(item, env));
          value = new RtArray(items);
        } else if (stmt.init) {
          value = await this.evalExpr(stmt.init, env);
        } else if (stmt.varType === 'String') {
          value = '';
        }
        try {
          env.declare(stmt.name, value, stmt.isConst, stmt.varType);
        } catch (err) {
          if (err instanceof ArduinoError) throw error(err.message, stmt.line);
          throw err;
        }
        return;
      }
      case 'ExprStmt': {
        await this.evalExpr(stmt.expr, env);
        return;
      }
      case 'If': {
        if (truthy(await this.evalExpr(stmt.test, env))) {
          await this.execStmt(stmt.then, env);
        } else if (stmt.else) {
          await this.execStmt(stmt.else, env);
        }
        return;
      }
      case 'While': {
        for (;;) {
          await this.tick(stmt.line);
          if (!truthy(await this.evalExpr(stmt.test, env))) break;
          try {
            await this.execStmt(stmt.body, env);
          } catch (signal) {
            if (signal instanceof BreakSignal) break;
            if (!(signal instanceof ContinueSignal)) throw signal;
          }
        }
        return;
      }
      case 'For': {
        const loopEnv = new Environment(env);
        if (stmt.init) await this.execStmt(stmt.init, loopEnv);
        for (;;) {
          await this.tick(stmt.line);
          if (stmt.test && !truthy(await this.evalExpr(stmt.test, loopEnv))) break;
          try {
            await this.execStmt(stmt.body, loopEnv);
          } catch (signal) {
            if (signal instanceof BreakSignal) break;
            if (!(signal instanceof ContinueSignal)) throw signal;
          }
          if (stmt.update) await this.evalExpr(stmt.update, loopEnv);
        }
        return;
      }
      case 'Return': {
        const value = stmt.value ? await this.evalExpr(stmt.value, env) : 0;
        throw new ReturnSignal(value);
      }
      case 'Break':
        throw new BreakSignal();
      case 'Continue':
        throw new ContinueSignal();
      default:
        return;
    }
  }

  // ---------------------------------------------------------------------------
  // Expressions
  // ---------------------------------------------------------------------------

  private async assignTarget(target: Expr, value: Value, env: Environment, line: number): Promise<void> {
    if (target.type === 'Var') {
      env.assign(target.name, value, line);
      return;
    }
    if (target.type === 'Index') {
      const array = await this.evalExpr(target.object, env);
      const index = Math.trunc(this.num(await this.evalExpr(target.index, env), line));
      if (!(array instanceof RtArray)) throw error('Seul un tableau peut être indexé avec [ ].', line);
      if (index < 0 || index >= array.items.length) {
        throw error(`L’indice ${index} est en dehors du tableau (taille ${array.items.length}).`, line);
      }
      array.items[index] = value;
      return;
    }
    throw error('Cette expression ne peut pas recevoir de valeur.', line);
  }

  private async evalExpr(expr: Expr, env: Environment): Promise<Value> {
    switch (expr.type) {
      case 'Number':
        return expr.value;
      case 'String':
        return expr.value;
      case 'Bool':
        return expr.value;
      case 'Var': {
        const value = env.get(expr.name);
        if (value === undefined) {
          throw error(`La variable « ${expr.name} » n’est pas déclarée. Vérifie son orthographe ou ajoute son type devant (int, const int…).`, expr.line);
        }
        return value;
      }
      case 'Unary': {
        const value = await this.evalExpr(expr.arg, env);
        switch (expr.op) {
          case '!':
            return !truthy(value);
          case '-':
            return -this.num(value, expr.line);
          case '+':
            return this.num(value, expr.line);
          case '~':
            return ~Math.trunc(this.num(value, expr.line));
          default:
            return value;
        }
      }
      case 'Update': {
        const oldValue = this.num(await this.evalExpr(expr.arg, env), expr.line);
        const newValue = expr.op === '++' ? oldValue + 1 : oldValue - 1;
        await this.assignTarget(expr.arg, newValue, env, expr.line);
        return expr.prefix ? newValue : oldValue;
      }
      case 'Binary': {
        if (expr.op === '&&') {
          const left = await this.evalExpr(expr.left, env);
          if (!truthy(left)) return false;
          return truthy(await this.evalExpr(expr.right, env));
        }
        if (expr.op === '||') {
          const left = await this.evalExpr(expr.left, env);
          if (truthy(left)) return true;
          return truthy(await this.evalExpr(expr.right, env));
        }
        const left = await this.evalExpr(expr.left, env);
        const right = await this.evalExpr(expr.right, env);
        return this.binary(expr.op, left, right, expr.line);
      }
      case 'Assign': {
        let value: Value;
        if (expr.op === '=') {
          value = await this.evalExpr(expr.value, env);
        } else {
          const oldValue = await this.evalExpr(expr.target, env);
          const rhs = await this.evalExpr(expr.value, env);
          value = this.binary(expr.op.slice(0, -1), oldValue, rhs, expr.line);
        }
        await this.assignTarget(expr.target, value, env, expr.line);
        return value;
      }
      case 'Conditional': {
        const test = await this.evalExpr(expr.test, env);
        return truthy(test)
          ? this.evalExpr(expr.consequent, env)
          : this.evalExpr(expr.alternate, env);
      }
      case 'Member': {
        const object = await this.evalExpr(expr.object, env);
        if (object instanceof RtArray && expr.property === 'length') return object.items.length;
        if (typeof object === 'string' && expr.property === 'length') return object.length;
        throw error(`La propriété « ${expr.property} » ne peut être utilisée que dans un appel, par exemple objet.${expr.property}(...).`, expr.line);
      }
      case 'Index': {
        const object = await this.evalExpr(expr.object, env);
        const index = Math.trunc(this.num(await this.evalExpr(expr.index, env), expr.line));
        if (object instanceof RtArray) {
          if (index < 0 || index >= object.items.length) {
            throw error(`L’indice ${index} est en dehors du tableau (taille ${object.items.length}).`, expr.line);
          }
          return object.items[index];
        }
        if (typeof object === 'string') {
          const chars = Array.from(object);
          if (index < 0 || index >= chars.length) throw error(`L’indice ${index} est en dehors du texte.`, expr.line);
          return chars[index];
        }
        throw error('Seuls les tableaux et les textes peuvent être indexés avec [ ].', expr.line);
      }
      case 'Call': {
        if (expr.callee.type === 'Member') {
          const object = await this.evalExpr(expr.callee.object, env);
          const args: Value[] = [];
          for (const arg of expr.args) args.push(await this.evalExpr(arg, env));
          return this.callMember(object, expr.callee.property, args, expr.line);
        }
        if (expr.callee.type !== 'Var') {
          throw error('Je ne sais pas appeler cette expression.', expr.line);
        }
        const name = expr.callee.name;
        const args: Value[] = [];
        for (const arg of expr.args) args.push(await this.evalExpr(arg, env));
        return this.callByName(name, args, expr.line);
      }
      default:
        throw error('Expression non prise en charge par le simulateur.', 0);
    }
  }

  private binary(op: string, left: Value, right: Value, line: number): Value {
    if (op === '+' && (typeof left === 'string' || typeof right === 'string')) {
      return display(left) + display(right);
    }
    if (op === '==' || op === '!=') {
      let equal: boolean;
      if (typeof left === 'string' && typeof right === 'string') equal = left === right;
      else equal = this.num(left, line) === this.num(right, line);
      return op === '==' ? equal : !equal;
    }
    if (op === '<' || op === '<=' || op === '>' || op === '>=') {
      if (typeof left === 'string' && typeof right === 'string') {
        if (op === '<') return left < right;
        if (op === '<=') return left <= right;
        if (op === '>') return left > right;
        return left >= right;
      }
      const a = this.num(left, line);
      const b = this.num(right, line);
      if (op === '<') return a < b;
      if (op === '<=') return a <= b;
      if (op === '>') return a > b;
      return a >= b;
    }

    const a = this.num(left, line);
    const b = this.num(right, line);
    switch (op) {
      case '+':
        return a + b;
      case '-':
        return a - b;
      case '*':
        return a * b;
      case '/':
        if (b === 0) throw error('Division par zéro. Vérifie le diviseur avant de diviser.', line);
        return Number.isInteger(a) && Number.isInteger(b) ? Math.trunc(a / b) : a / b;
      case '%':
        if (b === 0) throw error('Reste d’une division par zéro impossible.', line);
        return a % b;
      case '&':
        return Math.trunc(a) & Math.trunc(b);
      case '|':
        return Math.trunc(a) | Math.trunc(b);
      case '^':
        return Math.trunc(a) ^ Math.trunc(b);
      case '<<':
        return Math.trunc(a) << Math.trunc(b);
      case '>>':
        return Math.trunc(a) >> Math.trunc(b);
      default:
        throw error(`Opérateur « ${op} » non pris en charge.`, line);
    }
  }

  // ---------------------------------------------------------------------------
  // Fonctions intégrées
  // ---------------------------------------------------------------------------

  private async callByName(name: string, args: Value[], line: number): Promise<Value> {
    const arg = (i: number): Value => {
      if (i >= args.length) throw error(`Il manque un argument pour ${name}().`, line);
      return args[i];
    };
    const n = (i: number): number => this.num(arg(i), line);

    switch (name) {
      case 'pinMode': {
        const pin = normalizePin(n(0));
        this.board.pinMode(pin, Math.trunc(n(1)));
        return 0;
      }
      case 'digitalWrite': {
        const pin = normalizePin(n(0));
        this.board.digitalWrite(pin, truthy(arg(1)));
        return 0;
      }
      case 'digitalRead': {
        return this.board.digitalRead(normalizePin(n(0)));
      }
      case 'analogRead': {
        return this.board.analogRead(normalizePin(n(0)));
      }
      case 'analogWrite': {
        this.board.analogWrite(normalizePin(n(0)), n(1));
        return 0;
      }
      case 'delay': {
        const ms = Math.max(0, Math.min(600000, Math.round(n(0))));
        await this.sleep(ms);
        if (this.stopped) throw STOP;
        this.ops = 0;
        this.board.advanceTime(ms);
        return 0;
      }
      case 'delayMicroseconds': {
        const us = Math.max(0, Math.min(10000, n(0)));
        await this.sleep(Math.max(0, Math.round(us / 1000)));
        if (this.stopped) throw STOP;
        this.board.advanceTime(us / 1000);
        return 0;
      }
      case 'millis':
        return Math.trunc(this.board.getSnapshot().time);
      case 'micros':
        return Math.trunc(this.board.getSnapshot().time * 1000);
      case 'tone': {
        const pin = normalizePin(n(0));
        const frequency = n(1);
        const duration = args.length >= 3 ? n(2) : 0;
        this.board.tone(pin, frequency, duration);
        return 0;
      }
      case 'noTone': {
        this.board.noTone(normalizePin(n(0)));
        return 0;
      }
      case 'map': {
        const value = n(0);
        const inMin = n(1);
        const inMax = n(2);
        const outMin = n(3);
        const outMax = n(4);
        if (inMax === inMin) return outMin;
        return ((value - inMin) * (outMax - outMin)) / (inMax - inMin) + outMin;
      }
      case 'constrain': {
        const value = n(0);
        const low = n(1);
        const high = n(2);
        return Math.max(low, Math.min(high, value));
      }
      case 'min':
        return Math.min(n(0), n(1));
      case 'max':
        return Math.max(n(0), n(1));
      case 'abs':
        return Math.abs(n(0));
      case 'sq':
        return n(0) * n(0);
      case 'sqrt':
        return Math.sqrt(Math.max(0, n(0)));
      case 'pow':
        return Math.pow(n(0), n(1));
      case 'round':
        return Math.round(n(0));
      case 'floor':
        return Math.floor(n(0));
      case 'ceil':
        return Math.ceil(n(0));
      case 'random': {
        if (args.length >= 2) {
          const low = Math.trunc(n(0));
          const high = Math.trunc(n(1));
          return Math.floor(Math.random() * (high - low)) + low;
        }
        return Math.floor(Math.random() * Math.max(1, Math.trunc(n(0))));
      }
      case 'randomSeed':
        return 0;
      case 'String':
        return args.length ? display(arg(0)) : '';
      case 'int':
      case 'long':
      case 'short':
      case 'byte':
      case 'char':
      case 'size_t':
      case 'unsigned':
      case 'word':
        return Math.trunc(n(0));
      case 'float':
      case 'double':
        return n(0);
      case 'bool':
      case 'boolean':
        return truthy(arg(0));
      case 'noInterrupts':
      case 'interrupts':
        return 0;
      default: {
        // Fonction écrite par l'utilisateur.
        if (this.program.functions.has(name)) {
          return this.callFunction(name, args, line);
        }
        throw error(`La fonction ${name}() n’existe pas dans le simulateur. Vérifie son orthographe.`, line);
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Méthodes d'objets : Serial, Servo, LCD
  // ---------------------------------------------------------------------------

  private callMember(object: Value, property: string, args: Value[], line: number): Value {
    // String et tableaux : quelques méthodes utiles.
    if (object instanceof RtArray) {
      if (property === 'length') return object.items.length;
      throw error(`La méthode « ${property} » n’existe pas sur un tableau.`, line);
    }
    if (typeof object === 'string') {
      if (property === 'length') return object.length;
      if (property === 'toUpperCase') return object.toUpperCase();
      if (property === 'toLowerCase') return object.toLowerCase();
      throw error(`La méthode « ${property} » n’existe pas sur un texte.`, line);
    }
    if (!isObject(object)) {
      throw error(`Impossible d’appeler « ${property} » sur cette valeur.`, line);
    }

    const n = (i: number): number => {
      if (i >= args.length) throw error(`Il manque un argument pour ${property}().`, line);
      return this.num(args[i], line);
    };
    const s = (i: number): string => (i < args.length ? display(args[i]) : '');

    if (object.objType === 'serial') {
      switch (property) {
        case 'begin':
        case 'end':
        case 'flush':
          return 0;
        case 'print':
        case 'println': {
          const newline = property === 'println';
          if (args.length === 0) {
            if (newline) this.board.serialPrint('', true);
            return 0;
          }
          let text = this.formatSerial(args[0], args[1]);
          if (args.length > 2) text += this.formatSerial(args[1], args[2]);
          this.board.serialPrint(text, newline);
          return 0;
        }
        case 'write':
          this.board.serialPrint(typeof args[0] === 'number' ? String.fromCharCode(args[0]) : s(0), false);
          return 0;
        case 'available':
          return 0;
        case 'read':
          return -1;
        default:
          throw error(`La méthode Serial.${property}() n’existe pas dans le simulateur.`, line);
      }
    }

    if (object.objType === 'servo' && object.servo) {
      switch (property) {
        case 'attach': {
          const pin = normalizePin(n(0));
          object.servo.attachedPin = pin;
          this.board.servoAttach(pin);
          return 0;
        }
        case 'detach':
          object.servo.attachedPin = null;
          this.board.servoDetach();
          return 0;
        case 'write': {
          const angle = Math.max(0, Math.min(180, Math.round(n(0))));
          if (object.servo.attachedPin !== null) {
            object.servo.angle = angle;
            this.board.servoWrite(angle);
          }
          return 0;
        }
        case 'read':
          return object.servo.angle;
        default:
          throw error(`La méthode Servo.${property}() n’existe pas dans le simulateur.`, line);
      }
    }

    if (object.objType === 'lcd' && object.lcd) {
      switch (property) {
        case 'init':
        case 'begin':
          if (args.length >= 2) {
            object.lcd.cols = Math.trunc(n(0));
            object.lcd.rows = Math.trunc(n(1));
          }
          this.board.lcdInit();
          return 0;
        case 'backlight':
          this.board.lcdBacklight(true);
          return 0;
        case 'noBacklight':
          this.board.lcdBacklight(false);
          return 0;
        case 'clear':
          this.board.lcdClear();
          return 0;
        case 'home':
          this.board.lcdHome();
          return 0;
        case 'setCursor':
          this.board.lcdSetCursor(n(0), n(1));
          return 0;
        case 'print': {
          const text = args.length ? this.formatSerial(args[0], args[1]) : '';
          this.board.lcdPrint(text);
          return 0;
        }
        case 'println': {
          const text = args.length ? this.formatSerial(args[0], args[1]) : '';
          this.board.lcdPrint(text + '\n');
          return 0;
        }
        case 'write':
          this.board.lcdPrint(typeof args[0] === 'number' ? String.fromCharCode(args[0]) : s(0));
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
          throw error(`La méthode LCD.${property}() n’existe pas dans le simulateur.`, line);
      }
    }

    throw error(`La méthode « ${property} » n’existe pas sur cet objet.`, line);
  }

  private formatSerial(value: Value, baseArg?: Value): string {
    if (typeof value === 'number' && baseArg !== undefined) {
      const base = Math.trunc(this.num(baseArg, 0));
      if ([2, 8, 10, 16].includes(base)) return Math.trunc(value).toString(base).toUpperCase();
    }
    return display(value);
  }
}

/** Analyse puis exécute un croquis. La fonction ne rejette jamais : les erreurs vont dans le snapshot. */
export async function runSketch(source: string, board: VirtualBoard): Promise<void> {
  let program: Program;
  try {
    program = parseProgram(source);
  } catch (err) {
    board.stopRun(formatArduinoError(err));
    return;
  }
  const interpreter = new Interpreter(program, board);
  await interpreter.run();
}

export { parseProgram };
