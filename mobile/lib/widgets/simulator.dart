import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/curriculum.dart';
import '../engine/pins.dart';
import '../engine/virtual_board.dart';
import '../theme.dart';
import 'arduino_board.dart';

const Map<String, Color> _ledColors = {
  'red': Color(0xFFFF4B3E),
  'yellow': Color(0xFFFFD23F),
  'green': Color(0xFF37D67A),
  'amber': Color(0xFFFF9A2E),
};

String _pinText(SimComponent component) =>
    component.type == 'lcd' ? 'I2C · 0x27' : 'Broche ${pinLabel(component.pin)}';

/// Panneau du simulateur : carte, composants du montage et moniteur série.
class SimulatorPanel extends StatelessWidget {
  const SimulatorPanel({super.key, required this.board, required this.preset});

  final VirtualBoard board;
  final Preset preset;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: board,
      builder: (context, _) {
        final running = board.running;
        final led13 = running ? (board.outputs[13] ?? 0) : 0;
        final status = board.error != null ? 'error' : running ? 'running' : 'idle';
        final statusLabel = board.error != null ? 'Erreur' : running ? 'En cours' : 'À l’arrêt';
        final statusColor = status == 'error'
            ? AppColors.danger
            : status == 'running'
                ? AppColors.teal
                : AppColors.muted;
        final statusBg = status == 'error'
            ? const Color(0xFFFBE3E1)
            : status == 'running'
                ? AppColors.tealSoft
                : AppColors.paper2;

        return PaperCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        EyebrowText('Simulateur', color: AppColors.orangeInk),
                        const SizedBox(height: 4),
                        Text('Montage en direct', style: kDisplay.copyWith(fontSize: 22)),
                      ],
                    ),
                  ),
                  PillTag(label: statusLabel, background: statusBg, foreground: statusColor),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
                decoration: BoxDecoration(
                  color: AppColors.paper,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.line),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: ArduinoBoard(led13: led13, powered: running),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              if (preset.components.isEmpty)
                _EmptyPreset(ledOn: led13 > 0, running: running)
              else
                for (final component in preset.components) ...[
                  _buildPart(component),
                  const SizedBox(height: 10),
                ],
              const SizedBox(height: 4),
              SerialMonitor(board: board),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPart(SimComponent component) {
    switch (component.type) {
      case 'led':
        return _LedPart(component: component, level: board.running ? (board.outputs[normalizePin(component.pin)] ?? 0) : 0);
      case 'button':
        return _ButtonPart(
          component: component,
          pressed: board.buttonStates[component.id] ?? false,
          onChanged: (value) => board.setButton(component.id, value),
        );
      case 'potentiometer':
        return _SliderPart(
          component: component,
          value: board.potValues[component.id] ?? 50,
          icon: Icons.tune_rounded,
          onChanged: (value) => board.setPot(component.id, value),
          knob: true,
        );
      case 'light':
        return _SliderPart(
          component: component,
          value: board.lightValues[component.id] ?? 80,
          icon: Icons.wb_sunny_rounded,
          onChanged: (value) => board.setLight(component.id, value),
          knob: false,
        );
      case 'buzzer':
        return _BuzzerPart(
          component: component,
          playing: board.running && board.buzzerPlaying,
          frequency: board.buzzerFrequency,
        );
      case 'servo':
        return _ServoPart(
          component: component,
          angle: board.servoAngle,
          attachedPin: board.servoAttachedPin,
          running: board.running,
        );
      case 'lcd':
        return _LcdPart(component: component, lcd: board.lcd);
      default:
        return const SizedBox.shrink();
    }
  }
}

class _EmptyPreset extends StatelessWidget {
  const _EmptyPreset({required this.ledOn, required this.running});

  final bool ledOn;
  final bool running;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.paper,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 18,
            height: 18,
            margin: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ledOn ? const Color(0xFFFF8A3D) : const Color(0xFF5E5034),
              boxShadow: ledOn
                  ? const [BoxShadow(color: Color(0x99FF8A3D), blurRadius: 16, spreadRadius: 2)]
                  : null,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('La carte est seule…', style: TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.ink)),
                const SizedBox(height: 3),
                Text(
                  'Ce montage utilise la LED intégrée « L », près de la broche 13. '
                  '${running ? 'Regarde-la clignoter ou changer d’intensité.' : 'Lance le programme pour voir ce qu’elle fait.'}',
                  style: kBody.copyWith(fontSize: 13, color: AppColors.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PartShell extends StatelessWidget {
  const _PartShell({required this.child, this.highlighted = false});

  final Widget child;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: highlighted ? AppColors.orangeSoft.withValues(alpha: 0.55) : AppColors.paper,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: highlighted ? AppColors.orange : AppColors.line),
      ),
      child: child,
    );
  }
}

