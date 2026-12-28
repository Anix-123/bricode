import 'package:material_ui/material_ui.dart';

import '../theme.dart';

final RegExp _richPattern = RegExp(r'(\*\*[^*]+\*\*|`[^`]+`)');

/// Texte enrichi : **gras** et `code` en ligne.
Widget richText(
  String text,
  TextStyle style, {
  Color? codeColor,
  Color? codeBackground,
  int? maxLines,
}) {
  final spans = <InlineSpan>[];
  var lastIndex = 0;
  for (final match in _richPattern.allMatches(text)) {
    if (match.start > lastIndex) {
      spans.add(TextSpan(text: text.substring(lastIndex, match.start)));
    }
    final token = match.group(0)!;
    if (token.startsWith('**')) {
      spans.add(TextSpan(
        text: token.substring(2, token.length - 2),
        style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink),
      ));
    } else {
      spans.add(TextSpan(
        text: ' ${token.substring(1, token.length - 1)} ',
        style: TextStyle(
          fontFamily: 'JetBrainsMono',
          fontSize: (style.fontSize ?? 15) - 1.5,
          fontWeight: FontWeight.w600,
          color: codeColor ?? AppColors.orangeInk,
          backgroundColor: codeBackground ?? const Color(0xFFFFE9DC),
        ),
      ));
    }
    lastIndex = match.end;
  }
  if (lastIndex < text.length) spans.add(TextSpan(text: text.substring(lastIndex)));
  return Text.rich(TextSpan(style: style, children: spans), maxLines: maxLines, overflow: maxLines != null ? TextOverflow.ellipsis : null);
}

/// Coloration syntaxique Arduino, partagée par l'éditeur et les blocs de code.
final RegExp _tokenPattern = RegExp(
  r'(\/\/[^\n]*|\/\*[\s\S]*?\*\/|#[^\n]*|"(?:\\.|[^"\\])*"|'
  r"'(?:\\.|[^'\\])*'|"
  r'\b(?:void|int|long|short|byte|word|unsigned|const|static|float|double|char|bool|boolean|String|if|else|for|while|do|return|break|continue|switch|case|default|true|false|struct|class|new|delete|sizeof)\b|'
  r'\b(?:HIGH|LOW|OUTPUT|INPUT|INPUT_PULLUP|LED_BUILTIN|A[0-5]|PI)\b|'
  r'\b(?:Servo|LiquidCrystal_I2C|LiquidCrystal|Serial)\b|'
  r'\b(?:pinMode|digitalWrite|digitalRead|analogRead|analogWrite|delay|delayMicroseconds|millis|micros|tone|noTone|map|constrain|min|max|abs|sq|sqrt|pow|round|floor|ceil|random|randomSeed|attach|detach|write|read|print|println|begin|backlight|noBacklight|clear|home|setCursor|setup|loop)\b|'
  r'\b\d+(?:\.\d+)?\b)',
);

const Set<String> _controlWords = {
  'void', 'int', 'long', 'short', 'byte', 'word', 'unsigned', 'const', 'static', 'float', 'double', 'char', 'bool', 'boolean',
  'String', 'if', 'else', 'for', 'while', 'do', 'return', 'break', 'continue', 'switch', 'case', 'default', 'true', 'false',
  'struct', 'class', 'new', 'delete', 'sizeof',
};

const Set<String> _builtinConstants = {
  'HIGH', 'LOW', 'OUTPUT', 'INPUT', 'INPUT_PULLUP', 'LED_BUILTIN', 'A0', 'A1', 'A2', 'A3', 'A4', 'A5', 'PI',
};

const Set<String> _objects = {'Servo', 'LiquidCrystal_I2C', 'LiquidCrystal', 'Serial'};

