import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'rich_text.dart';

/// Contrôleur de texte qui colore le code Arduino pendant la saisie.
class ArduinoEditingController extends TextEditingController {
  ArduinoEditingController({super.text});

  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) {
    final base = style ?? kMono.copyWith(color: const Color(0xFFF1EDE2), fontSize: 13.5);
    if (text.isEmpty) return TextSpan(style: base, text: '');
    return TextSpan(style: base, children: highlightArduino(text, base));
  }
}

/// Éditeur de code sombre, avec retour à la ligne automatique.
class CodeEditor extends StatelessWidget {
  const CodeEditor({
    super.key,
    required this.controller,
    required this.onChanged,
    this.height = 280,
  });

  final ArduinoEditingController controller;
  final ValueChanged<String> onChanged;
  final double height;

  @override
  Widget build(BuildContext context) {
    final style = kMono.copyWith(color: const Color(0xFFF1EDE2), fontSize: 13.5, height: 1.55);
    return SizedBox(
      height: height,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        maxLines: null,
        expands: true,
        style: style,
        cursorColor: const Color(0xFFFFB38F),
        keyboardType: TextInputType.multiline,
        textCapitalization: TextCapitalization.none,
        autocorrect: false,
        enableSuggestions: false,
        smartDashesType: SmartDashesType.disabled,
        smartQuotesType: SmartQuotesType.disabled,
        scrollPadding: const EdgeInsets.fromLTRB(40, 40, 40, 140),
        decoration: InputDecoration(
          border: InputBorder.none,
          isCollapsed: false,
          contentPadding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
          hintText: '// Écris ton code Arduino ici…',
          hintStyle: kMono.copyWith(color: const Color(0xFF55665F), fontSize: 13.5),
          filled: false,
        ),
      ),
    );
  }
}