class _PartInfo extends StatelessWidget {
  const _PartInfo({required this.component, this.pinOverride});

  final SimComponent component;
  final String? pinOverride;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            component.label,
            style: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.ink),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          PillTag(label: pinOverride ?? _pinText(component), background: AppColors.paper2, foreground: AppColors.muted),
        ],
      ),
    );
  }
}

class _Readout extends StatelessWidget {
  const _Readout(this.value, {this.suffix});

  final String value;
  final String? suffix;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(value, style: kMono.copyWith(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.ink)),
        if (suffix != null) Text(suffix!, style: kMono.copyWith(fontSize: 10, color: AppColors.muted)),
      ],
    );
  }
}

class _LedPart extends StatelessWidget {
  const _LedPart({required this.component, required this.level});

  final SimComponent component;
  final int level;

  @override
  Widget build(BuildContext context) {
    final brightness = (level / 255).clamp(0.0, 1.0);
    final color = _ledColors[component.color ?? 'red'] ?? _ledColors['red']!;
    final bulb = Color.lerp(const Color(0xFF3A312C), color, brightness)!;
    return _PartShell(
      highlighted: brightness > 0.05,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: bulb,
              boxShadow: brightness > 0.02
                  ? [
                      BoxShadow(
                        color: color.withValues(alpha: 0.65 * brightness),
                        blurRadius: 20 * brightness + 4,
                        spreadRadius: 2 * brightness,
                      ),
                    ]
                  : null,
            ),
            child: Align(
              alignment: const Alignment(-0.3, -0.35),
              child: Container(
                width: 13,
                height: 9,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.25 + brightness * 0.4),
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          _PartInfo(component: component),
          const SizedBox(width: 8),
          _Readout('${(brightness * 100).round()}', suffix: '%'),
        ],
      ),
    );
  }
}

class _ButtonPart extends StatelessWidget {
  const _ButtonPart({required this.component, required this.pressed, required this.onChanged});

