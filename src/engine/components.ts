import type { ComponentCatalogEntry, ComponentType, SimComponent, TerminalDef, Wire, WireEnd } from '../types';
import { normalizePin } from './pins';

/** Positions des broches de la carte dans le repère SVG 360 × 224 de ArduinoBoard. */
const TOP_ROW = ['13', '12', '11', '10', '9', '8', '7', '6', '5', '4', '3', '2', '1', '0'];
const BOTTOM_ROW = ['A0', 'A1', 'A2', 'A3', 'A4', 'A5', '5V', 'GND', '3V3', 'RST'];

export const BOARD_PIN_POS: Record<string, { x: number; y: number }> = {};
TOP_ROW.forEach((id, index) => {
  BOARD_PIN_POS[id] = { x: 106 + index * 14.5, y: 39 };
});
BOTTOM_ROW.forEach((id, index) => {
  BOARD_PIN_POS[id] = { x: 110 + index * 20, y: 189 };
});

/** Broches de la carte qui peuvent recevoir un fil (la broche RST reste décorative). */
export const BOARD_TERMINAL_IDS: string[] = [...TOP_ROW, ...BOTTOM_ROW.slice(0, 9)];

/** Alimentation et masses virtuelles : un fil vers « GND » rejoint la masse de la carte. */
export const BOARD_TERMINAL_LABELS: Record<string, string> = {
  '5V': '5V',
  GND: 'GND',
  '3V3': '3V3'
};

export function boardTerminalLabel(id: string): string {
  return id === '5V' || id === 'GND' || id === '3V3' ? id : `Broche ${id}`;
}

/** Nom de la borne de la carte pour une broche de programme (8 → « 8 », 14 → « A0 »). */
export function boardPinTerminal(pin: number | string): string | null {
  if (typeof pin === 'string' && /^(5V|GND|3V3)$/i.test(pin.trim())) return pin.trim().toUpperCase();
  const n = normalizePin(pin);
  if (n >= 0 && n <= 13) return String(n);
  if (n >= 14 && n <= 19) return `A${n - 14}`;
  return null;
}

/** Clé unique d'une borne : « board:8 », « part:led1:anode ». */
export function endKey(end: WireEnd): string {
  return end.kind === 'board' ? `board:${end.pin}` : `part:${end.part}:${end.terminal}`;
}

/** Inverse de `endKey` : retrouve la borne à partir de sa clé (« board:8 », « part:led1:anode »). */
export function parseEndKey(key: string): WireEnd | null {
  if (key.startsWith('board:')) {
    const pin = key.slice('board:'.length);
    return BOARD_TERMINAL_IDS.includes(pin) ? boardEnd(pin) : null;
  }
  if (key.startsWith('part:')) {
    const [, part, terminal] = key.split(':');
    return part && terminal ? partEnd(part, terminal) : null;
  }
  return null;
}

export function boardEnd(pin: string): WireEnd {
  return { kind: 'board', pin };
}

export function partEnd(part: string, terminal: string): WireEnd {
  return { kind: 'part', part, terminal };
}

