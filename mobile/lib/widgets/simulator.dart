import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../data/curriculum.dart';
import '../engine/components.dart';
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

const List<Color> _pinColors = [
  Color(0xFF2563EB),
  Color(0xFF0E9F9A),
  Color(0xFF7C3AED),
  Color(0xFFDB2777),
  Color(0xFFB45309),
  Color(0xFF16A34A),
  Color(0xFF0891B2),
  Color(0xFF9333EA),
  Color(0xFFBE123C),
  Color(0xFF4D7C0F),
];

Color boardWireColor(String pin) {
  if (pin == 'GND') return const Color(0xFF2C3A35);
  if (pin == '5V') return const Color(0xFFE04A3A);
  if (pin == '3V3') return const Color(0xFFEF8A2B);
  final n = normalizePin(pin);
  if (n >= 14) return const Color(0xFF0F766E);
  return _pinColors[n.abs() % _pinColors.length];
}

Color wireColor(Wire wire) {
  if (wire.from.isBoard) return boardWireColor(wire.from.pin!);
  if (wire.to.isBoard) return boardWireColor(wire.to.pin!);
  return const Color(0xFF64748B);
}

/// Couleur d'état d'une broche de la carte, à la manière de Wokwi :
/// rouge HIGH, bleu LOW, orange PWM, rouge pour l'alimentation et sombre pour GND.
Color? boardPinStateColor(String pin, bool running, VirtualBoard board) {
  if (!running) return null;
  if (pin == '5V' || pin == '3V3') return const Color(0xFFE04A3A);
  if (pin == 'GND') return const Color(0xFF33413D);
  final number = normalizePin(pin);
  final mode = board.pinModes[number];
  if (mode == 1) {
    final output = board.outputs[number] ?? 0;
    if (output >= 250) return const Color(0xFFFF4B3E);
    if (output <= 0) return const Color(0xFF2F6FED);
    return const Color(0xFFFF9A2E);
  }
  if (mode == 2) return const Color(0xFFFF4B3E);
  return null;
}

Path _dashedPath(Path source, {double dash = 7, double gap = 5}) {
  final result = Path();
  for (final metric in source.computeMetrics()) {
    var distance = 0.0;
    while (distance < metric.length) {
      final next = math.min(distance + dash, metric.length);
      result.addPath(metric.extractPath(distance, next), Offset.zero);
      distance = next + gap;
    }
  }
  return result;
}

String partPinText(SimComponent component, List<Wire> wires) {
  if (component.type == 'lcd') {
    final wired = wires.any((wire) => wire.from.part == component.id || wire.to.part == component.id);
    return wired ? 'I2C · A4 / A5' : 'Non relié';
  }
  if (component.type == 'resistor') return '220 Ω';
  const main = {
    'led': 'anode',
    'button': 'a',
    'potentiometer': 'sig',
    'light': 'sig',
    'buzzer': 'plus',
    'servo': 'sig',
  };
  final terminal = main[component.type];
  if (terminal == null) return '';
  Wire? wire;
  for (final item in wires) {
    if ((item.from.part == component.id && item.from.terminal == terminal) ||
        (item.to.part == component.id && item.to.terminal == terminal)) {
      wire = item;
      break;
    }
  }
  if (wire == null) return 'Non relié';
  final other = wire.from.part == component.id ? wire.to : wire.from;
  if (other.isBoard) {
    final pin = other.pin!;
    return pin == '5V' || pin == 'GND' || pin == '3V3' ? pin : 'Broche ${pinLabel(pin)}';
  }
  return (other.part ?? '').startsWith('resistor') ? 'via résistance' : 'vers composant';
}

Path wirePath(Offset a, Offset b) {
  final dy = math.max(24.0, math.min(90.0, (b.dy - a.dy).abs() * 0.45));
  final dir = b.dy >= a.dy ? 1.0 : -1.0;
  return Path()
    ..moveTo(a.dx, a.dy)
    ..cubicTo(a.dx, a.dy + dir * dy, b.dx, b.dy - dir * dy, b.dx, b.dy);
}

