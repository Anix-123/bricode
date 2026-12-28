import 'errors.dart';

enum TokenType { number, string, charLiteral, ident, op, eof }

class Token {
  final TokenType type;
  final String value;
  final int line;
  final num? number;

  const Token(this.type, this.value, this.line, {this.number});

  @override
  String toString() => '$type($value)@$line';
}

const List<String> _operators = [
  '==', '!=', '<=', '>=', '&&', '||', '++', '--', '+=', '-=', '*=', '/=', '%=', '<<', '>>',
  '=', '<', '>', '+', '-', '*', '/', '%', '!', '&', '|', '^', '~', '?', ':', ';', ',', '.', '(', ')', '{', '}', '[', ']'
];

(String, Map<String, String>) _preprocess(String source) {
  final macros = <String, String>{};
  final lines = source.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');
  final out = <String>[];
  final defineRe = RegExp(r'^#define\s+([A-Za-z_]\w*)\s+(.+)$');
  for (final line in lines) {
    final trimmed = line.trim();
    if (!trimmed.startsWith('#')) {
      out.add(line);
      continue;
    }
    final define = defineRe.firstMatch(trimmed);
    if (define != null && !define.group(1)!.startsWith('__')) {
      macros[define.group(1)!] = define.group(2)!.trim();
    }
    // #include, #define et autres directives sont ignorés par le simulateur.
    out.add('');
  }
  return (out.join('\n'), macros);
}

bool _isDigit(int c) => c >= 48 && c <= 57;
bool _isAlpha(int c) => (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || c == 95;
bool _isIdentPart(int c) => _isAlpha(c) || _isDigit(c);

class _Scanner {
  int pos = 0;
  int line;

  _Scanner(this.source, this.macros, this.startLine, [this.depth = 0]) : line = startLine;

  final String source;
  final Map<String, String> macros;
  final int startLine;
  final int depth;

  List<Token> tokenize() {
    final tokens = <Token>[];
    final len = source.length;
    while (pos < len) {
      final c = source.codeUnitAt(pos);

      if (c == 32 || c == 9 || c == 13) {
        pos++;
        continue;
      }
      if (c == 10) {
        line++;
        pos++;
        continue;
      }

      if (c == 47 && pos + 1 < len && source.codeUnitAt(pos + 1) == 47) {
        while (pos < len && source.codeUnitAt(pos) != 10) {
          pos++;
        }
        continue;
      }

      if (c == 47 && pos + 1 < len && source.codeUnitAt(pos + 1) == 42) {
        final start = line;
        pos += 2;
        var closed = false;
        while (pos < len) {
          if (source.codeUnitAt(pos) == 42 && pos + 1 < len && source.codeUnitAt(pos + 1) == 47) {
            pos += 2;
            closed = true;
            break;
          }
          if (source.codeUnitAt(pos) == 10) line++;
          pos++;
        }
        if (!closed) throw ArduinoError('Commentaire /* … */ non fermé.', line: start);
        continue;
      }

      if (c == 34 || c == 39) {
        final quote = c;
        final start = line;
        pos++;
        final buffer = StringBuffer();
        var closed = false;
        while (pos < len) {
          final ch = source.codeUnitAt(pos);
          if (ch == 92) {
            if (pos + 1 < len) {
              final next = source[pos + 1];
              const escapes = {'n': '\n', 't': '\t', 'r': '\r', '\\': '\\', '"': '"', "'": "'", '0': '\u0000'};
              buffer.write(escapes[next] ?? next);
              pos += 2;
            } else {
              pos++;
            }
            continue;
          }
          if (ch == quote) {
            pos++;
            closed = true;
            break;
          }
          if (ch == 10) break;
          buffer.writeCharCode(ch);
          pos++;
        }
        if (!closed) {
          throw ArduinoError(
            quote == 34 ? 'Texte entre guillemets non fermé.' : 'Caractère entre apostrophes non fermé.',
            line: start,
          );
        }
        final value = buffer.toString();
        if (quote == 39 && value.isEmpty) {
          throw ArduinoError('Un caractère ne peut pas être vide.', line: start);
        }
        tokens.add(Token(quote == 34 ? TokenType.string : TokenType.charLiteral, value, start));
        continue;
      }

      if (_isDigit(c) || (c == 46 && pos + 1 < len && _isDigit(source.codeUnitAt(pos + 1)))) {
        final start = line;
        final rest = source.substring(pos);
        final hex = RegExp(r'^0[xX][0-9a-fA-F]+').firstMatch(rest);
        final dec = RegExp(r'^(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?').firstMatch(rest);
        final raw = hex?.group(0) ?? dec?.group(0) ?? '0';
        pos += raw.length;
        final num number;
        if (hex != null) {
          number = int.parse(raw.substring(2), radix: 16);
        } else if (raw.contains('.') || raw.contains('e') || raw.contains('E')) {
          number = double.parse(raw);
        } else {
          number = int.parse(raw);
        }
        tokens.add(Token(TokenType.number, raw, start, number: number));
        continue;
      }

      if (_isAlpha(c)) {
        final start = line;
        final begin = pos;
        pos++;
        while (pos < len && _isIdentPart(source.codeUnitAt(pos))) {
          pos++;
        }
        final name = source.substring(begin, pos);
        final macro = macros[name];
        final followedByParen = pos < len && source.codeUnitAt(pos) == 40;
        if (macro != null && depth < 8 && !followedByParen) {
          tokens.addAll(_Scanner(macro, macros, start, depth + 1).tokenize());
        } else {
          tokens.add(Token(TokenType.ident, name, start));
        }
        continue;
      }

      String? op;
      if (pos + 1 < len) {
        final two = source.substring(pos, pos + 2);
        if (_operators.contains(two)) op = two;
      }
      if (op == null) {
        final one = source[pos];
        if (_operators.contains(one)) op = one;
      }
      if (op != null) {
        tokens.add(Token(TokenType.op, op, line));
        pos += op.length;
        continue;
      }

      throw ArduinoError('Caractère inattendu « ${source[pos]} ».', line: line);
    }
    tokens.add(Token(TokenType.eof, '', line));
    return tokens;
  }
}

List<Token> tokenize(String source) {
  final (clean, macros) = _preprocess(source);
  return _Scanner(clean, macros, 1).tokenize();
}