const Set<String> _calls = {
  'pinMode', 'digitalWrite', 'digitalRead', 'analogRead', 'analogWrite', 'delay', 'delayMicroseconds', 'millis', 'micros',
  'tone', 'noTone', 'map', 'constrain', 'min', 'max', 'abs', 'sq', 'sqrt', 'pow', 'round', 'floor', 'ceil', 'random',
  'randomSeed', 'attach', 'detach', 'write', 'read', 'print', 'println', 'begin', 'backlight', 'noBacklight', 'clear',
  'home', 'setCursor', 'setup', 'loop',
};

List<TextSpan> highlightArduino(String source, TextStyle base, {bool dark = true}) {
  final comment = dark ? const Color(0xFF7E9389) : const Color(0xFF68736C);
  final string = dark ? const Color(0xFFF6C177) : const Color(0xFF9A4B12);
  final keyword = dark ? const Color(0xFFFF9E7A) : const Color(0xFFC2481A);
  final number = dark ? const Color(0xFF9ED4FF) : const Color(0xFF2E5FA3);
  final object = dark ? const Color(0xFF8FE0D6) : const Color(0xFF0D6256);
  final call = dark ? const Color(0xFFFFD27A) : const Color(0xFF7A560B);
  final preprocessor = dark ? const Color(0xFFC5A8FF) : const Color(0xFF5C2D82);

  final spans = <TextSpan>[];
  var last = 0;
  for (final match in _tokenPattern.allMatches(source)) {
    if (match.start > last) {
      spans.add(TextSpan(text: source.substring(last, match.start), style: base));
    }
    final token = match.group(0)!;
    Color color = base.color ?? AppColors.codeBg;
    FontWeight weight = FontWeight.w400;
    FontStyle fontStyle = FontStyle.normal;
    if (token.startsWith('//') || token.startsWith('/*')) {
      color = comment;
      fontStyle = FontStyle.italic;
    } else if (token.startsWith('#')) {
      color = preprocessor;
    } else if (token.startsWith('"') || token.startsWith("'")) {
      color = string;
    } else if (RegExp(r'^\d').hasMatch(token)) {
      color = number;
    } else if (_controlWords.contains(token)) {
      color = keyword;
      weight = FontWeight.w600;
    } else if (_builtinConstants.contains(token)) {
      color = number;
    } else if (_objects.contains(token)) {
      color = object;
      weight = FontWeight.w600;
    } else if (_calls.contains(token)) {
      color = call;
    }
    spans.add(TextSpan(text: token, style: base.copyWith(color: color, fontWeight: weight, fontStyle: fontStyle)));
    last = match.end;
  }
  if (last < source.length) {
    spans.add(TextSpan(text: source.substring(last), style: base));
  }
  return spans;
}

/// Bloc de code sombre avec en-tête de fichier.
class CodeBlock extends StatelessWidget {
  const CodeBlock({super.key, required this.code, this.filename = 'croquis.ino', this.maxHeight, this.footer});

  final String code;
  final String filename;
  final double? maxHeight;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final codeStyle = kMono.copyWith(color: const Color(0xFFF1EDE2), fontSize: 13);
    final body = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SelectableText.rich(
        TextSpan(children: highlightArduino(code, codeStyle)),
        style: codeStyle,
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Container(
        color: AppColors.codeBg,
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                color: Color(0xFF0D1512),
                border: Border(bottom: BorderSide(color: Color(0xFF22302B))),
              ),
              child: Row(
                children: [
                  const _Dots(),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      filename,
                      style: kMono.copyWith(color: const Color(0xFF9BA9A2), fontSize: 12),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: 0, maxHeight: maxHeight ?? double.infinity),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: body,
              ),
            ),
            if (footer != null)
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                decoration: const BoxDecoration(
                  color: Color(0xFF0D1512),
                  border: Border(top: BorderSide(color: Color(0xFF22302B))),
                ),
                child: footer,
              ),
          ],
        ),
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: const [
        _Dot(Color(0xFFFF6B35)),
        SizedBox(width: 6),
        _Dot(Color(0xFFF4B942)),
        SizedBox(width: 6),
        _Dot(Color(0xFF1D9A8A)),
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.color);
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}
