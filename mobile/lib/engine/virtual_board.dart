import 'package:flutter/foundation.dart';

import '../data/curriculum.dart';
import 'components.dart';
import 'wiring.dart';

class LcdState {
  int cols;
  int rows;
  List<String> lines;
  int cursorCol;
  int cursorRow;
  bool backlight;

  LcdState({
    required this.cols,
    required this.rows,
    required this.lines,
    this.cursorCol = 0,
    this.cursorRow = 0,
    this.backlight = false,
  });
}

const List<({String color, String label})> ledVariants = [
  (color: 'red', label: 'LED rouge'),
  (color: 'yellow', label: 'LED jaune'),
  (color: 'green', label: 'LED verte'),
  (color: 'amber', label: 'LED orange'),
];

/// Carte Arduino virtuelle : broches, composants du montage, fils et état visible.
class VirtualBoard extends ChangeNotifier {
  VirtualBoard(this.preset) {
    _components = preset.components.map((component) => component.copy()).toList();
    // Un montage de leçon n'a pas de fils explicites : on les déduit des broches.
    _presetWires = preset.wires?.map((wire) => Wire(id: wire.id, from: wire.from, to: wire.to)).toList();
    final origin = _presetWires;
    _wires = origin != null
        ? origin.map((wire) => Wire(id: wire.id, from: wire.from, to: wire.to)).toList()
        : defaultWires(_components);
    _syncComponentState();
  }

  static const int maxSerialLines = 350;

  final Preset preset;
  late List<SimComponent> _components;
  late List<Wire> _wires;
  List<Wire>? _presetWires;
  int _wireSeq = 0;

  List<SimComponent> get components => _components;
  List<Wire> get wires => _wires;
  List<String> get diagnostics => diagnoseWiring(_components, _wires);
  int revision = 0;
  final Map<String, int> ledLevels = {};

  bool running = false;
  int time = 0;
  String? error;

  final Map<int, int> pinModes = {};
  final Map<int, int> outputs = {};

  final Map<String, bool> buttonStates = {};
  final Map<String, double> potValues = {};
  final Map<String, double> lightValues = {};

  final List<String> serialLines = [];
  bool serialLineOpen = false;

  LcdState? lcd;

  bool buzzerPlaying = false;
  double buzzerFrequency = 0;
  int? buzzerPin;
  int? buzzerEndTime;

  int servoAngle = 0;
  int? servoAttachedPin;

  NetAnalysis _net() => analyzeWiring(_components, _wires);

  void _bump() => revision += 1;

  void _notify() {
    _refreshState();
    notifyListeners();
  }

  /// Recalcule l'état visible : niveaux des LED, support des boutons, LCD.
  void _refreshState() {
    final net = _net();
    ledLevels.clear();
    for (final component in _components) {
      if (component.type == 'led') ledLevels[component.id] = ledLevel(net, component, outputs);
    }
  }

  void _syncComponentState() {
    for (final c in _components) {
      if (c.type == 'button' && !buttonStates.containsKey(c.id)) buttonStates[c.id] = false;
      if (c.type == 'potentiometer' && !potValues.containsKey(c.id)) potValues[c.id] = 50;
      if (c.type == 'light' && !lightValues.containsKey(c.id)) lightValues[c.id] = 80;
      if (c.type == 'lcd') {
        final cols = c.cols;
        final rows = c.rows;
        final screen = lcd;
        if (screen == null || screen.cols != cols || screen.rows != rows) {
          lcd = LcdState(
            cols: cols,
            rows: rows,
            lines: List.generate(rows, (_) => ' ' * cols),
          );
        }
      }
    }
    final ids = {for (final c in _components) c.id};
    buttonStates.removeWhere((id, _) => !ids.contains(id));
    potValues.removeWhere((id, _) => !ids.contains(id));
    lightValues.removeWhere((id, _) => !ids.contains(id));
    if (lcd != null && !_components.any((c) => c.type == 'lcd')) lcd = null;
    _refreshState();
  }

  // ---------------------------------------------------------------------------
  // Câblage et composants (atelier et labo)
  // ---------------------------------------------------------------------------

