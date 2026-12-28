import type { SimComponent, Wire, WireEnd } from '../types';
import { BOARD_TERMINAL_IDS, boardEnd, endKey, partEnd } from './components';
import { normalizePin } from './pins';

export interface NetAnalysis {
  /** Deux bornes sont-elles reliées par un fil, une résistance ou un bouton appuyé ? */
  same(a: WireEnd, b: WireEnd): boolean;
  /** Bornes de la carte présentes dans le même réseau électrique. */
  pins(end: WireEnd): string[];
  /** Une borne est-elle reliée à au moins une autre borne ? */
  connected(end: WireEnd): boolean;
}

/**
 * Construit le réseau électrique : fils + résistances (toujours passantes)
 * + boutons poussoirs listés dans `closedParts` (appuyés).
 */
export function analyzeWiring(
  components: SimComponent[],
  wires: Wire[],
  closedParts: Iterable<string> = []
): NetAnalysis {
  const parent = new Map<string, string>();

  const find = (start: string): string => {
    let root = start;
    while ((parent.get(root) ?? root) !== root) root = parent.get(root)!;
    let current = start;
    while (current !== root) {
      const next = parent.get(current) ?? current;
      parent.set(current, root);
      current = next;
    }
    return root;
  };

  const union = (a: string, b: string) => {
    const ra = find(a);
    const rb = find(b);
    if (ra !== rb) parent.set(ra, rb);
  };

  const connectedKeys = new Set<string>();
  for (const wire of wires) {
    const a = endKey(wire.from);
    const b = endKey(wire.to);
    connectedKeys.add(a);
    connectedKeys.add(b);
    union(a, b);
  }
  for (const component of components) {
    if (component.type === 'resistor') {
      const a = endKey(partEnd(component.id, 'a'));
      const b = endKey(partEnd(component.id, 'b'));
      connectedKeys.add(a);
      connectedKeys.add(b);
      union(a, b);
    }
  }
  for (const id of closedParts) {
    const component = components.find((item) => item.id === id && item.type === 'button');
    if (!component) continue;
    union(endKey(partEnd(id, 'a')), endKey(partEnd(id, 'b')));
  }

  const pinsByRoot = new Map<string, string[]>();
  for (const pin of BOARD_TERMINAL_IDS) {
    const root = find(`board:${pin}`);
    const list = pinsByRoot.get(root);
    if (list) list.push(pin);
    else pinsByRoot.set(root, [pin]);
  }

  return {
    same(a, b) {
      return find(endKey(a)) === find(endKey(b));
    },
    pins(end) {
      return pinsByRoot.get(find(endKey(end))) ?? [];
    },
    connected(end) {
      return connectedKeys.has(endKey(end));
    }
  };
}

/** Niveau lumineux (0 à 255) d'une LED d'après ses fils et les sorties des broches. */
export function ledLevel(net: NetAnalysis, component: SimComponent, outputs: Map<number, number>): number {
  const anode = partEnd(component.id, 'anode');
  const cathode = partEnd(component.id, 'cathode');
  const gnd = boardEnd('GND');
  if (net.same(anode, cathode) || net.same(anode, gnd)) return 0;
  if (!net.same(cathode, gnd)) return 0;
  let level = 0;
  for (const pin of net.pins(anode)) {
    if (pin === 'GND') return 0;
    if (pin === '5V') level = Math.max(level, 255);
    else if (pin === '3V3') level = Math.max(level, 170);
    else {
      const number = normalizePin(pin);
      if (number >= 0 && outputs.has(number)) level = Math.max(level, outputs.get(number) ?? 0);
    }
  }
  return Math.max(0, Math.min(255, level));
}

export type ButtonSense = 'low' | 'high' | null;

/** Effet d'un bouton appuyé sur une broche : tirée vers GND (low) ou vers 5V (high). */
export function buttonSense(
  net: NetAnalysis,
  pinTerminal: string,
  components: SimComponent[],
  isPressed: (id: string) => boolean
): ButtonSense {
  const pin = boardEnd(pinTerminal);
  const gnd = boardEnd('GND');
  const vcc = boardEnd('5V');
  for (const component of components) {
    if (component.type !== 'button' || !isPressed(component.id)) continue;
    const a = partEnd(component.id, 'a');
    const b = partEnd(component.id, 'b');
    const legs: Array<[WireEnd, WireEnd]> = [
      [a, b],
      [b, a]
    ];
    for (const [atPin, other] of legs) {
      if (!net.same(pin, atPin)) continue;
      if (net.same(other, gnd)) return 'low';
      if (net.same(other, vcc)) return 'high';
    }
  }
  return null;
}

/** Vérifie qu'un écran LCD est relié en I2C : SDA sur A4 et SCL sur A5. */
export function lcdWired(net: NetAnalysis, component: SimComponent): boolean {
  return (
    net.same(partEnd(component.id, 'sda'), boardEnd('A4')) &&
    net.same(partEnd(component.id, 'scl'), boardEnd('A5'))
  );
}

