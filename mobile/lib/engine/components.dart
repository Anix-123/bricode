import 'dart:ui' show Offset;

import '../data/curriculum.dart';
import 'pins.dart';

/// Positions des broches de la carte dans le repère 360 × 224 de ArduinoBoard.
const List<String> boardTopRow = ['13', '12', '11', '10', '9', '8', '7', '6', '5', '4', '3', '2', '1', '0'];
const List<String> boardBottomRow = ['A0', 'A1', 'A2', 'A3', 'A4', 'A5', '5V', 'GND', '3V3', 'RST'];

final Map<String, Offset> boardPinPos = {
  for (var i = 0; i < boardTopRow.length; i++) boardTopRow[i]: Offset(106 + i * 14.5, 39),
  for (var i = 0; i < boardBottomRow.length; i++) boardBottomRow[i]: Offset(110 + i * 20, 189),
};

/// Broches de la carte qui peuvent recevoir un fil (la broche RST reste décorative).
final List<String> boardTerminalIds = [...boardTopRow, ...boardBottomRow.sublist(0, 9)];

String boardTerminalLabel(String id) => id == '5V' || id == 'GND' || id == '3V3' ? id : 'Broche $id';

/// Nom de la borne de la carte pour une broche de programme (8 → « 8 », 14 → « A0 »).
String? boardPinTerminal(Object? pin) {
  if (pin is String && RegExp(r'^(5V|GND|3V3)$', caseSensitive: false).hasMatch(pin.trim())) {
    return pin.trim().toUpperCase();
  }
  final n = normalizePin(pin);
  if (n >= 0 && n <= 13) return '$n';
  if (n >= 14 && n <= 19) return 'A${n - 14}';
  return null;
}

class TerminalDef {
  const TerminalDef({required this.id, required this.label, required this.short, required this.role});

  final String id;
  final String label;
  final String short;
  final String role;
}

class ComponentCatalogEntry {
  const ComponentCatalogEntry({
    required this.type,
    required this.label,
    required this.hint,
    required this.terminals,
  });

  final String type;
  final String label;
  final String hint;
  final List<TerminalDef> terminals;
}

const List<ComponentCatalogEntry> componentCatalog = [
  ComponentCatalogEntry(
    type: 'led',
    label: 'LED',
    hint: 'S’allume quand sa borne + est reliée à une broche et sa borne − à GND.',
    terminals: [
      TerminalDef(id: 'anode', label: 'Anode (+)', short: '+', role: 'signal'),
      TerminalDef(id: 'cathode', label: 'Cathode (−)', short: '−', role: 'gnd'),
    ],
  ),
  ComponentCatalogEntry(
    type: 'resistor',
    label: 'Résistance',
    hint: 'Se place entre une broche et la borne + d’une LED. Elle laisse passer le courant.',
    terminals: [
      TerminalDef(id: 'a', label: 'Patte A', short: 'A', role: 'neutral'),
      TerminalDef(id: 'b', label: 'Patte B', short: 'B', role: 'neutral'),
    ],
  ),
  ComponentCatalogEntry(
    type: 'button',
    label: 'Bouton poussoir',
    hint: 'Relie une patte à une broche et l’autre à GND. Lis-le avec INPUT_PULLUP.',
    terminals: [
      TerminalDef(id: 'a', label: 'Patte A', short: 'A', role: 'signal'),
      TerminalDef(id: 'b', label: 'Patte B', short: 'B', role: 'signal'),
    ],
  ),
  ComponentCatalogEntry(
    type: 'potentiometer',
    label: 'Potentiomètre',
    hint: 'VCC à 5V, GND à GND, et le curseur (SIG) sur une entrée analogique A0 à A5.',
    terminals: [
      TerminalDef(id: 'vcc', label: 'VCC', short: 'VCC', role: 'power'),
      TerminalDef(id: 'sig', label: 'Curseur (SIG)', short: 'SIG', role: 'signal'),
      TerminalDef(id: 'gnd', label: 'GND', short: 'GND', role: 'gnd'),
    ],
  ),
  ComponentCatalogEntry(
    type: 'light',
    label: 'Photorésistance',
    hint: 'VCC à 5V, GND à GND, et la sortie (SIG) sur une entrée analogique A0 à A5.',
    terminals: [
      TerminalDef(id: 'vcc', label: 'VCC', short: 'VCC', role: 'power'),
      TerminalDef(id: 'sig', label: 'Sortie (SIG)', short: 'SIG', role: 'signal'),
      TerminalDef(id: 'gnd', label: 'GND', short: 'GND', role: 'gnd'),
    ],
  ),
  ComponentCatalogEntry(
    type: 'buzzer',
    label: 'Buzzer',
    hint: 'Borne + sur une broche numérique, borne − sur GND.',
    terminals: [
      TerminalDef(id: 'plus', label: 'Borne +', short: '+', role: 'signal'),
      TerminalDef(id: 'minus', label: 'Borne −', short: '−', role: 'gnd'),
    ],
  ),
  ComponentCatalogEntry(
    type: 'servo',
    label: 'Servomoteur',
    hint: 'Signal sur une broche PWM, VCC sur 5V, GND sur GND.',
    terminals: [
      TerminalDef(id: 'sig', label: 'Signal', short: 'SIG', role: 'signal'),
      TerminalDef(id: 'vcc', label: 'VCC', short: 'VCC', role: 'power'),
      TerminalDef(id: 'gnd', label: 'GND', short: 'GND', role: 'gnd'),
    ],
  ),
  ComponentCatalogEntry(
    type: 'lcd',
    label: 'Écran LCD 16×2',
    hint: 'SDA sur A4, SCL sur A5, VCC sur 5V, GND sur GND.',
    terminals: [
      TerminalDef(id: 'sda', label: 'SDA', short: 'SDA', role: 'signal'),
      TerminalDef(id: 'scl', label: 'SCL', short: 'SCL', role: 'signal'),
      TerminalDef(id: 'vcc', label: 'VCC', short: 'VCC', role: 'power'),
      TerminalDef(id: 'gnd', label: 'GND', short: 'GND', role: 'gnd'),
    ],
  ),
];