  void setWires(List<Wire> wires) {
    _wires = wires.map((wire) => Wire(id: wire.id, from: wire.from, to: wire.to)).toList();
    _syncComponentState();
    _bump();
    _notify();
  }

  bool addWire(WireEnd from, WireEnd to) {
    if (from.key == to.key) return false;
    final duplicate = _wires.any((wire) =>
        (wire.from.key == from.key && wire.to.key == to.key) ||
        (wire.from.key == to.key && wire.to.key == from.key));
    if (duplicate) return false;
    String id;
    do {
      _wireSeq += 1;
      id = 'w$_wireSeq';
    } while (_wires.any((wire) => wire.id == id));
    _wires.add(Wire(id: id, from: from, to: to));
    _bump();
    _notify();
    return true;
  }

  void removeWire(String id) {
    final before = _wires.length;
    _wires.removeWhere((wire) => wire.id == id);
    if (_wires.length == before) return;
    _bump();
    _notify();
  }

  void clearWires() {
    if (_wires.isEmpty) return;
    _wires = [];
    _bump();
    _notify();
  }

  /// Montage de leçon : rétablit le câblage d'origine. Labo : retire tous les fils.
  void resetWires() {
    final origin = _presetWires;
    _wires = origin != null
        ? origin.map((wire) => Wire(id: wire.id, from: wire.from, to: wire.to)).toList()
        : defaultWires(_components);
    _bump();
    _notify();
  }

  String? addComponent(String type) {
    if (!isKnownComponentType(type)) return null;
    var index = 1;
    while (_components.any((component) => component.id == '$type$index')) {
      index += 1;
    }
    final id = '$type$index';
    final component = createComponent(type, id);
    if (type == 'led') {
      final variant = ledVariants[_components.where((c) => c.type == 'led').length % ledVariants.length];
      component.color = variant.color;
      component.label = variant.label;
    }
    _components.add(component);
    _syncComponentState();
    _bump();
    _notify();
    return id;
  }

  void removeComponent(String id) {
    if (!_components.any((component) => component.id == id)) return;
    _components = _components.where((component) => component.id != id).toList();
    _wires = _wires.where((wire) {
      if (wire.from.part == id) return false;
      if (wire.to.part == id) return false;
      return true;
    }).toList();
    _syncComponentState();
    _bump();
    _notify();
  }

  void clearLab() {
    if (_components.isEmpty && _wires.isEmpty) return;
    _components = [];
    _wires = [];
    _syncComponentState();
    _bump();
    _notify();
  }

  // ---------------------------------------------------------------------------
  // Cycle de vie d'une exécution
  // ---------------------------------------------------------------------------

  /// Prépare une nouvelle exécution. Les réglages des capteurs sont conservés.
  void prepareRun() {
    running = true;
    time = 0;
    error = null;
    pinModes.clear();
    outputs.clear();
    for (final key in buttonStates.keys.toList()) {
      buttonStates[key] = false;
    }
    serialLines.clear();
    serialLineOpen = false;
    buzzerPlaying = false;
    buzzerFrequency = 0;
    buzzerPin = null;
    buzzerEndTime = null;
    servoAngle = 0;
    servoAttachedPin = null;
    final screen = lcd;
    if (screen != null) {
      screen.lines = List.generate(screen.rows, (_) => ' ' * screen.cols);
      screen.cursorCol = 0;
      screen.cursorRow = 0;
      screen.backlight = false;
    }
    _notify();
  }

  void stopRun([String? message]) {
    running = false;
    error = message;
    buzzerPlaying = false;
    buzzerEndTime = null;
    _notify();
  }

  void advanceTime(int ms) {
    time += ms;
    final end = buzzerEndTime;
    if (buzzerPlaying && end != null && time >= end) {
      buzzerPlaying = false;
      buzzerEndTime = null;
    }
    _notify();
  }

  // ---------------------------------------------------------------------------
  // Interaction avec l'utilisateur
  // ---------------------------------------------------------------------------

  void setButton(String id, bool pressed) {
    if (!buttonStates.containsKey(id)) return;
    buttonStates[id] = pressed;
    _notify();
  }

