import { ArduinoError } from './errors';

export type TokenType = 'number' | 'string' | 'char' | 'ident' | 'op' | 'eof';

export interface Token {
  type: TokenType;
  value: string;
  num?: number;
  line: number;
}

const OPERATORS = [
  '==', '!=', '<=', '>=', '&&', '||', '++', '--', '+=', '-=', '*=', '/=', '%=', '<<', '>>',
  '=', '<', '>', '+', '-', '*', '/', '%', '!', '&', '|', '^', '~', '?', ':', ';', ',', '.', '(', ')', '{', '}', '[', ']'
];

function preprocess(source: string): { source: string; macros: Map<string, string> } {
  const macros = new Map<string, string>();
  const lines = source.replace(/\r\n?/g, '\n').split('\n').map((line) => {
    const trimmed = line.trim();
    if (!trimmed.startsWith('#')) return line;
    const define = /^#define\s+([A-Za-z_]\w*)\s+(.+)$/.exec(trimmed);
    if (define && !define[1].startsWith('__')) {
      macros.set(define[1], define[2].trim());
    }
    // #include, #define et autres directives sont ignorés par le simulateur.
    return '';
  });
  return { source: lines.join('\n'), macros };
}

class Scanner {
  pos = 0;
  line: number;

  constructor(
    private readonly src: string,
    private readonly macros: Map<string, string>,
    startLine: number,
    private readonly depth = 0
  ) {
    this.line = startLine;
  }

  tokenize(): Token[] {
    const tokens: Token[] = [];
    while (this.pos < this.src.length) {
      const ch = this.src[this.pos];

      if (ch === ' ' || ch === '\t' || ch === '\r') {
        this.pos++;
        continue;
      }
      if (ch === '\n') {
        this.line++;
        this.pos++;
        continue;
      }

      if (ch === '/' && this.src[this.pos + 1] === '/') {
        while (this.pos < this.src.length && this.src[this.pos] !== '\n') this.pos++;
        continue;
      }
      if (ch === '/' && this.src[this.pos + 1] === '*') {
        const start = this.line;
        this.pos += 2;
        let closed = false;
        while (this.pos < this.src.length) {
          if (this.src[this.pos] === '*' && this.src[this.pos + 1] === '/') {
            this.pos += 2;
            closed = true;
            break;
          }
          if (this.src[this.pos] === '\n') this.line++;
          this.pos++;
        }
        if (!closed) throw new ArduinoError('Commentaire /* … */ non fermé.', start);
        continue;
      }

      if (ch === '"' || ch === "'") {
        const quote = ch;
        const start = this.line;
        this.pos++;
        let value = '';
        let closed = false;
        while (this.pos < this.src.length) {
          const c = this.src[this.pos];
          if (c === '\\') {
            const next = this.src[this.pos + 1];
            const escapes: Record<string, string> = { n: '\n', t: '\t', r: '\r', '\\': '\\', '"': '"', "'": "'", '0': '\0' };
            value += escapes[next] ?? next ?? '';
            this.pos += 2;
            continue;
          }
          if (c === quote) {
            this.pos++;
            closed = true;
            break;
          }
          if (c === '\n') break;
          value += c;
          this.pos++;
        }
        if (!closed) {
          throw new ArduinoError(
            quote === '"' ? 'Texte entre guillemets non fermé.' : 'Caractère entre apostrophes non fermé.',
            start
          );
        }
        tokens.push({ type: quote === '"' ? 'string' : 'char', value, line: start });
        if (quote === "'" && value.length === 0) {
          throw new ArduinoError('Un caractère ne peut pas être vide.', start);
        }
        continue;
      }

      if (/[0-9]/.test(ch)) {
        const start = this.line;
        const rest = this.src.slice(this.pos);
        const hex = /^0[xX][0-9a-fA-F]+/.exec(rest);
        const dec = /^(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?/.exec(rest);
        const raw = hex ? hex[0] : dec ? dec[0] : '0';
        this.pos += raw.length;
        const num = hex ? parseInt(raw, 16) : Number(raw);
        tokens.push({ type: 'number', value: raw, num, line: start });
        continue;
      }

      if (/[A-Za-z_]/.test(ch)) {
        const start = this.line;
        const match = /^[A-Za-z_]\w*/.exec(this.src.slice(this.pos))!;
        const name = match[0];
        this.pos += name.length;
        const macro = this.macros.get(name);
        if (macro !== undefined && this.depth < 8 && this.src[this.pos] !== '(') {
          const expanded = new Scanner(macro, this.macros, start, this.depth + 1).tokenize();
          tokens.push(...expanded);
        } else {
          tokens.push({ type: 'ident', value: name, line: start });
        }
        continue;
      }

      const two = this.src.slice(this.pos, this.pos + 2);
      const three = this.src.slice(this.pos, this.pos + 3);
      const op = OPERATORS.includes(three) ? three : OPERATORS.includes(two) ? two : OPERATORS.includes(ch) ? ch : null;
      if (op) {
        tokens.push({ type: 'op', value: op, line: this.line });
        this.pos += op.length;
        continue;
      }

      throw new ArduinoError(`Caractère inattendu « ${ch} ».`, this.line);
    }
    tokens.push({ type: 'eof', value: '', line: this.line });
    return tokens;
  }
}

export function tokenize(source: string): Token[] {
  const { source: clean, macros } = preprocess(source);
  return new Scanner(clean, macros, 1).tokenize();
}
