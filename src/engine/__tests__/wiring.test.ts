import { describe, expect, it } from 'vitest';
import rawCurriculum from '../../data/curriculum.json';
import type { Curriculum, Preset, SimComponent } from '../../types';
import { boardEnd, defaultWires, parseEndKey, partEnd } from '../components';
import { diagnoseWiring } from '../wiring';
import { VirtualBoard } from '../virtual-board';

const curriculum = rawCurriculum as unknown as Curriculum;

function labBoard(components: Partial<SimComponent>[], wires: Parameters<VirtualBoard['setWires']>[0] = []): VirtualBoard {
  const preset: Preset = {
    id: 'lab',
    label: 'Labo',
    description: 'Test',
    components: components.map((component, index) => ({
      id: component.id ?? `led${index + 1}`,
      type: component.type ?? 'led',
      label: component.label ?? 'Composant',
      pin: component.pin ?? '',
      ...component
    })),
    wires
  };
  return new VirtualBoard(preset);
}

describe('câblage interactif', () => {
  it('garde une LED éteinte tant que sa cathode n’est pas reliée à GND', () => {
    const board = labBoard([{ id: 'led1', type: 'led', color: 'red' }], []);
    board.prepareRun();
    board.pinMode(8, 1);
    board.digitalWrite(8, true);
    expect(board.getSnapshot().ledLevels.led1).toBe(0);

    board.addWire(boardEnd('8'), partEnd('led1', 'anode'));
    expect(board.getSnapshot().ledLevels.led1).toBe(0);
    expect(board.getSnapshot().diagnostics.join(' ')).toContain('GND');

    board.addWire(boardEnd('GND'), partEnd('led1', 'cathode'));
    expect(board.getSnapshot().ledLevels.led1).toBe(255);
    expect(board.getSnapshot().diagnostics).toEqual([]);
  });

  it('allume une LED placée derrière une résistance en série et suit le PWM', () => {
    const board = labBoard(
      [
        { id: 'r1', type: 'resistor', label: 'Résistance 220 Ω' },
        { id: 'led1', type: 'led', color: 'green', label: 'LED verte' }
      ],
      []
    );
    board.addWire(boardEnd('9'), partEnd('r1', 'a'));
    board.addWire(partEnd('r1', 'b'), partEnd('led1', 'anode'));
    board.addWire(boardEnd('GND'), partEnd('led1', 'cathode'));
    board.prepareRun();
    board.pinMode(9, 1);
    board.analogWrite(9, 128);
    expect(board.getSnapshot().ledLevels.led1).toBe(128);
    expect(board.getSnapshot().diagnostics).toEqual([]);
  });

  it('éteint une LED dont l’anode est reliée à GND', () => {
    const board = labBoard([{ id: 'led1', type: 'led', pin: '' }], []);
    board.addWire(boardEnd('GND'), partEnd('led1', 'anode'));
    board.addWire(boardEnd('GND'), partEnd('led1', 'cathode'));
    board.prepareRun();
    board.pinMode(8, 1);
    board.digitalWrite(8, true);
    expect(board.getSnapshot().ledLevels.led1).toBe(0);
    expect(board.getSnapshot().diagnostics.join(' ')).toContain('GND');
  });

  it('lit le potentiomètre seulement quand SIG est relié à une entrée analogique', () => {
    const board = labBoard([{ id: 'pot1', type: 'potentiometer', label: 'Potentiomètre' }], []);
    board.setPot('pot1', 100);
    expect(board.analogRead(14)).toBe(0);

    board.addWire(boardEnd('5V'), partEnd('pot1', 'vcc'));
    board.addWire(boardEnd('GND'), partEnd('pot1', 'gnd'));
    board.addWire(boardEnd('A0'), partEnd('pot1', 'sig'));
    expect(board.analogRead(14)).toBe(1023);
    board.setPot('pot1', 0);
    expect(board.analogRead(14)).toBe(0);
    expect(board.getSnapshot().diagnostics).toEqual([]);
  });

  it('ne lit un bouton que s’il est relié à la broche et à GND', () => {
    const board = labBoard([{ id: 'button1', type: 'button', label: 'Bouton' }], []);
    board.prepareRun();
    board.pinMode(2, 2); // INPUT_PULLUP
    expect(board.digitalRead(2)).toBe(1);

    board.setButton('button1', true);
    expect(board.digitalRead(2)).toBe(1);

    board.addWire(boardEnd('2'), partEnd('button1', 'a'));
    board.addWire(boardEnd('GND'), partEnd('button1', 'b'));
    expect(board.digitalRead(2)).toBe(0);
    board.setButton('button1', false);
    expect(board.digitalRead(2)).toBe(1);
    expect(board.getSnapshot().diagnostics).toEqual([]);
  });

  it('joue le buzzer seulement si sa borne − est reliée à GND', () => {
    const board = labBoard([{ id: 'buzzer1', type: 'buzzer', label: 'Buzzer' }], []);
    board.prepareRun();
    board.addWire(boardEnd('8'), partEnd('buzzer1', 'plus'));
    board.tone(8, 440, 200);
    expect(board.getSnapshot().buzzer.playing).toBe(false);

    board.addWire(boardEnd('GND'), partEnd('buzzer1', 'minus'));
    board.tone(8, 440, 200);
    expect(board.getSnapshot().buzzer.playing).toBe(true);
    expect(board.getSnapshot().buzzer.frequency).toBe(440);
  });

  it('attache le servomoteur uniquement si son signal est relié à la broche', () => {
    const board = labBoard([{ id: 'servo1', type: 'servo', label: 'Servomoteur' }], []);
    board.prepareRun();
    board.servoAttach(9);
    expect(board.getSnapshot().servo.attachedPin).toBeNull();

    board.addWire(boardEnd('5V'), partEnd('servo1', 'vcc'));
    board.addWire(boardEnd('GND'), partEnd('servo1', 'gnd'));
    board.addWire(boardEnd('9'), partEnd('servo1', 'sig'));
    board.servoAttach(9);
    expect(board.getSnapshot().servo.attachedPin).toBe(9);
    board.servoWrite(90);
    expect(board.getSnapshot().servo.angle).toBe(90);
  });

  it('affiche sur le LCD seulement quand SDA est sur A4 et SCL sur A5', () => {
    const board = labBoard([{ id: 'lcd1', type: 'lcd', label: 'Écran LCD 16×2', cols: 16, rows: 2 }], []);
    board.prepareRun();
    board.lcdBacklight(true);
    board.lcdPrint('Bonjour');
    expect(board.getSnapshot().lcd!.backlight).toBe(false);
    expect(board.getSnapshot().lcd!.lines[0].trim()).toBe('');

    board.addWire(boardEnd('A4'), partEnd('lcd1', 'sda'));
    board.addWire(boardEnd('A5'), partEnd('lcd1', 'scl'));
    board.addWire(boardEnd('5V'), partEnd('lcd1', 'vcc'));
    board.addWire(boardEnd('GND'), partEnd('lcd1', 'gnd'));
    board.lcdBacklight(true);
    board.lcdPrint('Bonjour');
    expect(board.getSnapshot().lcd!.backlight).toBe(true);
    expect(board.getSnapshot().lcd!.lines[0].trimEnd()).toBe('Bonjour');
    expect(board.getSnapshot().diagnostics).toEqual([]);
  });

  it('gère l’ajout, le retrait et le nettoyage des composants du labo', () => {
    const board = labBoard([], []);
    const id = board.addComponent('led');
    expect(id).toBe('led1');
    board.addWire(boardEnd('8'), partEnd('led1', 'anode'));
    board.addWire(boardEnd('GND'), partEnd('led1', 'cathode'));
    expect(board.getSnapshot().wires).toHaveLength(2);
    expect(board.getSnapshot().diagnostics).toEqual([]);

    board.removeWire(board.getSnapshot().wires[0].id);
    expect(board.getSnapshot().wires).toHaveLength(1);

    board.removeComponent('led1');
    expect(board.getSnapshot().components).toEqual([]);
    expect(board.getSnapshot().wires).toEqual([]);

    board.addComponent('button');
    board.addComponent('resistor');
    board.clearLab();
    expect(board.getSnapshot().components).toEqual([]);
  });

  it('refuse les fils en double et les fils d’une borne vers elle-même', () => {
    const board = labBoard([{ id: 'led1', type: 'led' }], []);
    expect(board.addWire(boardEnd('8'), boardEnd('8'))).toBe(false);
    expect(board.addWire(boardEnd('8'), partEnd('led1', 'anode'))).toBe(true);
    expect(board.addWire(boardEnd('8'), partEnd('led1', 'anode'))).toBe(false);
    expect(board.addWire(partEnd('led1', 'anode'), boardEnd('8'))).toBe(false);
    expect(board.getSnapshot().wires).toHaveLength(1);
    board.resetWires();
    expect(board.getSnapshot().wires).toEqual([]);
  });

  it('donne un câblage complet et sans alerte à tous les montages des leçons', () => {
    for (const preset of curriculum.presets) {
      const wires = defaultWires(preset.components);
      expect(diagnoseWiring(preset.components, wires), `Montage « ${preset.label} »`).toEqual([]);
    }
  });

  it('rétablit le câblage d’origine d’un montage de leçon', () => {
    const preset = curriculum.presets.find((item) => item.id === 'led')!;
    const board = new VirtualBoard(preset);
    const initial = board.getSnapshot().wires.length;
    expect(initial).toBeGreaterThan(0);
    board.clearWires();
    expect(board.getSnapshot().wires).toHaveLength(0);
    board.resetWires();
    expect(board.getSnapshot().wires).toHaveLength(initial);
  });

  it('place et déplace un composant du labo sur le canevas sans perdre ses fils', () => {
    const board = labBoard([], []);
    const id = board.addComponent('led', { x: 24, y: 250 })!;
    expect(board.getSnapshot().components[0]).toMatchObject({ x: 24, y: 250 });
    board.addWire(boardEnd('8'), partEnd(id, 'anode'));
    const before = board.getSnapshot().revision;
    board.moveComponent(id, 40.4, -5);
    expect(board.getSnapshot().components[0]).toMatchObject({ x: 40, y: 0 });
    expect(board.getSnapshot().wires).toHaveLength(1);
    expect(board.getSnapshot().revision).toBeGreaterThan(before);
    board.moveComponent('inconnu', 10, 10);
    expect(board.getSnapshot().components).toHaveLength(1);
  });

  it('retrouve une borne depuis la clé d’un terminal', () => {
    expect(parseEndKey('board:8')).toEqual(boardEnd('8'));
    expect(parseEndKey('part:led1:anode')).toEqual(partEnd('led1', 'anode'));
    expect(parseEndKey('board:RST')).toBeNull();
    expect(parseEndKey('part:led1')).toBeNull();
    expect(parseEndKey('autre')).toBeNull();
  });
});