final Map<String, ComponentCatalogEntry> _catalogByType = {
  for (final entry in componentCatalog) entry.type: entry,
};

ComponentCatalogEntry catalogEntry(String type) => _catalogByType[type] ?? componentCatalog.first;

List<TerminalDef> terminalsOf(String type) => catalogEntry(type).terminals;

bool isKnownComponentType(String type) => _catalogByType.containsKey(type);

SimComponent createComponent(String type, String id) {
  final entry = catalogEntry(type);
  switch (type) {
    case 'led':
      return SimComponent(id: id, type: type, label: 'LED rouge', pin: '', color: 'red');
    case 'resistor':
      return SimComponent(id: id, type: type, label: 'Résistance 220 Ω', pin: '');
    case 'button':
      return SimComponent(id: id, type: type, label: 'Bouton', pin: '', mode: 'pullup');
    case 'lcd':
      return SimComponent(id: id, type: type, label: 'Écran LCD 16×2', pin: 'I2C', cols: 16, rows: 2);
    default:
      return SimComponent(id: id, type: type, label: entry.label, pin: '');
  }
}

/// Câblage d'origine d'un montage : chaque composant est relié d'après sa broche (pin).
List<Wire> defaultWires(List<SimComponent> components) {
  final wires = <Wire>[];
  var seq = 0;
  void add(String pin, String part, String terminal) {
    seq += 1;
    wires.add(Wire(id: 'dw$seq', from: WireEnd.board(pin), to: WireEnd.part(part, terminal)));
  }

  for (final component in components) {
    final rawPin = component.pin;
    final pin = rawPin == null || rawPin == '' ? null : boardPinTerminal(rawPin);
    switch (component.type) {
      case 'led':
        if (pin != null) {
          add(pin, component.id, 'anode');
          add('GND', component.id, 'cathode');
        }
        break;
      case 'button':
        if (pin != null) {
          add(pin, component.id, 'a');
          add('GND', component.id, 'b');
        }
        break;
      case 'potentiometer':
      case 'light':
        add('5V', component.id, 'vcc');
        if (pin != null) add(pin, component.id, 'sig');
        add('GND', component.id, 'gnd');
        break;
      case 'buzzer':
        if (pin != null) {
          add(pin, component.id, 'plus');
          add('GND', component.id, 'minus');
        }
        break;
      case 'servo':
        add('5V', component.id, 'vcc');
        if (pin != null) add(pin, component.id, 'sig');
        add('GND', component.id, 'gnd');
        break;
      case 'lcd':
        add('A4', component.id, 'sda');
        add('A5', component.id, 'scl');
        add('5V', component.id, 'vcc');
        add('GND', component.id, 'gnd');
        break;
      default:
        break;
    }
  }
  return wires;
}
