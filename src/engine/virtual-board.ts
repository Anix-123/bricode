import type { Preset, SimComponent } from '../types';
import { normalizePin } from './pins';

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
  serial: string[];
  lcd: LcdSnapshot | null;
  buzzer: { playing: boolean; frequency: number; pin: number | null };
  servo: { angle: number; attachedPin: number | null };
  error: string | null;
}

const MAX_SERIAL_LINES = 350;
const MAX_SERIAL_CHARS = 180;

/**
 * Carte Arduino virtuelle : broches, composants du montage et état visible.
 * Le moteur d'exécution écrit dans cette classe, l'interface React l'observe.
 */
export class VirtualBoard {
  private readonly components: SimComponent[];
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
    this.components = preset.components;
    for (const c of this.components) {
      if (c.type === 'button') this.buttonStates.set(c.id, false);
      if (c.type === 'potentiometer') this.potValues.set(c.id, 50);
      if (c.type === 'light') this.lightValues.set(c.id, 80);
      if (c.type === 'lcd') {
        const cols = c.cols ?? 16;
        const rows = c.rows ?? 2;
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
    this.snapshot = this.buildSnapshot();
  }

  private buildSnapshot(): SimSnapshot {
    const pins: Record<number, PinSnapshot> = {};
    for (const [pin, output] of this.outputs) {
      pins[pin] = { mode: this.pinModes.get(pin) ?? 0, output };
    }
    return {
      running: this.running,
      time: this.time,
      pins,
      buttons: Object.fromEntries(this.buttonStates),
      pots: Object.fromEntries(this.potValues),
      lights: Object.fromEntries(this.lightValues),
      serial: [...this.serialLines],
      lcd: this.lcdState
        ? { ...this.lcdState, lines: [...this.lcdState.lines] }
        : null,
      buzzer: { playing: this.buzzer.playing, frequency: this.buzzer.frequency, pin: this.buzzer.pin },
      servo: { angle: this.servo.angle, attachedPin: this.servo.attachedPin },
      error: this.error
    };
  }

  private notify(): void {
    this.snapshot = this.buildSnapshot();
    for (const listener of this.listeners) listener();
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
    const button = this.components.find((c) => c.type === 'button' && normalizePin(c.pin) === pin);
    if (button) {
      const pressed = this.buttonStates.get(button.id) ?? false;
      if (pullup) return pressed ? 0 : 1;
      // Mode INPUT classique : on suppose une résistance de rappel vers la masse.
      return pressed ? 1 : 0;
    }
    if (pullup) return 1;
    const sensor = this.findAnalogComponent(pin);
    if (sensor) return this.analogRead(pin) >= 512 ? 1 : 0;
    return (this.outputs.get(pin) ?? 0) >= 128 ? 1 : 0;
  }

  private findAnalogComponent(pin: number): SimComponent | undefined {
    return this.components.find(
      (c) => (c.type === 'potentiometer' || c.type === 'light') && normalizePin(c.pin) === pin
    );
  }

  analogRead(pin: number): number {
    if (pin < 0) return 0;
    const sensor = this.findAnalogComponent(pin);
    if (!sensor) return 0;
    const percent =
      sensor.type === 'potentiometer'
        ? (this.potValues.get(sensor.id) ?? 50)
        : (this.lightValues.get(sensor.id) ?? 80);
    return Math.round((percent / 100) * 1023);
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

  tone(pin: number, frequency: number, duration: number): void {
    const buzzer = this.components.find((c) => c.type === 'buzzer' && normalizePin(c.pin) === pin);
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
    const buzzer = this.components.find((c) => c.type === 'buzzer' && normalizePin(c.pin) === pin);
    if (!buzzer) return;
    this.buzzer.playing = false;
    this.buzzer.endTime = null;
    this.notify();
  }

  servoAttach(pin: number): void {
    this.servo.attachedPin = pin;
    this.notify();
  }

  servoDetach(): void {
    this.servo.attachedPin = null;
    this.notify();
  }

  servoWrite(angle: number): void {
    this.servo.angle = Math.max(0, Math.min(180, angle));
    this.notify();
  }

  // ---------------------------------------------------------------------------
  // Écran LCD
  // ---------------------------------------------------------------------------

  private requireLcd(): LcdSnapshot | null {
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
