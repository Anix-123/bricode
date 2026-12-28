import 'dart:convert';
import 'dart:io';

import 'package:bricode_mobile/data/curriculum.dart';
import 'package:bricode_mobile/engine/components.dart';
import 'package:bricode_mobile/engine/virtual_board.dart';
import 'package:bricode_mobile/engine/wiring.dart';
import 'package:flutter_test/flutter_test.dart';

late Curriculum curriculum;

VirtualBoard labBoard(List<SimComponent> components, [List<Wire> wires = const []]) {
  return VirtualBoard(Preset(id: 'lab', label: 'Labo', description: 'Test', components: components, wires: wires));
}

SimComponent part(String id, String type, {String label = 'Composant', String? color, Object? pin = ''}) {
  return SimComponent(id: id, type: type, label: label, pin: pin, color: color);
}

void main() {
  setUpAll(() {
    final raw = File('assets/curriculum.json').readAsStringSync();
    curriculum = Curriculum.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  });

  test('garde une LED éteinte tant que sa cathode n’est pas reliée à GND', () {
    final board = labBoard([part('led1', 'led', color: 'red')]);
    board.prepareRun();
    board.setPinMode(8, 1);
    board.digitalWrite(8, true);
    expect(board.ledLevels['led1'], 0);

    board.addWire(const WireEnd.board('8'), const WireEnd.part('led1', 'anode'));
    expect(board.ledLevels['led1'], 0);
    expect(board.diagnostics.join(' '), contains('GND'));

    board.addWire(const WireEnd.board('GND'), const WireEnd.part('led1', 'cathode'));
    expect(board.ledLevels['led1'], 255);
    expect(board.diagnostics, isEmpty);
  });

  test('allume une LED placée derrière une résistance en série et suit le PWM', () {
    final board = labBoard([
      part('r1', 'resistor', label: 'Résistance 220 Ω'),
      part('led1', 'led', color: 'green', label: 'LED verte'),
    ]);
    board.addWire(const WireEnd.board('9'), const WireEnd.part('r1', 'a'));
    board.addWire(const WireEnd.part('r1', 'b'), const WireEnd.part('led1', 'anode'));
    board.addWire(const WireEnd.board('GND'), const WireEnd.part('led1', 'cathode'));
    board.prepareRun();
    board.setPinMode(9, 1);
    board.analogWrite(9, 128);
    expect(board.ledLevels['led1'], 128);
    expect(board.diagnostics, isEmpty);
  });

  test('éteint une LED dont l’anode est reliée à GND', () {
    final board = labBoard([part('led1', 'led')]);
    board.addWire(const WireEnd.board('GND'), const WireEnd.part('led1', 'anode'));
    board.addWire(const WireEnd.board('GND'), const WireEnd.part('led1', 'cathode'));
    board.prepareRun();
    board.setPinMode(8, 1);
    board.digitalWrite(8, true);
    expect(board.ledLevels['led1'], 0);
    expect(board.diagnostics.join(' '), contains('GND'));
  });

  test('lit le potentiomètre seulement quand SIG est relié à une entrée analogique', () {
    final board = labBoard([part('pot1', 'potentiometer', label: 'Potentiomètre')]);
    board.setPot('pot1', 100);
    expect(board.analogRead(14), 0);

    board.addWire(const WireEnd.board('5V'), const WireEnd.part('pot1', 'vcc'));
    board.addWire(const WireEnd.board('GND'), const WireEnd.part('pot1', 'gnd'));
    board.addWire(const WireEnd.board('A0'), const WireEnd.part('pot1', 'sig'));
    expect(board.analogRead(14), 1023);
    board.setPot('pot1', 0);
    expect(board.analogRead(14), 0);
    expect(board.diagnostics, isEmpty);
  });

  test('ne lit un bouton que s’il est relié à la broche et à GND', () {
    final board = labBoard([part('button1', 'button', label: 'Bouton')]);
    board.prepareRun();
    board.setPinMode(2, 2); // INPUT_PULLUP
    expect(board.digitalRead(2), 1);

    board.setButton('button1', true);
    expect(board.digitalRead(2), 1);

    board.addWire(const WireEnd.board('2'), const WireEnd.part('button1', 'a'));
    board.addWire(const WireEnd.board('GND'), const WireEnd.part('button1', 'b'));
    expect(board.digitalRead(2), 0);
    board.setButton('button1', false);
    expect(board.digitalRead(2), 1);
    expect(board.diagnostics, isEmpty);
  });

  test('joue le buzzer seulement si sa borne − est reliée à GND', () {
    final board = labBoard([part('buzzer1', 'buzzer', label: 'Buzzer')]);
    board.prepareRun();
    board.addWire(const WireEnd.board('8'), const WireEnd.part('buzzer1', 'plus'));
    board.tone(8, 440, 200);
    expect(board.buzzerPlaying, isFalse);

    board.addWire(const WireEnd.board('GND'), const WireEnd.part('buzzer1', 'minus'));
    board.tone(8, 440, 200);
    expect(board.buzzerPlaying, isTrue);
    expect(board.buzzerFrequency, 440);
  });

  test('attache le servomoteur uniquement si son signal est relié à la broche', () {
    final board = labBoard([part('servo1', 'servo', label: 'Servomoteur')]);
    board.prepareRun();
    board.servoAttach(9);
    expect(board.servoAttachedPin, isNull);

    board.addWire(const WireEnd.board('5V'), const WireEnd.part('servo1', 'vcc'));
    board.addWire(const WireEnd.board('GND'), const WireEnd.part('servo1', 'gnd'));
    board.addWire(const WireEnd.board('9'), const WireEnd.part('servo1', 'sig'));
    board.servoAttach(9);
    expect(board.servoAttachedPin, 9);
    board.servoWrite(90);
    expect(board.servoAngle, 90);
  });

  test('affiche sur le LCD seulement quand SDA est sur A4 et SCL sur A5', () {
    final board = labBoard([part('lcd1', 'lcd', label: 'Écran LCD 16×2', pin: 'I2C')]);
    board.prepareRun();
    board.lcdBacklight(true);
    board.lcdPrint('Bonjour');
    expect(board.lcd!.backlight, isFalse);
    expect(board.lcd!.lines[0].trim(), '');

    board.addWire(const WireEnd.board('A4'), const WireEnd.part('lcd1', 'sda'));
    board.addWire(const WireEnd.board('A5'), const WireEnd.part('lcd1', 'scl'));
    board.addWire(const WireEnd.board('5V'), const WireEnd.part('lcd1', 'vcc'));
    board.addWire(const WireEnd.board('GND'), const WireEnd.part('lcd1', 'gnd'));
    board.lcdBacklight(true);
    board.lcdPrint('Bonjour');
    expect(board.lcd!.backlight, isTrue);
    expect(board.lcd!.lines[0].trimRight(), 'Bonjour');
    expect(board.diagnostics, isEmpty);
  });

  test('gère l’ajout, le retrait et le nettoyage des composants du labo', () {
    final board = labBoard([]);
    expect(board.addComponent('led'), 'led1');
    board.addWire(const WireEnd.board('8'), const WireEnd.part('led1', 'anode'));
    board.addWire(const WireEnd.board('GND'), const WireEnd.part('led1', 'cathode'));
    expect(board.wires, hasLength(2));
    expect(board.diagnostics, isEmpty);

    board.removeWire(board.wires.first.id);
    expect(board.wires, hasLength(1));

    board.removeComponent('led1');
    expect(board.components, isEmpty);
    expect(board.wires, isEmpty);

    board.addComponent('button');
    board.addComponent('resistor');
    board.clearLab();
    expect(board.components, isEmpty);
  });

  test('refuse les fils en double et les fils d’une borne vers elle-même', () {
    final board = labBoard([part('led1', 'led')]);
    expect(board.addWire(const WireEnd.board('8'), const WireEnd.board('8')), isFalse);
    expect(board.addWire(const WireEnd.board('8'), const WireEnd.part('led1', 'anode')), isTrue);
    expect(board.addWire(const WireEnd.board('8'), const WireEnd.part('led1', 'anode')), isFalse);
    expect(board.addWire(const WireEnd.part('led1', 'anode'), const WireEnd.board('8')), isFalse);
    expect(board.wires, hasLength(1));
    board.resetWires();
    expect(board.wires, isEmpty);
  });

  test('donne un câblage complet et sans alerte à tous les montages des leçons', () {
    for (final preset in curriculum.presets) {
      final wires = defaultWires(preset.components);
      expect(diagnoseWiring(preset.components, wires), isEmpty, reason: 'Montage « ${preset.label} »');
    }
  });

  test('rétablit le câblage d’origine d’un montage de leçon', () {
    final preset = curriculum.presets.firstWhere((item) => item.id == 'led');
    final board = VirtualBoard(preset);
    final initial = board.wires.length;
    expect(initial, greaterThan(0));
    board.clearWires();
    expect(board.wires, isEmpty);
    board.resetWires();
    expect(board.wires, hasLength(initial));
  });
}