  void setPot(String id, double percent) {
    if (!potValues.containsKey(id)) return;
    potValues[id] = percent.clamp(0, 100).toDouble();
    _notify();
  }

  void setLight(String id, double percent) {
    if (!lightValues.containsKey(id)) return;
    lightValues[id] = percent.clamp(0, 100).toDouble();
    _notify();
  }

  void clearSerial() {
    serialLines.clear();
    serialLineOpen = false;
    _notify();
  }

  // ---------------------------------------------------------------------------
  // Broches et signaux
  // ---------------------------------------------------------------------------

  void setPinMode(int pin, int mode) {
    if (pin < 0) return;
    pinModes[pin] = mode;
    outputs.putIfAbsent(pin, () => 0);
    _notify();
  }

  void digitalWrite(int pin, bool value) {
    if (pin < 0) return;
    outputs[pin] = value ? 255 : 0;
    _notify();
  }

  void analogWrite(int pin, num value) {
    if (pin < 0) return;
    outputs[pin] = value.round().clamp(0, 255).toInt();
    _notify();
  }

  int digitalRead(int pin) {
    if (pin < 0) return 0;
    final mode = pinModes[pin] ?? 0;
    final pullup = mode == 2; // INPUT_PULLUP
    final pinTerminal = boardPinTerminal(pin);
    if (pinTerminal != null) {
      final net = _net();
      final sense = buttonSense(net, pinTerminal, _components, (id) => buttonStates[id] ?? false);
      if (sense == 'low') return 0;
      if (sense == 'high') return 1;
    }
    if (pullup) return 1;
    if (_hasWiredSensor(pin)) return analogRead(pin) >= 512 ? 1 : 0;
    return (outputs[pin] ?? 0) >= 128 ? 1 : 0;
  }

  bool _hasWiredSensor(int pin) {
    final pinTerminal = boardPinTerminal(pin);
    if (pinTerminal == null) return false;
    final net = _net();
    final pinEnd = WireEnd.board(pinTerminal);
    return _components.any((c) =>
        (c.type == 'potentiometer' || c.type == 'light') && net.same(WireEnd.part(c.id, 'sig'), pinEnd));
  }

  int analogRead(int pin) {
    if (pin < 0) return 0;
    final pinTerminal = boardPinTerminal(pin);
    if (pinTerminal == null) return 0;
    final net = _net();
    final pinEnd = WireEnd.board(pinTerminal);
    for (final sensor in _components) {
      if (sensor.type != 'potentiometer' && sensor.type != 'light') continue;
      final sig = WireEnd.part(sensor.id, 'sig');
      if (!net.same(sig, pinEnd)) continue;
      if (net.same(sig, const WireEnd.board('GND'))) return 0;
      if (net.same(sig, const WireEnd.board('5V'))) return 1023;
      final percent = sensor.type == 'potentiometer' ? (potValues[sensor.id] ?? 50) : (lightValues[sensor.id] ?? 80);
      return ((percent / 100) * 1023).round();
    }
    if (net.same(pinEnd, const WireEnd.board('GND'))) return 0;
    if (net.same(pinEnd, const WireEnd.board('5V'))) return 1023;
    return 0;
  }

  // ---------------------------------------------------------------------------
  // Moniteur série
  // ---------------------------------------------------------------------------

  void serialPrint(String text, bool newline) {
    final clean = text.replaceAll('\r', '');
    final chunks = clean.split('\n');
    for (var i = 0; i < chunks.length; i++) {
      final isLast = i == chunks.length - 1;
      _appendSerial(chunks[i], isLast ? newline : true);
    }
    if (serialLines.length > maxSerialLines) {
      serialLines.removeRange(0, serialLines.length - maxSerialLines);
    }
    notifyListeners();
  }

  void _appendSerial(String text, bool newline) {
    if (newline) {
      if (serialLineOpen && serialLines.isNotEmpty) {
        serialLines[serialLines.length - 1] += text;
      } else {
        serialLines.add(text);
      }
      serialLineOpen = false;
      return;
    }
    if (text.isEmpty) return;
    if (serialLineOpen && serialLines.isNotEmpty) {
      serialLines[serialLines.length - 1] += text;
    } else {
      serialLines.add(text);
      serialLineOpen = true;
    }
  }

