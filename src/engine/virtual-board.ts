import type { ComponentType, Preset, SimComponent, Wire, WireEnd } from '../types';
import { boardEnd, boardPinTerminal, COMPONENT_CATALOG, createComponent, defaultWires, endKey, partEnd } from './components';
import { analyzeWiring, buttonSense, diagnoseWiring, lcdWired, ledLevel } from './wiring';

export interface PinSnapshot {
  mode: number;
  output: number;
}

export interface LcdSnapshot {
  cols: number;
  rows: number;
  lines: string[];
  cursorCol: number;
  cursorRow: number;
  backlight: boolean;
}

export interface SimSnapshot {
  running: boolean;
  time: number;
  pins: Record<number, PinSnapshot>;
  buttons: Record<string, boolean>;
  pots: Record<string, number>;
  lights: Record<string, number>;
  ledLevels: Record<string, number>;
  serial: string[];
  lcd: LcdSnapshot | null;
  buzzer: { playing: boolean; frequency: number; pin: number | null };
  servo: { angle: number; attachedPin: number | null };
  components: SimComponent[];
  wires: Wire[];
  diagnostics: string[];
  revision: number;
  error: string | null;
}

const MAX_SERIAL_LINES = 350;
const MAX_SERIAL_CHARS = 180;

const LED_VARIANTS: Array<{ color: SimComponent['color']; label: string }> = [
  { color: 'red', label: 'LED rouge' },
  { color: 'yellow', label: 'LED jaune' },
  { color: 'green', label: 'LED verte' },
  { color: 'amber', label: 'LED orange' }
];

/**
 * Carte Arduino virtuelle : broches, composants du montage, fils et état visible.
 * Le moteur d'exécution écrit dans cette classe, l'interface React l'observe.
 */
export class VirtualBoard {
  private components: SimComponent[];
  private wires: Wire[];
  private readonly presetWires: Wire[] | null;
  private wireSeq = 0;
  private revision = 0;
  private readonly listeners = new Set<() => void>();

  private snapshot: SimSnapshot;
  private running = false;
  private time = 0;

  private pinModes = new Map<number, number>();
  private outputs = new Map<number, number>();

  private buttonStates = new Map<string, boolean>();
  private potValues = new Map<string, number>();
  private lightValues = new Map<string, number>();

  private serialLines: string[] = [];
  private serialLineOpen = false;

  private lcdState: LcdSnapshot | null = null;

  private buzzer = { playing: false, frequency: 0, pin: null as number | null, endTime: null as number | null };
  private servo = { angle: 0, attachedPin: null as number | null };

  private error: string | null = null;

  // Méthodes liées : utilisables directement avec useSyncExternalStore.
  subscribe = (listener: () => void): (() => void) => {
    this.listeners.add(listener);
    return () => this.listeners.delete(listener);
  };

  getSnapshot = (): SimSnapshot => this.snapshot;

  constructor(preset: Preset) {
    this.components = preset.components.map((component) => ({ ...component }));
    // Un montage de leçon n'a pas de fils explicites : on les déduit des broches.
    this.presetWires = preset.wires ? preset.wires.map((wire) => ({ ...wire, from: { ...wire.from }, to: { ...wire.to } })) : null;
    this.wires = this.presetWires ? this.presetWires.map((wire) => ({ ...wire, from: { ...wire.from }, to: { ...wire.to } })) : defaultWires(this.components);
    this.syncComponentState();
    this.snapshot = this.buildSnapshot();
  }