double _distanceToSegment(Offset p, Offset a, Offset b) {
  final ab = b - a;
  final lengthSquared = ab.dx * ab.dx + ab.dy * ab.dy;
  if (lengthSquared == 0) return (p - a).distance;
  final t = (((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / lengthSquared).clamp(0.0, 1.0);
  final projection = Offset(a.dx + ab.dx * t, a.dy + ab.dy * t);
  return (p - projection).distance;
}

double _distanceToWire(Offset p, Offset a, Offset b) {
  final path = wirePath(a, b);
  final metrics = path.computeMetrics().toList();
  var best = double.infinity;
  for (final metric in metrics) {
    Offset? previous;
    const steps = 18;
    for (var i = 0; i <= steps; i++) {
      final tangent = metric.getTangentForOffset(metric.length * i / steps);
      if (tangent == null) continue;
      final point = tangent.position;
      if (previous != null) {
        final d = _distanceToSegment(p, previous, point);
        if (d < best) best = d;
      }
      previous = point;
    }
  }
  return best;
}

Color _roleColor(String role) {
  switch (role) {
    case 'power':
      return const Color(0xFFC53A32);
    case 'gnd':
      return const Color(0xFF2C3A35);
    case 'signal':
      return const Color(0xFF24408C);
    case 'neutral':
    default:
      return AppColors.inkSoft;
  }
}

Color _roleBackground(String role) {
  switch (role) {
    case 'power':
      return const Color(0xFFFBE3E1);
    case 'gnd':
      return const Color(0xFFE6EAE7);
    case 'signal':
      return const Color(0xFFE0E8FB);
    case 'neutral':
    default:
      return AppColors.paper2;
  }
}

/// Panneau du simulateur : carte, composants du montage, câblage et moniteur série.
class SimulatorPanel extends StatefulWidget {
  const SimulatorPanel({super.key, required this.board, this.labMode = false});

  final VirtualBoard board;
  final bool labMode;

  @override
  State<SimulatorPanel> createState() => _SimulatorPanelState();
}

class _SimulatorPanelState extends State<SimulatorPanel> {
  WireEnd? _pending;
  Map<String, Offset> _positions = const {};
  final Map<String, GlobalKey> _terminalKeys = {};
  final GlobalKey _stageKey = GlobalKey();
  final GlobalKey _boardKey = GlobalKey();
  double _boardScale = 1;
  DateTime _blockTerminalsUntil = DateTime.fromMillisecondsSinceEpoch(0);
  WireEnd? _wireDragEnd;
  Offset? _lastDragGlobal;
  Offset? _pointer;
  bool _wireDragMoved = false;

  VirtualBoard get board => widget.board;

  Offset? _toStage(Offset global) {
    final box = _stageKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.globalToLocal(global);
  }

  /// Début d'un fil tiré depuis une borne : le fil élastique suit le doigt.
  void _beginWireDrag(WireEnd end, Offset global) {
    _wireDragEnd = end;
    _lastDragGlobal = global;
    _wireDragMoved = false;
    final local = _toStage(global);
    if (mounted) setState(() => _pointer = local);
  }

  void _updateWireDrag(Offset global) {
    if (_wireDragEnd == null) return;
    _lastDragGlobal = global;
    _wireDragMoved = true;
    final local = _toStage(global);
    if (local != _pointer && mounted) setState(() => _pointer = local);
  }

  /// Fin du glissement : si le doigt s'arrête sur une autre borne, le fil est créé.
  void _endWireDrag() {
    final from = _wireDragEnd;
    final moved = _wireDragMoved;
    final global = _lastDragGlobal;
    _wireDragEnd = null;
    _lastDragGlobal = null;
    _wireDragMoved = false;
    WireEnd? target;
    if (from != null && moved && global != null) {
      final local = _toStage(global);
      if (local != null) {
        var best = 24.0 * 24.0;
        for (final entry in _positions.entries) {
          if (entry.key == from.key) continue;
          final delta = entry.value - local;
          final d = delta.dx * delta.dx + delta.dy * delta.dy;
          if (d <= best) {
            best = d;
            target = _wireEndFromKey(entry.key);
          }
        }
      }
    }
    if (from != null && target != null) {
      _pending = null;
      board.addWire(from, target);
    }
    if (mounted) setState(() => _pointer = null);
  }

  void _cancelWireDrag() {
    _wireDragEnd = null;
    _lastDragGlobal = null;
    _wireDragMoved = false;
    if (_pointer != null && mounted) setState(() => _pointer = null);
  }

  /// Pin de la carte le plus proche d'une position globale (dans 20 unités du dessin).
  String? _pinNearGlobal(Offset global) {
    final box = _boardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || box.size.width == 0) return null;
    return _nearestBoardPin(box.globalToLocal(global));
  }

  WireEnd? _wireEndFromKey(String key) {
    if (key.startsWith('board:')) return WireEnd.board(key.substring('board:'.length));
    final parts = key.split(':');
    if (parts.length == 3 && parts[0] == 'part') return WireEnd.part(parts[1], parts[2]);
    return null;
  }

  GlobalKey _keyFor(String key) => _terminalKeys.putIfAbsent(key, () => GlobalKey());

  Wire? _wireAt(String key) {
    for (final wire in board.wires) {
      if (wire.from.key == key || wire.to.key == key) return wire;
    }
    return null;
  }

  void _onTerminal(WireEnd end) {
    if (DateTime.now().isBefore(_blockTerminalsUntil)) return;
    final current = _pending;
    if (current == null) {
      setState(() => _pending = end);
      return;
    }
    if (current.key == end.key) {
      setState(() => _pending = null);
      return;
    }
    board.addWire(current, end);
    setState(() => _pending = null);
  }

  String? _nearestBoardPin(Offset localPosition) {
    final scale = _boardScale == 0 ? 1.0 : _boardScale;
    final local = Offset(localPosition.dx / scale, localPosition.dy / scale);
    String? nearest;
    var best = 20.0 * 20.0;
    for (final pin in boardTerminalIds) {
      final pos = boardPinPos[pin]!;
      final dx = pos.dx - local.dx;
      final dy = pos.dy - local.dy;
      final d = dx * dx + dy * dy;
      if (d <= best) {
        best = d;
        nearest = pin;
      }
    }
    return nearest;
  }

  void _onBoardTap(TapUpDetails details) {
    final nearest = _nearestBoardPin(details.localPosition);
    if (nearest != null) _onTerminal(WireEnd.board(nearest));
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (_positions.isEmpty || board.wires.isEmpty) return;
    final local = event.localPosition;
    // Un toucher près d'une borne sert à câbler : il ne retire jamais un fil.
    for (final point in _positions.values) {
      if ((point - local).distance <= 16) return;
    }
    for (final wire in board.wires) {
      final a = _positions[wire.from.key];
      final b = _positions[wire.to.key];
      if (a == null || b == null) continue;
      if (_distanceToWire(local, a, b) <= 12) {
        _blockTerminalsUntil = DateTime.now().add(const Duration(milliseconds: 350));
        if (_pending != null) setState(() => _pending = null);
        board.removeWire(wire.id);
        return;
      }
    }
  }

  void _measure() {
    if (!mounted) return;
    final stageBox = _stageKey.currentContext?.findRenderObject() as RenderBox?;
    if (stageBox == null || !stageBox.hasSize) return;
    final next = <String, Offset>{};
    final boardBox = _boardKey.currentContext?.findRenderObject() as RenderBox?;
    if (boardBox != null && boardBox.hasSize && boardBox.size.width > 0) {
      final origin = boardBox.localToGlobal(Offset.zero, ancestor: stageBox);
      _boardScale = boardBox.size.width / 360;
      for (final pin in boardTerminalIds) {
        final pos = boardPinPos[pin]!;
        next['board:$pin'] = origin + Offset(pos.dx * _boardScale, pos.dy * _boardScale);
      }
    }
    for (final entry in _terminalKeys.entries) {
      final box = entry.value.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize || !box.attached) continue;
      next[entry.key] = box.localToGlobal(box.size.center(Offset.zero), ancestor: stageBox);
    }
    if (!_samePositions(next, _positions)) {
      setState(() => _positions = next);
    }
  }

  bool _samePositions(Map<String, Offset> a, Map<String, Offset> b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      final other = b[entry.key];
      if (other == null) return false;
      if ((other.dx - entry.value.dx).abs() > 0.2 || (other.dy - entry.value.dy).abs() > 0.2) return false;
    }
    return true;
  }

  String _pendingLabel() {
    final pending = _pending;
    if (pending == null) return '';
    if (pending.isBoard) return boardTerminalLabel(pending.pin!);
    final component = board.components.where((item) => item.id == pending.part).firstOrNull;
    if (component == null) return pending.terminal ?? '';
    final terminal = terminalsOf(component.type).where((item) => item.id == pending.terminal).firstOrNull;
    return '${component.label} · ${terminal?.label ?? pending.terminal}';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: board,
      builder: (context, _) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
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
                        Text(widget.labMode ? 'Labo · ton montage' : 'Montage en direct', style: kDisplay.copyWith(fontSize: 22)),
                      ],
                    ),
                  ),
                  PillTag(label: statusLabel, background: statusBg, foreground: statusColor),
                ],
              ),
              const SizedBox(height: 14),
              _buildStage(running, led13),
              const SizedBox(height: 12),
              SerialMonitor(board: board),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStage(bool running, int led13) {
    final components = board.components;
    final wires = board.wires;
    final pendingKey = _pending?.key;
    final diagnostics = board.diagnostics;
    final pinColors = <String, Color>{};
    if (running) {
      for (final pin in boardTerminalIds) {
        final color = boardPinStateColor(pin, running, board);
        if (color != null) pinColors['board:$pin'] = color;
      }
    }
    final dragEnd = _wireDragEnd;

    return Listener(
      key: _stageKey,
      onPointerDown: _handlePointerDown,
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
                decoration: BoxDecoration(
                  color: AppColors.paper,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.labMode) _buildLabPalette(components, wires),
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 340),
                        child: AspectRatio(
                          aspectRatio: 360 / 224,
                          child: RawGestureDetector(
                            key: _boardKey,
                            behavior: HitTestBehavior.opaque,
                            gestures: <Type, GestureRecognizerFactory>{
                              TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                                TapGestureRecognizer.new,
                                (instance) => instance.onTapUp = _onBoardTap,
                              ),
                              // Pan limité aux abords d'une broche : ailleurs, la page défile normalement.
                              _PinPanGestureRecognizer: GestureRecognizerFactoryWithHandlers<_PinPanGestureRecognizer>(
                                () => _PinPanGestureRecognizer(pinAt: _pinNearGlobal),
                                (instance) {
                                  instance.gestureSettings = const DeviceGestureSettings(touchSlop: 2);
                                  instance.onStart = (details) {
                                    final pin = instance.pin;
                                    if (pin != null) _beginWireDrag(WireEnd.board(pin), details.globalPosition);
                                  };
                                  instance.onUpdate = (details) => _updateWireDrag(details.globalPosition);
                                  instance.onEnd = (_) => _endWireDrag();
                                  instance.onCancel = _cancelWireDrag;
                                },
                              ),
                            },
                            child: ArduinoBoard(led13: led13, powered: running),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (diagnostics.isNotEmpty) ...[
                const SizedBox(height: 10),
                _buildDiagnostics(diagnostics),
              ],
              const SizedBox(height: 10),
              if (components.isEmpty)
                widget.labMode ? _buildEmptyLab() : _buildEmptyPreset(led13 > 0, running)
              else
                for (final component in components) ...[
                  _buildPartSlot(component),
                  const SizedBox(height: 10),
                ],
              const SizedBox(height: 2),
              _buildWiringBar(wires, pendingKey),
            ],
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _WiresPainter(
                  wires: wires,
                  positions: _positions,
                  pendingKey: pendingKey,
                  boardPinColors: pinColors,
                  previewFrom: dragEnd == null ? null : _positions[dragEnd.key],
                  previewTo: dragEnd == null ? null : _pointer,
                  running: running,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLabPalette(List<SimComponent> components, List<Wire> wires) {
    final icons = <String, IconData>{
      'led': Icons.lightbulb_outline_rounded,
      'resistor': Icons.remove_rounded,
      'button': Icons.radio_button_checked_rounded,
      'potentiometer': Icons.tune_rounded,
      'light': Icons.wb_sunny_rounded,
      'buzzer': Icons.volume_up_rounded,
      'servo': Icons.settings_rounded,
      'lcd': Icons.monitor_rounded,
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.cable_rounded, size: 15, color: AppColors.orangeInk),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Ajouter un composant',
                  style: TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 12.5, color: AppColors.ink),
                ),
              ),
              TextButton.icon(
                onPressed: components.isEmpty && wires.isEmpty ? null : board.clearLab,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  minimumSize: const Size(0, 30),
                  textStyle: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 11.5),
                ),
                icon: const Icon(Icons.delete_outline_rounded, size: 13),
                label: const Text('Vider'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final entry in componentCatalog)
                Tooltip(
                  message: entry.hint,
                  child: Material(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(999),
                    child: InkWell(
                      onTap: () => board.addComponent(entry.type),
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: AppColors.line),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(icons[entry.type] ?? Icons.add_rounded, size: 14, color: AppColors.inkSoft),
                            const SizedBox(width: 5),
                            Text(
                              entry.label,
                              style: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w600, fontSize: 12, color: AppColors.ink),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDiagnostics(List<String> diagnostics) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4DA),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF0D391)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.warning_amber_rounded, size: 16, color: Color(0xFF8A5A08)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Branchement à compléter',
                  style: TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 12.5, color: Color(0xFF6B4404)),
                ),
                const SizedBox(height: 3),
                for (final message in diagnostics.take(5))
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      '• $message',
                      style: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w500, fontSize: 12, height: 1.35, color: Color(0xFF6B4404)),
                    ),
                  ),
                if (diagnostics.length > 5)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      '+ ${diagnostics.length - 5} autre(s)',
                      style: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w600, fontSize: 11.5, color: Color(0xFF8A5A08)),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyLab() {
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
            decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFB9C7C0)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ton labo est vide.', style: TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.ink)),
                const SizedBox(height: 3),
                Text(
                  'Ajoute un composant ci-dessus, relie ses bornes à la carte avec des fils, puis écris ton programme.',
                  style: kBody.copyWith(fontSize: 13, color: AppColors.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyPreset(bool ledOn, bool running) {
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

  Widget _buildWiringBar(List<Wire> wires, String? pendingKey) {
    final pending = _pending;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (pending != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text.rich(
              TextSpan(
                style: kBody.copyWith(fontSize: 12.5, color: AppColors.muted),
                children: [
                  TextSpan(
                    text: _pendingLabel(),
                    style: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, color: AppColors.orangeInk),
                  ),
                  const TextSpan(text: ' sélectionnée. Touche une autre borne pour relier le fil.'),
                ],
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'Glisse d’une borne à une autre pour créer un fil, ou touche deux bornes. Touche un fil pour l’enlever.',
              style: kBody.copyWith(fontSize: 12.5, color: AppColors.muted),
            ),
          ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            Text(
              '${wires.length} fil${wires.length > 1 ? 's' : ''}',
              style: kMono.copyWith(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.inkSoft),
            ),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (pending != null)
                  _wiringButton(
                    icon: Icons.close_rounded,
                    label: 'Annuler',
                    onTap: () => setState(() => _pending = null),
                  ),
                if (widget.labMode)
                  _wiringButton(
                    icon: Icons.delete_outline_rounded,
                    label: 'Effacer les fils',
                    onTap: wires.isEmpty ? null : board.clearWires,
                  )
                else
                  _wiringButton(
                    icon: Icons.undo_rounded,
                    label: 'Câblage d’origine',
                    onTap: board.resetWires,
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _wiringButton({required IconData icon, required String label, VoidCallback? onTap}) {
    final enabled = onTap != null;
    return Material(
      color: AppColors.paper2,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: enabled ? AppColors.inkSoft : AppColors.muted.withValues(alpha: 0.5)),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'DMSans',
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: enabled ? AppColors.inkSoft : AppColors.muted.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Composants du montage
  // ---------------------------------------------------------------------------

  Widget _buildPartSlot(SimComponent component) {
    final part = _buildPart(component);
    if (!widget.labMode) return part;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        part,
        Positioned(
          top: -6,
          right: -4,
          child: Semantics(
            button: true,
            label: 'Retirer ${component.label}',
            child: Material(
              color: AppColors.card,
              shape: const CircleBorder(side: BorderSide(color: AppColors.line)),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () {
                  final id = component.id;
                  if (_pending?.part == id) setState(() => _pending = null);
                  board.removeComponent(id);
                },
                child: const Padding(
                  padding: EdgeInsets.all(5),
                  child: Icon(Icons.close_rounded, size: 13, color: AppColors.muted),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPart(SimComponent component) {
    switch (component.type) {
      case 'led':
        return _buildLed(component);
      case 'resistor':
        return _buildResistor(component);
      case 'button':
        return _buildButton(component);
      case 'potentiometer':
        return _buildAnalog(component, knob: true);
      case 'light':
        return _buildAnalog(component, knob: false);
      case 'buzzer':
        return _buildBuzzer(component);
      case 'servo':
        return _buildServo(component);
      case 'lcd':
        return _buildLcd(component);
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _terminals(SimComponent component) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final terminal in terminalsOf(component.type))
          _terminalChip(
            end: WireEnd.part(component.id, terminal.id),
            short: terminal.short,
            role: terminal.role,
            semanticsLabel: '${component.label} : ${terminal.label}',
          ),
      ],
    );
  }

  Widget _terminalChip({
    required WireEnd end,
    required String short,
    required String role,
    required String semanticsLabel,
  }) {
    final key = end.key;
    final wire = _wireAt(key);
    final pending = _pending?.key == key;
    final roleColor = _roleColor(role);
    final bg = pending ? AppColors.orangeSoft : _roleBackground(role);
    final border = pending ? AppColors.orange : AppColors.line;
    return Semantics(
      button: true,
      selected: pending,
      label: '$semanticsLabel${wire != null ? ' (reliée)' : ' (libre)'}',
      // Un seuil de glissement très court : tirer un fil depuis une borne ne fait jamais défiler la page.
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(gestureSettings: const DeviceGestureSettings(touchSlop: 2)),
        child: GestureDetector(
          key: _keyFor(key),
          behavior: HitTestBehavior.opaque,
          onTap: () => _onTerminal(end),
          onPanStart: (details) => _beginWireDrag(end, details.globalPosition),
          onPanUpdate: (details) => _updateWireDrag(details.globalPosition),
          onPanEnd: (_) => _endWireDrag(),
          onPanCancel: _cancelWireDrag,
          child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: border, width: pending ? 1.8 : 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: wire != null ? wireColor(wire) : roleColor.withValues(alpha: 0.35),
                ),
              ),
              const SizedBox(width: 5),
              Text(
                short,
                style: TextStyle(
                  fontFamily: 'DMSans',
                  fontWeight: FontWeight.w700,
                  fontSize: 11.5,
                  height: 1.1,
                  color: pending ? AppColors.orangeInk : roleColor,
                ),
              ),
            ],
          ),
          ),
        ),
      ),
    );
  }

  Widget _partShell({required Widget child, bool highlighted = false}) {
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

  Widget _partHeader({
    required SimComponent component,
    required Widget visual,
    Widget? readout,
  }) {
    return Row(
      children: [
        visual,
        const SizedBox(width: 12),
        Expanded(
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
              PillTag(label: partPinText(component, board.wires), background: AppColors.paper2, foreground: AppColors.muted),
            ],
          ),
        ),
        if (readout != null) ...[const SizedBox(width: 8), readout],
      ],
    );
  }

  Widget _readout(String value, {String? suffix}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(value, style: kMono.copyWith(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.ink)),
        if (suffix != null) Text(suffix, style: kMono.copyWith(fontSize: 10, color: AppColors.muted)),
      ],
    );
  }

  Widget _buildLed(SimComponent component) {
    final level = board.ledLevels[component.id] ?? 0;
    final brightness = (level / 255).clamp(0.0, 1.0);
    final color = _ledColors[component.color ?? 'red'] ?? _ledColors['red']!;
    final bulb = Color.lerp(const Color(0xFF3A312C), color, brightness)!;
    final visual = Container(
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
    );
    return _partShell(
      highlighted: brightness > 0.05,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _partHeader(component: component, visual: visual, readout: _readout('${(brightness * 100).round()}', suffix: '%')),
          const SizedBox(height: 8),
          _terminals(component),
        ],
      ),
    );
  }

  Widget _buildResistor(SimComponent component) {
    final visual = SizedBox(
      width: 52,
      height: 44,
      child: Row(
        children: [
          Expanded(child: Container(height: 2.5, color: const Color(0xFF9AA3A0))),
          Container(
            width: 30,
            height: 16,
            decoration: BoxDecoration(color: const Color(0xFFD9C39A), borderRadius: BorderRadius.circular(6)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Container(width: 3, height: 16, color: const Color(0xFF8A3B1E)),
                Container(width: 3, height: 16, color: const Color(0xFF8A3B1E)),
                Container(width: 3, height: 16, color: const Color(0xFF5A3B1E)),
              ],
            ),
          ),
          Expanded(child: Container(height: 2.5, color: const Color(0xFF9AA3A0))),
        ],
      ),
    );
    return _partShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _partHeader(component: component, visual: visual),
          const SizedBox(height: 8),
          _terminals(component),
        ],
      ),
    );
  }

  Widget _buildButton(SimComponent component) {
    final pressed = board.buttonStates[component.id] ?? false;
    final visual = Semantics(
      button: true,
      label: 'Bouton poussoir ${component.label}. Appuie et maintiens pour fermer le circuit.',
      child: Listener(
        onPointerDown: (_) => board.setButton(component.id, true),
        onPointerUp: (_) => board.setButton(component.id, false),
        onPointerCancel: (_) => board.setButton(component.id, false),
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
    );
    return _partShell(
      highlighted: pressed,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _partHeader(
            component: component,
            visual: visual,
            readout: Text(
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
          ),
          const SizedBox(height: 8),
          _terminals(component),
        ],
      ),
    );
  }

  Widget _buildAnalog(SimComponent component, {required bool knob}) {
    final isPot = component.type == 'potentiometer';
    final value = isPot ? (board.potValues[component.id] ?? 50) : (board.lightValues[component.id] ?? 80);
    final raw = ((value / 100) * 1023).round();
    final visual = Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isPot ? AppColors.ink : const Color(0xFFFFE9B8),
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
    );
    return _partShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _partHeader(component: component, visual: visual, readout: _readout('$raw', suffix: '/ 1023')),
          const SizedBox(height: 8),
          _terminals(component),
          const SizedBox(height: 2),
          Row(
            children: [
              if (!isPot) const Icon(Icons.nightlight_round, size: 13, color: AppColors.muted),
              if (!isPot) const SizedBox(width: 5),
              Text(
                isPot ? 'Tourne le bouton' : 'Lumière ambiante',
                style: kBody.copyWith(fontSize: 11.5, color: AppColors.muted),
              ),
              const Spacer(),
              if (!isPot) ...[
                Text('Pleine lumière', style: kBody.copyWith(fontSize: 11.5, color: AppColors.muted)),
                const SizedBox(width: 5),
                const Icon(Icons.wb_sunny_outlined, size: 13, color: AppColors.muted),
              ],
            ],
          ),
          Slider(
            value: value.clamp(0, 100).toDouble(),
            min: 0,
            max: 100,
            divisions: 100,
            label: '${value.round()} %',
            onChanged: (next) => isPot ? board.setPot(component.id, next) : board.setLight(component.id, next),
          ),
        ],
      ),
    );
  }

  Widget _buildBuzzer(SimComponent component) {
    final playing = board.running && board.buzzerPlaying;
    final visual = Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF1B2421),
        boxShadow: playing ? const [BoxShadow(color: Color(0x66FFD23F), blurRadius: 16, spreadRadius: 2)] : null,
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
    );
    return _partShell(
      highlighted: playing,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _partHeader(
            component: component,
            visual: visual,
            readout: playing ? _readout('${board.buzzerFrequency.round()}', suffix: 'Hz') : _readout('Silence'),
          ),
          const SizedBox(height: 8),
          _terminals(component),
        ],
      ),
    );
  }

  Widget _buildServo(SimComponent component) {
    final attached = board.running && board.servoAttachedPin != null;
    return _partShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _partHeader(
            component: component,
            visual: SizedBox(
              width: 52,
              height: 44,
              child: CustomPaint(painter: _ServoPainter(angle: board.servoAngle)),
            ),
            readout: attached ? _readout('${board.servoAngle}°', suffix: '/ 180°') : _readout('Non', suffix: 'attaché'),
          ),
          const SizedBox(height: 8),
          _terminals(component),
        ],
      ),
    );
  }

  Widget _buildLcd(SimComponent component) {
    final screen = board.lcd;
    if (screen == null) return const SizedBox.shrink();
    final lit = screen.backlight;
    final textColor = lit ? const Color(0xFF11261B) : const Color(0xFF7E968B);
    return _partShell(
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
                boxShadow: lit ? const [BoxShadow(color: Color(0x4D37D67A), blurRadius: 14, spreadRadius: 1)] : null,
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
              PillTag(label: partPinText(component, board.wires), background: AppColors.paper2, foreground: AppColors.muted),
            ],
          ),
          const SizedBox(height: 8),
          _terminals(component),
        ],
      ),
    );
  }
}