  // ---------------------------------------------------------------------------
  // Buzzer et servo
  // ---------------------------------------------------------------------------

  SimComponent? _wiredBuzzer(int pin) {
    final pinTerminal = boardPinTerminal(pin);
    if (pinTerminal == null) return null;
    final net = _net();
    final pinEnd = WireEnd.board(pinTerminal);
    const gnd = WireEnd.board('GND');
    for (final c in _components) {
      if (c.type == 'buzzer' && net.same(pinEnd, WireEnd.part(c.id, 'plus')) && net.same(WireEnd.part(c.id, 'minus'), gnd)) {
        return c;
      }
    }
    return null;
  }

  void tone(int pin, double frequency, int duration) {
    if (_wiredBuzzer(pin) == null) return;
    buzzerPlaying = true;
    buzzerFrequency = frequency < 0 ? 0 : frequency;
    buzzerPin = pin;
    buzzerEndTime = duration > 0 ? time + duration : null;
    _notify();
  }

  void noTone(int pin) {
    if (_wiredBuzzer(pin) == null) return;
    buzzerPlaying = false;
    buzzerEndTime = null;
    _notify();
  }

  void servoAttach(int pin) {
    final pinTerminal = boardPinTerminal(pin);
    final attached = pinTerminal != null &&
        _components.any((c) => c.type == 'servo' && _net().same(WireEnd.part(c.id, 'sig'), WireEnd.board(pinTerminal)));
    servoAttachedPin = attached ? pin : null;
    _notify();
  }

  void servoDetach() {
    servoAttachedPin = null;
    _notify();
  }

  void servoWrite(int angle) {
    if (servoAttachedPin == null) return;
    servoAngle = angle.clamp(0, 180).toInt();
    _notify();
  }

  // ---------------------------------------------------------------------------
  // Écran LCD
  // ---------------------------------------------------------------------------

  LcdState? _requireLcd() {
    final screen = lcd;
    if (screen == null) return null;
    final component = _components.where((c) => c.type == 'lcd').firstOrNull;
    if (component == null || !lcdWired(_net(), component)) return null;
    return screen;
  }

  void lcdInit() {
    notifyListeners();
  }

  void lcdBacklight(bool on) {
    final screen = _requireLcd();
    if (screen == null) return;
    screen.backlight = on;
    notifyListeners();
  }

  void lcdClear() {
    final screen = _requireLcd();
    if (screen == null) return;
    screen.lines = List.generate(screen.rows, (_) => ' ' * screen.cols);
    screen.cursorCol = 0;
    screen.cursorRow = 0;
    notifyListeners();
  }

  void lcdHome() {
    final screen = _requireLcd();
    if (screen == null) return;
    screen.cursorCol = 0;
    screen.cursorRow = 0;
    notifyListeners();
  }

  void lcdSetCursor(int col, int row) {
    final screen = _requireLcd();
    if (screen == null) return;
    screen.cursorCol = col.round().clamp(0, screen.cols - 1).toInt();
    screen.cursorRow = row.round().clamp(0, screen.rows - 1).toInt();
    notifyListeners();
  }

  void lcdPrint(String text) {
    final screen = _requireLcd();
    if (screen == null) return;
    for (final rune in text.runes) {
      final ch = String.fromCharCode(rune);
      if (ch == '\n') {
        screen.cursorCol = 0;
        screen.cursorRow = (screen.cursorRow + 1) % screen.rows;
        continue;
      }
      if (ch == '\r') continue;
      final line = screen.lines[screen.cursorRow].padRight(screen.cols, ' ').substring(0, screen.cols);
      final col = screen.cursorCol.clamp(0, screen.cols - 1).toInt();
      screen.lines[screen.cursorRow] = line.substring(0, col) + ch + line.substring(col + 1);
      screen.cursorCol += 1;
      if (screen.cursorCol >= screen.cols) {
        screen.cursorCol = 0;
        screen.cursorRow = (screen.cursorRow + 1) % screen.rows;
      }
    }
    notifyListeners();
  }
}