  private syncComponentState(): void {
    for (const c of this.components) {
      if (c.type === 'button' && !this.buttonStates.has(c.id)) this.buttonStates.set(c.id, false);
      if (c.type === 'potentiometer' && !this.potValues.has(c.id)) this.potValues.set(c.id, 50);
      if (c.type === 'light' && !this.lightValues.has(c.id)) this.lightValues.set(c.id, 80);
      if (c.type === 'lcd') {
        const cols = c.cols ?? 16;
        const rows = c.rows ?? 2;
        if (!this.lcdState || this.lcdState.cols !== cols || this.lcdState.rows !== rows) {
          this.lcdState = {
            cols,
            rows,
            lines: Array.from({ length: rows }, () => ' '.repeat(cols)),
            cursorCol: 0,
            cursorRow: 0,
            backlight: false
          };
        }
      }
    }
    for (const id of [...this.buttonStates.keys()]) if (!this.components.some((c) => c.id === id)) this.buttonStates.delete(id);
    for (const id of [...this.potValues.keys()]) if (!this.components.some((c) => c.id === id)) this.potValues.delete(id);
    for (const id of [...this.lightValues.keys()]) if (!this.components.some((c) => c.id === id)) this.lightValues.delete(id);
    if (this.lcdState && !this.components.some((c) => c.type === 'lcd')) this.lcdState = null;
  }

  private buildSnapshot(): SimSnapshot {
    const pins: Record<number, PinSnapshot> = {};
    for (const [pin, output] of this.outputs) {
      pins[pin] = { mode: this.pinModes.get(pin) ?? 0, output };
    }
    const net = analyzeWiring(this.components, this.wires);
    const ledLevels: Record<string, number> = {};
    for (const component of this.components) {
      if (component.type === 'led') ledLevels[component.id] = ledLevel(net, component, this.outputs);
    }
    return {
      running: this.running,
      time: this.time,
      pins,
      buttons: Object.fromEntries(this.buttonStates),
      pots: Object.fromEntries(this.potValues),
      lights: Object.fromEntries(this.lightValues),
      ledLevels,
      serial: [...this.serialLines],
      lcd: this.lcdState ? { ...this.lcdState, lines: [...this.lcdState.lines] } : null,
      buzzer: { playing: this.buzzer.playing, frequency: this.buzzer.frequency, pin: this.buzzer.pin },
      servo: { angle: this.servo.angle, attachedPin: this.servo.attachedPin },
      components: this.components.map((component) => ({ ...component })),
      wires: this.wires.map((wire) => ({ ...wire, from: { ...wire.from }, to: { ...wire.to } })),
      diagnostics: diagnoseWiring(this.components, this.wires),
      revision: this.revision,
      error: this.error
    };
  }

  private notify(): void {
    this.snapshot = this.buildSnapshot();
    for (const listener of this.listeners) listener();
  }

  private net() {
    return analyzeWiring(this.components, this.wires);
  }

  // ---------------------------------------------------------------------------
  // Câblage et composants (atelier et labo)
  // ---------------------------------------------------------------------------

  private bump(): void {
    this.revision += 1;
  }

  setWires(wires: Wire[]): void {
    this.wires = wires.map((wire) => ({ ...wire, from: { ...wire.from }, to: { ...wire.to } }));
    this.syncComponentState();
    this.bump();
    this.notify();
  }

  addWire(from: WireEnd, to: WireEnd): boolean {
    if (endKey(from) === endKey(to)) return false;
    const duplicate = this.wires.some(
      (wire) =>
        (endKey(wire.from) === endKey(from) && endKey(wire.to) === endKey(to)) ||
        (endKey(wire.from) === endKey(to) && endKey(wire.to) === endKey(from))
    );
    if (duplicate) return false;
    let id = '';
    do {
      id = `w${++this.wireSeq}`;
    } while (this.wires.some((wire) => wire.id === id));
    this.wires.push({ id, from: { ...from }, to: { ...to } });
    this.bump();
    this.notify();
    return true;
  }

  removeWire(id: string): void {
    const next = this.wires.filter((wire) => wire.id !== id);
    if (next.length === this.wires.length) return;
    this.wires = next;
    this.bump();
    this.notify();
  }

  clearWires(): void {
    if (this.wires.length === 0) return;
    this.wires = [];
    this.bump();
    this.notify();
  }

  /** Montage de leçon : rétablit le câblage d'origine. Labo : retire tous les fils. */
  resetWires(): void {
    this.wires = this.presetWires
      ? this.presetWires.map((wire) => ({ ...wire, from: { ...wire.from }, to: { ...wire.to } }))
      : defaultWires(this.components);
    this.bump();
    this.notify();
  }