export const COMPONENT_CATALOG: ComponentCatalogEntry[] = [
  {
    type: 'led',
    label: 'LED',
    hint: 'S’allume quand sa borne + est reliée à une broche et sa borne − à GND.',
    terminals: [
      { id: 'anode', label: 'Anode (+)', short: '+', role: 'signal' },
      { id: 'cathode', label: 'Cathode (−)', short: '−', role: 'gnd' }
    ],
    defaults: { label: 'LED rouge', color: 'red' }
  },
  {
    type: 'resistor',
    label: 'Résistance',
    hint: 'Se place entre une broche et la borne + d’une LED. Elle laisse passer le courant.',
    terminals: [
      { id: 'a', label: 'Patte A', short: 'A', role: 'neutral' },
      { id: 'b', label: 'Patte B', short: 'B', role: 'neutral' }
    ],
    defaults: { label: 'Résistance 220 Ω' }
  },
  {
    type: 'button',
    label: 'Bouton poussoir',
    hint: 'Relie une patte à une broche et l’autre à GND. Lis-le avec INPUT_PULLUP.',
    terminals: [
      { id: 'a', label: 'Patte A', short: 'A', role: 'signal' },
      { id: 'b', label: 'Patte B', short: 'B', role: 'signal' }
    ],
    defaults: { label: 'Bouton', mode: 'pullup' }
  },
  {
    type: 'potentiometer',
    label: 'Potentiomètre',
    hint: 'VCC à 5V, GND à GND, et le curseur (SIG) sur une entrée analogique A0 à A5.',
    terminals: [
      { id: 'vcc', label: 'VCC', short: 'VCC', role: 'power' },
      { id: 'sig', label: 'Curseur (SIG)', short: 'SIG', role: 'signal' },
      { id: 'gnd', label: 'GND', short: 'GND', role: 'gnd' }
    ],
    defaults: { label: 'Potentiomètre' }
  },
  {
    type: 'light',
    label: 'Photorésistance',
    hint: 'VCC à 5V, GND à GND, et la sortie (SIG) sur une entrée analogique A0 à A5.',
    terminals: [
      { id: 'vcc', label: 'VCC', short: 'VCC', role: 'power' },
      { id: 'sig', label: 'Sortie (SIG)', short: 'SIG', role: 'signal' },
      { id: 'gnd', label: 'GND', short: 'GND', role: 'gnd' }
    ],
    defaults: { label: 'Photorésistance' }
  },
  {
    type: 'buzzer',
    label: 'Buzzer',
    hint: 'Borne + sur une broche numérique, borne − sur GND.',
    terminals: [
      { id: 'plus', label: 'Borne +', short: '+', role: 'signal' },
      { id: 'minus', label: 'Borne −', short: '−', role: 'gnd' }
    ],
    defaults: { label: 'Buzzer' }
  },
  {
    type: 'servo',
    label: 'Servomoteur',
    hint: 'Signal sur une broche PWM, VCC sur 5V, GND sur GND.',
    terminals: [
      { id: 'sig', label: 'Signal', short: 'SIG', role: 'signal' },
      { id: 'vcc', label: 'VCC', short: 'VCC', role: 'power' },
      { id: 'gnd', label: 'GND', short: 'GND', role: 'gnd' }
    ],
    defaults: { label: 'Servomoteur' }
  },
  {
    type: 'lcd',
    label: 'Écran LCD 16×2',
    hint: 'SDA sur A4, SCL sur A5, VCC sur 5V, GND sur GND.',
    terminals: [
      { id: 'sda', label: 'SDA', short: 'SDA', role: 'signal' },
      { id: 'scl', label: 'SCL', short: 'SCL', role: 'signal' },
      { id: 'vcc', label: 'VCC', short: 'VCC', role: 'power' },
      { id: 'gnd', label: 'GND', short: 'GND', role: 'gnd' }
    ],
    defaults: { label: 'Écran LCD 16×2', cols: 16, rows: 2, pin: 'I2C' }
  }
];

const CATALOG_BY_TYPE = new Map(COMPONENT_CATALOG.map((entry) => [entry.type, entry]));

export function catalogEntry(type: ComponentType): ComponentCatalogEntry {
  return CATALOG_BY_TYPE.get(type) ?? COMPONENT_CATALOG[0];
}

export function terminalsOf(type: ComponentType): TerminalDef[] {
  return catalogEntry(type).terminals;
}

export function createComponent(type: ComponentType, id: string): SimComponent {
  const entry = catalogEntry(type);
  return { pin: '', ...entry.defaults, id, type, label: entry.defaults.label ?? entry.label };
}

/**
 * Câblage d'origine d'un montage : chaque composant est relié d'après sa broche (pin).
 * Les montages des leçons n'ont pas de fils explicites et passent par cette fonction.
 */
export function defaultWires(components: SimComponent[]): Wire[] {
  const wires: Wire[] = [];
  let seq = 0;
  const add = (pin: string, part: string, terminal: string) => {
    wires.push({ id: `dw${++seq}`, from: boardEnd(pin), to: partEnd(part, terminal) });
  };
  for (const component of components) {
    const pin = component.pin === undefined || component.pin === '' ? null : boardPinTerminal(component.pin);
    switch (component.type) {
      case 'led':
        if (pin) {
          add(pin, component.id, 'anode');
          add('GND', component.id, 'cathode');
        }
        break;
      case 'button':
        if (pin) {
          add(pin, component.id, 'a');
          add('GND', component.id, 'b');
        }
        break;
      case 'potentiometer':
      case 'light':
        add('5V', component.id, 'vcc');
        if (pin) add(pin, component.id, 'sig');
        add('GND', component.id, 'gnd');
        break;
      case 'buzzer':
        if (pin) {
          add(pin, component.id, 'plus');
          add('GND', component.id, 'minus');
        }
        break;
      case 'servo':
        add('5V', component.id, 'vcc');
        if (pin) add(pin, component.id, 'sig');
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