  final SimComponent component;
  final bool pressed;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return _PartShell(
      highlighted: pressed,
      child: Row(
        children: [
          Semantics(
            button: true,
            label: 'Bouton poussoir sur la broche ${pinLabel(component.pin)}. Appuie et maintiens pour fermer le circuit.',
            child: Listener(
              onPointerDown: (_) => onChanged(true),
              onPointerUp: (_) => onChanged(false),
              onPointerCancel: (_) => onChanged(false),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 80),
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: pressed ? AppColors.orange : AppColors.inkSoft,
                  border: Border.all(color: pressed ? AppColors.orangeStrong : AppColors.ink, width: 3),
                  boxShadow: pressed ? null : const [BoxShadow(color: Color(0x33232B27), blurRadius: 8, offset: Offset(0, 3))],
                ),
                child: Center(
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: pressed ? const Color(0xFFFFD9C6) : AppColors.paper,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          _PartInfo(component: component),
          const SizedBox(width: 8),
          Text(
            pressed ? 'Appuyé' : 'Appuie\net maintiens',
            textAlign: TextAlign.right,
            style: TextStyle(
              fontFamily: 'DMSans',
              fontWeight: FontWeight.w700,
              fontSize: 11.5,
              height: 1.25,
              color: pressed ? AppColors.orangeInk : AppColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _SliderPart extends StatelessWidget {
  const _SliderPart({
    required this.component,
    required this.value,
    required this.icon,
    required this.onChanged,
    required this.knob,
  });

  final SimComponent component;
  final double value;
  final IconData icon;
  final ValueChanged<double> onChanged;
  final bool knob;

  @override
  Widget build(BuildContext context) {
    final raw = ((value / 100) * 1023).round();
    return _PartShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: component.type == 'potentiometer' ? AppColors.ink : const Color(0xFFFFE9B8),
                ),
                child: knob
                    ? Transform.rotate(
                        angle: (-135 + value * 2.7) * math.pi / 180,
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: Container(
                            margin: const EdgeInsets.only(top: 7),
                            width: 4,
                            height: 13,
                            decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(3)),
                          ),
                        ),
                      )
                    : const Icon(Icons.wb_sunny_rounded, color: Color(0xFFB97B16), size: 25),
              ),
              const SizedBox(width: 12),
              _PartInfo(component: component),
              const SizedBox(width: 8),
              _Readout('$raw', suffix: '/ 1023'),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              if (component.type == 'light') const Icon(Icons.nightlight_round, size: 13, color: AppColors.muted),
              if (component.type == 'light') const SizedBox(width: 5),
              if (component.type == 'light')
                Text('Lumière ambiante', style: kBody.copyWith(fontSize: 11.5, color: AppColors.muted))
              else
                Text('Tourne le bouton', style: kBody.copyWith(fontSize: 11.5, color: AppColors.muted)),
              const Spacer(),
              if (component.type == 'light') ...[
                Text('Pleine lumière', style: kBody.copyWith(fontSize: 11.5, color: AppColors.muted)),
                const SizedBox(width: 5),
                const Icon(Icons.wb_sunny_outlined, size: 13, color: AppColors.muted),
              ],
            ],
          ),
          Slider(
            value: value.clamp(0, 100),
            min: 0,
            max: 100,
            divisions: 100,
            label: '${value.round()} %',
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _BuzzerPart extends StatelessWidget {
  const _BuzzerPart({required this.component, required this.playing, required this.frequency});

  final SimComponent component;
  final bool playing;
  final double frequency;

  @override
  Widget build(BuildContext context) {
    return _PartShell(
      highlighted: playing,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF1B2421),
              boxShadow: playing
                  ? const [BoxShadow(color: Color(0x66FFD23F), blurRadius: 16, spreadRadius: 2)]
                  : null,
            ),
            child: Center(
              child: Container(
                width: 13,
                height: 13,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: playing ? const Color(0xFFFFD23F) : const Color(0xFF3B4A44),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          _PartInfo(component: component),
          const SizedBox(width: 8),
          playing ? _Readout('${frequency.round()}', suffix: 'Hz') : const _Readout('Silence'),
        ],
      ),
    );
  }
}

class _ServoPart extends StatelessWidget {
  const _ServoPart({required this.component, required this.angle, required this.attachedPin, required this.running});

  final SimComponent component;
  final int angle;
  final int? attachedPin;
  final bool running;

  @override
  Widget build(BuildContext context) {
    final attached = running && attachedPin != null;
    return _PartShell(
      child: Row(
        children: [
          SizedBox(
            width: 52,
            height: 44,
            child: CustomPaint(painter: _ServoPainter(angle: angle)),
          ),
          const SizedBox(width: 10),
          _PartInfo(
            component: component,
            pinOverride: attached ? 'Broche ${pinLabel(attachedPin!)}' : _pinText(component),
          ),
          const SizedBox(width: 8),
          attached ? _Readout('$angle°', suffix: '/ 180°') : const _Readout('Non', suffix: 'attaché'),
        ],
      ),
    );
  }
}

class _ServoPainter extends CustomPainter {
  _ServoPainter({required this.angle});
  final int angle;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final body = RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.18, h * 0.36, w * 0.64, h * 0.56), const Radius.circular(6));
    final blue = Paint()..color = const Color(0xFF3F6FD8);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.06, h * 0.5, w * 0.16, h * 0.28), const Radius.circular(3)), blue);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.78, h * 0.5, w * 0.16, h * 0.28), const Radius.circular(3)), blue);
    canvas.drawRRect(body, blue);
    final center = Offset(w * 0.5, h * 0.46);
    canvas.drawCircle(center, h * 0.2, Paint()..color = const Color(0xFF2D53AB));
    final armAngle = (angle - 95) * math.pi / 180;
    final end = center - Offset(math.cos(armAngle), -math.sin(armAngle)) * (h * 0.38);
    canvas.drawLine(
      center,
      end,
      Paint()
        ..color = const Color(0xFFF7F3E8)
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(end, 3.6, Paint()..color = const Color(0xFFFF6B35));
    canvas.drawCircle(center, 4.5, Paint()..color = const Color(0xFFF7F3E8));
    canvas.drawCircle(center, 2.4, Paint()..color = const Color(0xFFFF6B35));
  }

  @override
  bool shouldRepaint(covariant _ServoPainter oldDelegate) => oldDelegate.angle != angle;
}