  addComponent(type: ComponentType, position?: { x: number; y: number }): string | null {
    if (!COMPONENT_CATALOG.some((entry) => entry.type === type)) return null;
    let index = 1;
    while (this.components.some((component) => component.id === `${type}${index}`)) index += 1;
    const id = `${type}${index}`;
    const component = createComponent(type, id);
    if (type === 'led') {
      const variant = LED_VARIANTS[this.components.filter((c) => c.type === 'led').length % LED_VARIANTS.length];
      component.color = variant.color;
      component.label = variant.label;
    }
    if (position) {
      component.x = Math.max(0, Math.round(position.x));
      component.y = Math.max(0, Math.round(position.y));
    }
    this.components.push(component);
    this.syncComponentState();
    this.bump();
    this.notify();
    return id;
  }

  /** Déplace un composant sur le canevas du labo (les fils suivent leurs bornes). */
  moveComponent(id: string, x: number, y: number): void {
    const component = this.components.find((c) => c.id === id);
    if (!component) return;
    const nextX = Math.max(0, Math.round(x));
    const nextY = Math.max(0, Math.round(y));
    if (component.x === nextX && component.y === nextY) return;
    component.x = nextX;
    component.y = nextY;
    this.bump();
    this.notify();
  }

  removeComponent(id: string): void {
    if (!this.components.some((component) => component.id === id)) return;
    this.components = this.components.filter((component) => component.id !== id);
    this.wires = this.wires.filter(
      (wire) =>
        !(wire.from.kind === 'part' && wire.from.part === id) && !(wire.to.kind === 'part' && wire.to.part === id)
    );
    this.syncComponentState();
    this.bump();
    this.notify();
  }

  clearLab(): void {
    if (this.components.length === 0 && this.wires.length === 0) return;
    this.components = [];
    this.wires = [];
    this.syncComponentState();
    this.bump();
    this.notify();
  }

  // ---------------------------------------------------------------------------
  // Cycle de vie d'une exécution
  // ---------------------------------------------------------------------------

  /** Prépare une nouvelle exécution. Les réglages des capteurs sont conservés. */
  prepareRun(): void {
    this.running = true;
    this.time = 0;
    this.error = null;
    this.pinModes.clear();
    this.outputs.clear();
    for (const key of this.buttonStates.keys()) this.buttonStates.set(key, false);
    this.serialLines = [];
    this.serialLineOpen = false;
    this.buzzer = { playing: false, frequency: 0, pin: null, endTime: null };
    this.servo = { angle: 0, attachedPin: null };
    if (this.lcdState) {
      this.lcdState = {
        ...this.lcdState,
        lines: Array.from({ length: this.lcdState.rows }, () => ' '.repeat(this.lcdState!.cols)),
        cursorCol: 0,
        cursorRow: 0,
        backlight: false
      };
    }
    this.notify();
  }

  stopRun(error: string | null = null): void {
    this.running = false;
    this.error = error;
    this.buzzer.playing = false;
    this.buzzer.endTime = null;
    this.notify();
  }

  advanceTime(ms: number): void {
    this.time += ms;
    if (this.buzzer.playing && this.buzzer.endTime !== null && this.time >= this.buzzer.endTime) {
      this.buzzer.playing = false;
      this.buzzer.endTime = null;
    }
    this.notify();
  }

  // ---------------------------------------------------------------------------
  // Interaction avec l'utilisateur
  // ---------------------------------------------------------------------------

  setButton(id: string, pressed: boolean): void {
    if (!this.buttonStates.has(id)) return;
    this.buttonStates.set(id, pressed);
    this.notify();
  }

  setPot(id: string, percent: number): void {
    if (!this.potValues.has(id)) return;
    this.potValues.set(id, Math.max(0, Math.min(100, percent)));
    this.notify();
  }

  setLight(id: string, percent: number): void {
    if (!this.lightValues.has(id)) return;
    this.lightValues.set(id, Math.max(0, Math.min(100, percent)));
    this.notify();
  }

  clearSerial(): void {
    this.serialLines = [];
    this.serialLineOpen = false;
    this.notify();
  }

  // ---------------------------------------------------------------------------
  // Broches et signaux
  // ---------------------------------------------------------------------------

