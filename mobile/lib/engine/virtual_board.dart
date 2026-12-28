import 'package:flutter/foundation.dart';

import '../data/curriculum.dart';
import 'pins.dart';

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

/// Carte Arduino virtuelle : broches, composants du montage et état visible.
class VirtualBoard extends ChangeNotifier {
  VirtualBoard(this.preset) {
    for (final component in preset.components) {
      if (component.type == 'button') buttonStates[component.id] = false;
      if (component.type == 'potentiometer') potValues[component.id] = 50;
      if (component.type == 'light') lightValues[component.id] = 80;
      if (component.type == 'lcd') {
        final cols = component.cols;
        final rows = component.rows;
        lcd = LcdState(
          cols: cols,
          rows: rows,
          lines: List.generate(rows, (_) => ' ' * cols),
        );
      }
    }
  }

  static const int maxSerialLines = 350;

  final Preset preset;
  List<SimComponent> get components => preset.components;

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
    notifyListeners();
  }

  void stopRun([String? message]) {
    running = false;
    error = message;
    buzzerPlaying = false;
    buzzerEndTime = null;
    notifyListeners();
  }

  void advanceTime(int ms) {
    time += ms;
    final end = buzzerEndTime;
    if (buzzerPlaying && end != null && time >= end) {
      buzzerPlaying = false;
      buzzerEndTime = null;
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Interaction avec l'utilisateur
  // ---------------------------------------------------------------------------

  void setButton(String id, bool pressed) {
    if (!buttonStates.containsKey(id)) return;
    buttonStates[id] = pressed;
    notifyListeners();
  }

  void setPot(String id, double percent) {
    if (!potValues.containsKey(id)) return;
    potValues[id] = percent.clamp(0, 100).toDouble();
    notifyListeners();
  }

  void setLight(String id, double percent) {
    if (!lightValues.containsKey(id)) return;
    lightValues[id] = percent.clamp(0, 100).toDouble();
    notifyListeners();
  }

  void clearSerial() {
    serialLines.clear();
    serialLineOpen = false;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Broches et signaux
  // ---------------------------------------------------------------------------

  void setPinMode(int pin, int mode) {
    if (pin < 0) return;
    pinModes[pin] = mode;
    outputs.putIfAbsent(pin, () => 0);
    notifyListeners();
  }

  void digitalWrite(int pin, bool value) {
    if (pin < 0) return;
    outputs[pin] = value ? 255 : 0;
    notifyListeners();
  }

  void analogWrite(int pin, num value) {
    if (pin < 0) return;
    outputs[pin] = value.round().clamp(0, 255).toInt();
    notifyListeners();
  }

  int digitalRead(int pin) {
    if (pin < 0) return 0;
    final mode = pinModes[pin] ?? 0;
    final pullup = mode == 2; // INPUT_PULLUP
    SimComponent? button;
    for (final component in components) {
      if (component.type == 'button' && normalizePin(component.pin) == pin) {
        button = component;
        break;
      }
    }
    if (button != null) {
      final pressed = buttonStates[button.id] ?? false;
      if (pullup) return pressed ? 0 : 1;
      // Mode INPUT classique : on suppose une résistance de rappel vers la masse.
      return pressed ? 1 : 0;
    }
    if (pullup) return 1;
    final sensor = _findAnalogComponent(pin);
    if (sensor != null) return analogRead(pin) >= 512 ? 1 : 0;
    return (outputs[pin] ?? 0) >= 128 ? 1 : 0;
  }

  SimComponent? _findAnalogComponent(int pin) {
    for (final component in components) {
      if ((component.type == 'potentiometer' || component.type == 'light') && normalizePin(component.pin) == pin) {
        return component;
      }
    }
    return null;
  }

  int analogRead(int pin) {
    if (pin < 0) return 0;
    final sensor = _findAnalogComponent(pin);
    if (sensor == null) return 0;
    final percent = sensor.type == 'potentiometer'
        ? (potValues[sensor.id] ?? 50)
        : (lightValues[sensor.id] ?? 80);
    return ((percent / 100) * 1023).round();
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

  void tone(int pin, double frequency, int duration) {
    final buzzer = components.where((c) => c.type == 'buzzer' && normalizePin(c.pin) == pin).firstOrNull;
    if (buzzer == null) return;
    buzzerPlaying = true;
    buzzerFrequency = frequency < 0 ? 0 : frequency;
    buzzerPin = pin;
    buzzerEndTime = duration > 0 ? time + duration : null;
    notifyListeners();
  }

  void noTone(int pin) {
    final buzzer = components.where((c) => c.type == 'buzzer' && normalizePin(c.pin) == pin).firstOrNull;
    if (buzzer == null) return;
    buzzerPlaying = false;
    buzzerEndTime = null;
    notifyListeners();
  }

  void servoAttach(int pin) {
    servoAttachedPin = pin;
    notifyListeners();
  }

  void servoDetach() {
    servoAttachedPin = null;
    notifyListeners();
  }

  void servoWrite(int angle) {
    servoAngle = angle.clamp(0, 180).toInt();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Écran LCD
  // ---------------------------------------------------------------------------

  void lcdInit() {
    notifyListeners();
  }

  void lcdBacklight(bool on) {
    final screen = lcd;
    if (screen == null) return;
    screen.backlight = on;
    notifyListeners();
  }

  void lcdClear() {
    final screen = lcd;
    if (screen == null) return;
    screen.lines = List.generate(screen.rows, (_) => ' ' * screen.cols);
    screen.cursorCol = 0;
    screen.cursorRow = 0;
    notifyListeners();
  }

  void lcdHome() {
    final screen = lcd;
    if (screen == null) return;
    screen.cursorCol = 0;
    screen.cursorRow = 0;
    notifyListeners();
  }

  void lcdSetCursor(int col, int row) {
    final screen = lcd;
    if (screen == null) return;
    screen.cursorCol = col.round().clamp(0, screen.cols - 1).toInt();
    screen.cursorRow = row.round().clamp(0, screen.rows - 1).toInt();
    notifyListeners();
  }

  void lcdPrint(String text) {
    final screen = lcd;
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