const ANALOG_PINS = new Set(['A0', 'A1', 'A2', 'A3', 'A4', 'A5']);

/**
 * Liste courte en français des branchements manquants ou suspects.
 * Un montage complet ne produit aucun message.
 */
export function diagnoseWiring(components: SimComponent[], wires: Wire[]): string[] {
  if (components.length === 0) return [];
  const net = analyzeWiring(components, wires);
  const messages: string[] = [];
  const gnd = boardEnd('GND');
  const vcc = boardEnd('5V');

  for (const c of components) {
    const label = c.label;
    switch (c.type) {
      case 'led': {
        const anode = partEnd(c.id, 'anode');
        const cathode = partEnd(c.id, 'cathode');
        const anodePins = net.pins(anode);
        const hasDrive = anodePins.some((pin) => pin === '5V' || pin === '3V3' || (pin !== 'GND' && normalizePin(pin) >= 0));
        if (net.same(anode, gnd)) messages.push(`${label} : la borne + est reliée à GND, elle ne peut pas s’allumer.`);
        else if (!hasDrive) messages.push(`${label} : relie la borne + à une broche.`);
        if (!net.same(cathode, gnd)) messages.push(`${label} : relie la borne − à GND.`);
        break;
      }
      case 'resistor': {
        const a = partEnd(c.id, 'a');
        const b = partEnd(c.id, 'b');
        if (!net.connected(a) && !net.connected(b)) messages.push(`${label} : place ses deux pattes dans le circuit.`);
        else if (!net.connected(a) || !net.connected(b)) messages.push(`${label} : une patte n’est reliée à rien.`);
        break;
      }
      case 'button': {
        const a = partEnd(c.id, 'a');
        const b = partEnd(c.id, 'b');
        if (!net.connected(a) && !net.connected(b)) {
          messages.push(`${label} : relie une patte à une broche et l’autre à GND.`);
        } else {
          const aPins = net.pins(a);
          const bPins = net.pins(b);
          const legs = [aPins, bPins];
          const onSignal = legs.some((pins) => pins.some((pin) => pin !== 'GND' && pin !== '5V' && pin !== '3V3' && normalizePin(pin) >= 0));
          const toGnd = net.same(a, gnd) || net.same(b, gnd);
          const toVcc = net.same(a, vcc) || net.same(b, vcc);
          if (!onSignal) messages.push(`${label} : aucune patte n’est reliée à une broche.`);
          if (!toGnd && !toVcc) messages.push(`${label} : relie une patte à GND.`);
          if (net.same(a, b)) messages.push(`${label} : ses deux pattes sont reliées ensemble, il ne fait rien.`);
        }
        break;
      }
      case 'potentiometer':
      case 'light': {
        const sig = partEnd(c.id, 'sig');
        const sigPins = net.pins(sig);
        if (!sigPins.some((pin) => ANALOG_PINS.has(pin))) messages.push(`${label} : relie la borne SIG à une entrée analogique (A0 à A5).`);
        if (!net.same(partEnd(c.id, 'vcc'), vcc)) messages.push(`${label} : relie VCC à 5V.`);
        if (!net.same(partEnd(c.id, 'gnd'), gnd)) messages.push(`${label} : relie GND à GND.`);
        break;
      }
      case 'buzzer': {
        const plusPins = net.pins(partEnd(c.id, 'plus'));
        const onSignal = plusPins.some((pin) => pin !== 'GND' && pin !== '5V' && pin !== '3V3' && normalizePin(pin) >= 0);
        if (!onSignal) messages.push(`${label} : relie la borne + à une broche numérique.`);
        if (!net.same(partEnd(c.id, 'minus'), gnd)) messages.push(`${label} : relie la borne − à GND.`);
        break;
      }
      case 'servo': {
        const sigPins = net.pins(partEnd(c.id, 'sig'));
        const onSignal = sigPins.some((pin) => pin !== 'GND' && pin !== '5V' && pin !== '3V3' && normalizePin(pin) >= 0);
        if (!onSignal) messages.push(`${label} : relie SIG à une broche (PWM de préférence).`);
        if (!net.same(partEnd(c.id, 'vcc'), vcc)) messages.push(`${label} : relie VCC à 5V.`);
        if (!net.same(partEnd(c.id, 'gnd'), gnd)) messages.push(`${label} : relie GND à GND.`);
        break;
      }
      case 'lcd': {
        if (!net.same(partEnd(c.id, 'sda'), boardEnd('A4'))) messages.push(`${label} : relie SDA à A4.`);
        if (!net.same(partEnd(c.id, 'scl'), boardEnd('A5'))) messages.push(`${label} : relie SCL à A5.`);
        if (!net.same(partEnd(c.id, 'vcc'), vcc)) messages.push(`${label} : relie VCC à 5V.`);
        if (!net.same(partEnd(c.id, 'gnd'), gnd)) messages.push(`${label} : relie GND à GND.`);
        break;
      }
      default:
        break;
    }
  }
  return messages;
}