  pinMode(pin: number, mode: number): void {
    if (pin < 0) return;
    this.pinModes.set(pin, mode);
    if (!this.outputs.has(pin)) this.outputs.set(pin, 0);
    this.notify();
  }

  digitalWrite(pin: number, value: boolean): void {
    if (pin < 0) return;
    this.outputs.set(pin, value ? 255 : 0);
    this.notify();
  }

  analogWrite(pin: number, value: number): void {
    if (pin < 0) return;
    const v = Math.max(0, Math.min(255, Math.round(value)));
    this.outputs.set(pin, v);
    this.notify();
  }

  digitalRead(pin: number): number {
    if (pin < 0) return 0;
    const mode = this.pinModes.get(pin) ?? 0;
    const pullup = mode === 2; // INPUT_PULLUP
    const pinTerminal = boardPinTerminal(pin);
    if (pinTerminal && /^(A[0-5]|\d+|5V|GND|3V3)$/.test(pinTerminal)) {
      const net = this.net();
      const sense = buttonSense(net, pinTerminal, this.components, (id) => this.buttonStates.get(id) ?? false);
      if (sense === 'low') return 0;
      if (sense === 'high') return 1;
    }
    if (pullup) return 1;
    if (this.hasWiredSensor(pin)) return this.analogRead(pin) >= 512 ? 1 : 0;
    return (this.outputs.get(pin) ?? 0) >= 128 ? 1 : 0;
  }

  private hasWiredSensor(pin: number): boolean {
    const pinTerminal = boardPinTerminal(pin);
    if (!pinTerminal) return false;
    const net = this.net();
    const pinEnd = boardEnd(pinTerminal);
    return this.components.some(
      (c) => (c.type === 'potentiometer' || c.type === 'light') && net.same(partEnd(c.id, 'sig'), pinEnd)
    );
  }

  analogRead(pin: number): number {
    if (pin < 0) return 0;
    const pinTerminal = boardPinTerminal(pin);
    if (!pinTerminal) return 0;
    const net = this.net();
    const pinEnd = boardEnd(pinTerminal);
    for (const sensor of this.components) {
      if (sensor.type !== 'potentiometer' && sensor.type !== 'light') continue;
      const sig = partEnd(sensor.id, 'sig');
      if (!net.same(sig, pinEnd)) continue;
      if (net.same(sig, boardEnd('GND'))) return 0;
      if (net.same(sig, boardEnd('5V'))) return 1023;
      const percent = sensor.type === 'potentiometer' ? (this.potValues.get(sensor.id) ?? 50) : (this.lightValues.get(sensor.id) ?? 80);
      return Math.round((percent / 100) * 1023);
    }
    if (net.same(pinEnd, boardEnd('GND'))) return 0;
    if (net.same(pinEnd, boardEnd('5V'))) return 1023;
    return 0;
  }

  // ---------------------------------------------------------------------------
  // Moniteur série
  // ---------------------------------------------------------------------------

  serialPrint(text: string, newline: boolean): void {
    const clean = text.replace(/\r/g, '');
    const chunks = clean.split('\n');
    // On traite les retours à la ligne internes comme des println successifs.
    for (let i = 0; i < chunks.length; i++) {
      const isLast = i === chunks.length - 1;
      this.appendSerial(chunks[i], isLast ? newline : true);
    }
    this.serialLines = this.serialLines.slice(-MAX_SERIAL_LINES);
    this.notify();
  }

  private appendSerial(text: string, newline: boolean): void {
    if (newline) {
      if (this.serialLineOpen && this.serialLines.length > 0) {
        this.serialLines[this.serialLines.length - 1] += text;
      } else {
        this.serialLines.push(text);
      }
      this.serialLineOpen = false;
      return;
    }
    if (!text) return;
    if (this.serialLineOpen && this.serialLines.length > 0) {
      this.serialLines[this.serialLines.length - 1] += text;
    } else {
      this.serialLines.push(text);
      this.serialLineOpen = true;
    }
  }

  // ---------------------------------------------------------------------------
  // Buzzer et servo
  // ---------------------------------------------------------------------------