class _LcdPart extends StatelessWidget {
  const _LcdPart({required this.component, required this.lcd});

  final SimComponent component;
  final LcdState? lcd;

  @override
  Widget build(BuildContext context) {
    final screen = lcd;
    if (screen == null) return const SizedBox.shrink();
    final lit = screen.backlight;
    final textColor = lit ? const Color(0xFF11261B) : const Color(0xFF7E968B);
    return _PartShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            image: true,
            label: 'Écran LCD : ${screen.lines.map((line) => line.trim()).join(', ')}',
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: lit ? const Color(0xFF9FD8AE) : const Color(0xFF33463D),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF1E2B24), width: 2),
                boxShadow: lit
                    ? const [BoxShadow(color: Color(0x4D37D67A), blurRadius: 14, spreadRadius: 1)]
                    : null,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final line in screen.lines)
                    Text(
                      line.padRight(screen.cols, ' ').substring(0, screen.cols),
                      maxLines: 1,
                      softWrap: false,
                      style: kMono.copyWith(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        height: 1.45,
                        letterSpacing: 1.1,
                        color: textColor,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  component.label,
                  style: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.ink),
                ),
              ),
              PillTag(label: _pinText(component), background: AppColors.paper2, foreground: AppColors.muted),
            ],
          ),
        ],
      ),
    );
  }
}

/// Moniteur série : sortie texte du programme.
class SerialMonitor extends StatefulWidget {
  const SerialMonitor({super.key, required this.board});

  final VirtualBoard board;

  @override
  State<SerialMonitor> createState() => _SerialMonitorState();
}

class _SerialMonitorState extends State<SerialMonitor> {
  final ScrollController _scroll = ScrollController();
  int _lastCount = -1;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lines = widget.board.serialLines;
    if (lines.length != _lastCount) {
      _lastCount = lines.length;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients) return;
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      });
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        color: AppColors.codeBg,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 8),
              child: Row(
                children: [
                  const Icon(Icons.terminal_rounded, size: 16, color: Color(0xFFFFB38F)),
                  const SizedBox(width: 7),
                  const Expanded(
                    child: Text(
                      'Moniteur série',
                      style: TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 13.5, color: Color(0xFFF1EDE2)),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: lines.isEmpty ? null : widget.board.clearSerial,
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFFB9C7C0),
                      disabledForegroundColor: const Color(0xFF55665F),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      minimumSize: const Size(0, 32),
                      textStyle: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w600, fontSize: 12),
                    ),
                    icon: const Icon(Icons.delete_outline_rounded, size: 15),
                    label: const Text('Effacer'),
                  ),
                ],
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 64, maxHeight: 170),
              child: lines.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
                      child: Text.rich(
                        TextSpan(
                          style: kMono.copyWith(fontSize: 12.5, color: const Color(0xFF9BA9A2)),
                          children: const [
                            TextSpan(text: '› ', style: TextStyle(color: Color(0xFFFF8A5C))),
                            TextSpan(text: 'Envoie un message avec '),
                            TextSpan(text: 'Serial.println("Bonjour");', style: TextStyle(color: Color(0xFFF6C177))),
                            TextSpan(text: ' pour le voir ici.'),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: _scroll,
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                      itemCount: lines.length,
                      itemBuilder: (context, index) {
                        final no = (index + 1).toString().padLeft(2, '0');
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 26,
                                child: Text(no, style: kMono.copyWith(fontSize: 12.5, color: const Color(0xFF55665F))),
                              ),
                              Expanded(
                                child: Text(
                                  lines[index].isEmpty ? ' ' : lines[index],
                                  style: kMono.copyWith(fontSize: 12.5, color: const Color(0xFFE7EFE9)),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: const BoxDecoration(
                color: Color(0xFF0D1512),
                border: Border(top: BorderSide(color: Color(0xFF22302B))),
              ),
              child: Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(color: Color(0xFF37D67A), shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 6),
                  Text('9600 bauds', style: kMono.copyWith(fontSize: 11, color: const Color(0xFF9BA9A2))),
                  const Spacer(),
                  Text(
                    '${lines.length} ligne${lines.length > 1 ? 's' : ''}',
                    style: kMono.copyWith(fontSize: 11, color: const Color(0xFF9BA9A2)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