/// Reconnaît un glissement qui démarre près d'une broche de la carte.
class _PinPanGestureRecognizer extends PanGestureRecognizer {
  _PinPanGestureRecognizer({required this.pinAt});

  final String? Function(Offset globalPosition) pinAt;

  /// Broche touchée au début du geste.
  String? pin;

  @override
  bool isPointerAllowed(PointerEvent event) {
    if (!super.isPointerAllowed(event)) return false;
    pin = pinAt(event.position);
    return pin != null;
  }
}

class _WiresPainter extends CustomPainter {
  _WiresPainter({
    required this.wires,
    required this.positions,
    required this.pendingKey,
    required this.boardPinColors,
    required this.previewFrom,
    required this.previewTo,
    required this.running,
  });

  final List<Wire> wires;
  final Map<String, Offset> positions;
  final String? pendingKey;
  final Map<String, Color> boardPinColors;
  final Offset? previewFrom;
  final Offset? previewTo;
  final bool running;

  static const Color _idleDot = Color(0xFFB9B3A4);

  @override
  void paint(Canvas canvas, Size size) {
    // Pastilles d'état des broches (comme Wokwi) : rouge HIGH, bleu LOW, orange PWM.
    if (running) {
      for (final entry in positions.entries) {
        if (!entry.key.startsWith('board:')) continue;
        final color = boardPinColors[entry.key];
        if (color == null) continue;
        canvas.drawCircle(entry.value, 5.6, Paint()..color = const Color(0xFFFFFFFF));
        canvas.drawCircle(entry.value, 4.0, Paint()..color = color);
      }
    }
    for (final wire in wires) {
      final a = positions[wire.from.key];
      final b = positions[wire.to.key];
      if (a == null || b == null) continue;
      final path = wirePath(a, b);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5.5
          ..strokeCap = StrokeCap.round
          ..color = const Color(0x330B2422),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = wireColor(wire),
      );
    }
    final seen = <String>{};
    for (final wire in wires) {
      for (final end in [wire.from, wire.to]) {
        if (!seen.add(end.key)) continue;
        final point = positions[end.key];
        if (point == null) continue;
        final color = wireColor(wire);
        if (end.isBoard) {
          // Anneau de la couleur du fil autour de la pastille d'état de la broche.
          canvas.drawCircle(point, 7.0, Paint()..color = const Color(0xFFFFFFFF));
          canvas.drawCircle(point, 6.2, Paint()..color = color);
          canvas.drawCircle(point, 4.0, Paint()..color = boardPinColors[end.key] ?? _idleDot);
        } else {
          canvas.drawCircle(point, 6, Paint()..color = const Color(0xFFFFFFFF));
          canvas.drawCircle(point, 4, Paint()..color = color);
        }
      }
    }
    final pending = pendingKey;
    if (pending != null) {
      final point = positions[pending];
      if (point != null) {
        canvas.drawCircle(
          point,
          9,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..color = const Color(0xFFFF6B35),
        );
      }
    }
    // Fil élastique pendant un glissement d'une borne vers une autre.
    final from = previewFrom;
    final to = previewTo;
    if (from != null && to != null) {
      canvas.drawPath(
        _dashedPath(wirePath(from, to)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFFF6B35),
      );
      canvas.drawCircle(to, 4.5, Paint()..color = const Color(0xFFFF6B35));
    }
  }

  @override
  bool shouldRepaint(covariant _WiresPainter oldDelegate) =>
      oldDelegate.wires != wires ||
      oldDelegate.positions != positions ||
      oldDelegate.pendingKey != pendingKey ||
      oldDelegate.boardPinColors != boardPinColors ||
      oldDelegate.previewFrom != previewFrom ||
      oldDelegate.previewTo != previewTo ||
      oldDelegate.running != running;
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