  private wiredBuzzer(pin: number): SimComponent | undefined {
    const pinTerminal = boardPinTerminal(pin);
    if (!pinTerminal) return undefined;
    const net = this.net();
    const pinEnd = boardEnd(pinTerminal);
    const gnd = boardEnd('GND');
    return this.components.find(
      (c) => c.type === 'buzzer' && net.same(pinEnd, partEnd(c.id, 'plus')) && net.same(partEnd(c.id, 'minus'), gnd)
    );
  }

  tone(pin: number, frequency: number, duration: number): void {
    const buzzer = this.wiredBuzzer(pin);
    if (!buzzer) return;
    this.buzzer = {
      playing: true,
      frequency: Math.max(0, frequency),
      pin,
      endTime: duration > 0 ? this.time + duration : null
    };
    this.notify();
  }

  noTone(pin: number): void {
    const buzzer = this.wiredBuzzer(pin);
    if (!buzzer) return;
    this.buzzer.playing = false;
    this.buzzer.endTime = null;
    this.notify();
  }

  servoAttach(pin: number): void {
    const pinTerminal = boardPinTerminal(pin);
    const net = this.net();
    const attached = pinTerminal
      ? this.components.some((c) => c.type === 'servo' && net.same(partEnd(c.id, 'sig'), boardEnd(pinTerminal)))
      : false;
    this.servo.attachedPin = attached ? pin : null;
    this.notify();
  }

  servoDetach(): void {
    this.servo.attachedPin = null;
    this.notify();
  }

  servoWrite(angle: number): void {
    if (this.servo.attachedPin === null) return;
    this.servo.angle = Math.max(0, Math.min(180, angle));
    this.notify();
  }

  // ---------------------------------------------------------------------------
  // Écran LCD
  // ---------------------------------------------------------------------------

  private requireLcd(): LcdSnapshot | null {
    if (!this.lcdState) return null;
    const component = this.components.find((c) => c.type === 'lcd');
    if (!component || !lcdWired(this.net(), component)) return null;
    return this.lcdState;
  }

  lcdInit(): void {
    this.notify();
  }

  lcdBacklight(on: boolean): void {
    const lcd = this.requireLcd();
    if (!lcd) return;
    lcd.backlight = on;
    this.notify();
  }

  lcdClear(): void {
    const lcd = this.requireLcd();
    if (!lcd) return;
    lcd.lines = Array.from({ length: lcd.rows }, () => ' '.repeat(lcd.cols));
    lcd.cursorCol = 0;
    lcd.cursorRow = 0;
    this.notify();
  }

  lcdHome(): void {
    const lcd = this.requireLcd();
    if (!lcd) return;
    lcd.cursorCol = 0;
    lcd.cursorRow = 0;
    this.notify();
  }

  lcdSetCursor(col: number, row: number): void {
    const lcd = this.requireLcd();
    if (!lcd) return;
    lcd.cursorCol = Math.max(0, Math.min(lcd.cols - 1, Math.round(col)));
    lcd.cursorRow = Math.max(0, Math.min(lcd.rows - 1, Math.round(row)));
    this.notify();
  }

  lcdPrint(text: string): void {
    const lcd = this.requireLcd();
    if (!lcd) return;
    const chars = Array.from(text);
    for (const ch of chars) {
      if (ch === '\n') {
        lcd.cursorCol = 0;
        lcd.cursorRow = (lcd.cursorRow + 1) % lcd.rows;
        continue;
      }
      if (ch === '\r') continue;
      const line = lcd.lines[lcd.cursorRow] ?? '';
      const padded = line.padEnd(lcd.cols, ' ').slice(0, lcd.cols);
      lcd.lines[lcd.cursorRow] = padded.slice(0, lcd.cursorCol) + ch + padded.slice(lcd.cursorCol + 1);
      lcd.cursorCol += 1;
      if (lcd.cursorCol >= lcd.cols) {
        lcd.cursorCol = 0;
        lcd.cursorRow = (lcd.cursorRow + 1) % lcd.rows;
      }
    }
    this.notify();
  }
}

export { MAX_SERIAL_CHARS };
