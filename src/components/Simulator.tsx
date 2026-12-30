import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useLayoutEffect,
  useRef,
  useState,
  type CSSProperties,
  type KeyboardEvent as ReactKeyboardEvent,
  type MouseEvent as ReactMouseEvent,
  type PointerEvent as ReactPointerEvent,
  type ReactNode
} from 'react';
import {
  AlertTriangle,
  Cable,
  CircleDot,
  Cog,
  GripVertical,
  Lightbulb,
  Minus,
  Monitor,
  Moon,
  SlidersHorizontal,
  Sun,
  Terminal,
  Trash2,
  Undo2,
  Volume2,
  X
} from 'lucide-react';
import type { ComponentType, SimComponent, Wire, WireEnd } from '../types';
import {
  BOARD_PIN_POS,
  BOARD_TERMINAL_IDS,
  boardEnd,
  boardTerminalLabel,
  COMPONENT_CATALOG,
  endKey,
  parseEndKey,
  partEnd,
  terminalsOf
} from '../engine/components';
import { normalizePin, pinLabel } from '../engine/pins';
import type { VirtualBoard, SimSnapshot } from '../engine/virtual-board';
import { ArduinoBoard } from './ArduinoBoard';
import '../styles-wiring.css';

interface SimulatorProps {
  board: VirtualBoard;
  snapshot: SimSnapshot;
  labMode?: boolean;
}

const LED_COLORS: Record<string, string> = {
  red: '#ff4b3e',
  yellow: '#ffd23f',
  green: '#37d67a',
  amber: '#ff9a2e'
};

const PIN_COLORS = ['#2563eb', '#0e9f9a', '#7c3aed', '#db2777', '#b45309', '#16a34a', '#0891b2', '#9333ea', '#be123c', '#4d7c0f'];

const PALETTE_ICONS: Record<ComponentType, typeof Lightbulb> = {
  led: Lightbulb,
  resistor: Minus,
  button: CircleDot,
  potentiometer: SlidersHorizontal,
  light: Sun,
  buzzer: Volume2,
  servo: Cog,
  lcd: Monitor
};

// Canevas du labo : composants placés librement, à la manière de Wokwi.
const PART_WIDTH = 152;
const LAB_TOP = 242;
const LAB_ROW = 162;
const LAB_MIN_HEIGHT = 430;
const LAB_EDGE = 8;

type PinState = 'idle' | 'high' | 'low' | 'pwm' | 'power' | 'gnd';

/** État électrique visible d'une broche : HIGH, LOW, PWM, alimentation ou masse. */
function boardPinState(pin: string, running: boolean, pins: SimSnapshot['pins']): PinState {
  if (!running) return 'idle';
  if (pin === '5V' || pin === '3V3') return 'power';
  if (pin === 'GND') return 'gnd';
  const number = normalizePin(pin);
  const info = number >= 0 ? pins[number] : undefined;
  if (!info) return 'idle';
  if (info.mode === 1) {
    if (info.output >= 250) return 'high';
    if (info.output <= 0) return 'low';
    return 'pwm';
  }
  if (info.mode === 2) return 'high';
  return 'idle';
}

function labColumn(width: number): { cols: number; cell: number } {
  const usable = Math.max(PART_WIDTH, width - 24);
  const cols = Math.max(1, Math.floor((usable + 8) / (PART_WIDTH + 8)));
  return { cols, cell: (usable + 8) / cols };
}

function boardWireColor(pin: string): string {
  if (pin === 'GND') return '#2c3a35';
  if (pin === '5V') return '#e04a3a';
  if (pin === '3V3') return '#ef8a2b';
  const n = normalizePin(pin);
  if (n >= 14) return '#0f766e';
  return PIN_COLORS[Math.abs(n) % PIN_COLORS.length];
}

function wireColor(wire: Wire): string {
  return wire.from.kind === 'board' ? boardWireColor(wire.from.pin) : wire.to.kind === 'board' ? boardWireColor(wire.to.pin) : '#64748b';
}

function partPinText(component: SimComponent, wires: Wire[]): string {
  if (component.type === 'lcd') {
    const wired = wires.some((wire) => (wire.from.kind === 'part' && wire.from.part === component.id) || (wire.to.kind === 'part' && wire.to.part === component.id));
    return wired ? 'I2C · A4 / A5' : 'Non relié';
  }
  if (component.type === 'resistor') return '220 Ω';
  const main: Record<string, string> = {
    led: 'anode',
    button: 'a',
    potentiometer: 'sig',
    light: 'sig',
    buzzer: 'plus',
    servo: 'sig'
  };
  const terminal = main[component.type];
  if (!terminal) return '';
  const wire = wires.find(
    (item) =>
      (item.from.kind === 'part' && item.from.part === component.id && item.from.terminal === terminal) ||
      (item.to.kind === 'part' && item.to.part === component.id && item.to.terminal === terminal)
  );
  if (!wire) return 'Non relié';
  const other = wire.from.kind === 'part' && wire.from.part === component.id ? wire.to : wire.from;
  if (other.kind === 'board') {
    return other.pin === '5V' || other.pin === 'GND' || other.pin === '3V3' ? other.pin : `Broche ${pinLabel(other.pin)}`;
  }
  return other.part.startsWith('resistor') ? 'via résistance' : 'vers composant';
}

function wirePath(a: { x: number; y: number }, b: { x: number; y: number }): string {
  const dy = Math.max(24, Math.min(90, Math.abs(b.y - a.y) * 0.45));
  const dir = b.y >= a.y ? 1 : -1;
  return `M ${a.x} ${a.y} C ${a.x} ${a.y + dir * dy}, ${b.x} ${b.y - dir * dy}, ${b.x} ${b.y}`;
}

// ---------------------------------------------------------------------------
// Contexte de câblage : évite de passer les fils à chaque composant.
// ---------------------------------------------------------------------------

interface WiringUi {
  wires: Wire[];
  pendingKey: string | null;
  onTerminalDown: (end: WireEnd, event: ReactPointerEvent<HTMLElement>) => void;
  onTerminalClick: (end: WireEnd, event: ReactMouseEvent<HTMLElement>) => void;
}

const WiringContext = createContext<WiringUi>({
  wires: [],
  pendingKey: null,
  onTerminalDown: () => {},
  onTerminalClick: () => {}
});

function Terminals({ component }: { component: SimComponent }) {
  const { wires, pendingKey, onTerminalDown, onTerminalClick } = useContext(WiringContext);
  const terminals = terminalsOf(component.type);
  return (
    <div className="term-row">
      {terminals.map((terminal) => {
        const end = partEnd(component.id, terminal.id);
        const key = endKey(end);
        const wire = wires.find((item) => endKey(item.from) === key || endKey(item.to) === key);
        const isPending = pendingKey === key;
        const classes = ['term', 'term-part', `role-${terminal.role}`, wire ? 'is-wired' : '', isPending ? 'is-pending' : '']
          .filter(Boolean)
          .join(' ');
        return (
          <button
            type="button"
            key={terminal.id}
            className={classes}
            data-terminal={key}
            aria-label={`${component.label} : ${terminal.label}${wire ? ' (reliée)' : ' (libre)'}`}
            aria-pressed={isPending}
            title={`${terminal.label}${wire ? ' · reliée' : ' · libre'}`}
            onPointerDown={(event) => onTerminalDown(end, event)}
            onClick={(event) => onTerminalClick(end, event)}
          >
            <span className="term-dot" style={wire ? { background: wireColor(wire) } : undefined} aria-hidden="true" />
            {terminal.short}
          </button>
        );
      })}
    </div>
  );
}

function LedPart({ component, level }: { component: SimComponent; level: number }) {
  const { wires } = useContext(WiringContext);
  const brightness = Math.max(0, Math.min(1, level / 255));
  const color = LED_COLORS[component.color ?? 'red'];
  const style = { '--led-color': color, '--level': brightness } as CSSProperties;
  return (
    <div className="part part-led" style={style}>
      <div className="led-visual" aria-hidden="true">
        <span className="led-halo" />
        <span className="led-bulb">
          <span className="led-shine" />
        </span>
        <span className="led-legs">
          <i />
          <i />
        </span>
      </div>
      <div className="part-info">
        <strong>{component.label}</strong>
        <span className="pin-tag">{partPinText(component, wires)}</span>
      </div>
      <Terminals component={component} />
      <span className="part-readout part-readout-small">
        {Math.round(brightness * 100)} <small>%</small>
      </span>
    </div>
  );
}

function ResistorPart({ component }: { component: SimComponent }) {
  return (
    <div className="part part-resistor">
      <div className="resistor-visual" aria-hidden="true">
        <span className="resistor-lead" />
        <span className="resistor-body">
          <i />
          <i />
          <i />
        </span>
        <span className="resistor-lead" />
      </div>
      <div className="part-info">
        <strong>{component.label}</strong>
        <span className="pin-tag">220 Ω</span>
      </div>
      <Terminals component={component} />
      <span className="part-state">Laisse passer le courant</span>
    </div>
  );
}

function ButtonPart({
  component,
  pressed,
  board
}: {
  component: SimComponent;
  pressed: boolean;
  board: VirtualBoard;
}) {
  const { wires } = useContext(WiringContext);
  const onDown = (event: ReactPointerEvent<HTMLButtonElement>) => {
    event.preventDefault();
    event.currentTarget.setPointerCapture(event.pointerId);
    board.setButton(component.id, true);
  };
  const onUp = (event: ReactPointerEvent<HTMLButtonElement>) => {
    if (event.currentTarget.hasPointerCapture(event.pointerId)) {
      event.currentTarget.releasePointerCapture(event.pointerId);
    }
    board.setButton(component.id, false);
  };
  const onKeyDown = (event: ReactKeyboardEvent<HTMLButtonElement>) => {
    if ((event.key === ' ' || event.key === 'Enter') && !event.repeat) {
      event.preventDefault();
      board.setButton(component.id, true);
    }
  };
  const onKeyUp = (event: ReactKeyboardEvent<HTMLButtonElement>) => {
    if (event.key === ' ' || event.key === 'Enter') {
      event.preventDefault();
      board.setButton(component.id, false);
    }
  };
  return (
    <div className={`part part-button${pressed ? ' is-pressed' : ''}`}>
      <button
        type="button"
        className={`push-btn${pressed ? ' is-pressed' : ''}`}
        aria-label={`Bouton poussoir ${component.label}. Appuie et maintiens pour fermer le circuit.`}
        aria-pressed={pressed}
        onPointerDown={onDown}
        onPointerUp={onUp}
        onPointerCancel={() => board.setButton(component.id, false)}
        onLostPointerCapture={() => board.setButton(component.id, false)}
        onKeyDown={onKeyDown}
        onKeyUp={onKeyUp}
        onBlur={() => board.setButton(component.id, false)}
      >
        <span className="push-ring">
          <span className="push-cap" />
        </span>
      </button>
      <div className="part-info">
        <strong>{component.label}</strong>
        <span className="pin-tag">{partPinText(component, wires)}</span>
      </div>
      <Terminals component={component} />
      <span className={`part-state${pressed ? ' is-on' : ''}`}>{pressed ? 'Appuyé' : 'Appuie et maintiens'}</span>
    </div>
  );
}

function PotentiometerPart({
  component,
  value,
  board
}: {
  component: SimComponent;
  value: number;
  board: VirtualBoard;
}) {
  const { wires } = useContext(WiringContext);
  const raw = Math.round((value / 100) * 1023);
  const style = { '--angle': `${-135 + value * 2.7}deg` } as CSSProperties;
  return (
    <div className="part part-analog">
      <div className="knob" style={style} aria-hidden="true">
        <span className="knob-cap">
          <span className="knob-pointer" />
        </span>
      </div>
      <div className="part-info">
        <strong>{component.label}</strong>
        <span className="pin-tag">{partPinText(component, wires)}</span>
      </div>
      <Terminals component={component} />
      <input
        type="range"
        min={0}
        max={100}
        step={1}
        value={Math.round(value)}
        className="sim-range"
        aria-label={`Potentiomètre ${component.label}`}
        onChange={(event) => board.setPot(component.id, Number(event.target.value))}
      />
      <span className="part-readout">
        {raw} <small>/ 1023</small>
      </span>
    </div>
  );
}

function LightPart({
  component,
  value,
  board
}: {
  component: SimComponent;
  value: number;
  board: VirtualBoard;
}) {
  const { wires } = useContext(WiringContext);
  const raw = Math.round((value / 100) * 1023);
  const style = { '--lux': value / 100 } as CSSProperties;
  return (
    <div className="part part-analog part-light">
      <div className="light-orb" style={style} aria-hidden="true">
        <Sun size={24} />
      </div>
      <div className="part-info">
        <strong>{component.label}</strong>
        <span className="pin-tag">{partPinText(component, wires)}</span>
      </div>
      <Terminals component={component} />
      <div className="range-label">
        <Moon size={12} aria-hidden="true" />
        <span>Lumière ambiante</span>
        <Sun size={12} aria-hidden="true" />
      </div>
      <input
        type="range"
        min={0}
        max={100}
        step={1}
        value={Math.round(value)}
        className="sim-range"
        aria-label={`Lumière ambiante sur ${component.label}`}
        onChange={(event) => board.setLight(component.id, Number(event.target.value))}
      />
      <span className="part-readout">
        {raw} <small>/ 1023</small>
      </span>
    </div>
  );
}

function BuzzerPart({ component, snapshot }: { component: SimComponent; snapshot: SimSnapshot }) {
  const { wires } = useContext(WiringContext);
  const playing = snapshot.buzzer.playing;
  return (
    <div className={`part part-buzzer${playing ? ' is-playing' : ''}`}>
      <div className="buzzer-visual" aria-hidden="true">
        <span className="buzzer-wave wave-1" />
        <span className="buzzer-wave wave-2" />
        <span className="buzzer-wave wave-3" />
        <span className="buzzer-body">
          <span className="buzzer-hole" />
        </span>
      </div>
      <div className="part-info">
        <strong>{component.label}</strong>
        <span className="pin-tag">{partPinText(component, wires)}</span>
      </div>
      <Terminals component={component} />
      <span className="part-readout">
        {playing ? (
          <>
            {Math.round(snapshot.buzzer.frequency)} <small>Hz</small>
          </>
        ) : (
          <small>Silence</small>
        )}
      </span>
    </div>
  );
}

function ServoPart({ component, snapshot }: { component: SimComponent; snapshot: SimSnapshot }) {
  const { wires } = useContext(WiringContext);
  const { angle, attachedPin } = snapshot.servo;
  const attached = attachedPin !== null;
  return (
    <div className="part part-servo">
      <svg className="servo-svg" viewBox="0 0 140 92" aria-hidden="true">
        <rect x="14" y="48" width="18" height="20" rx="4" fill="#335bb8" />
        <rect x="108" y="48" width="18" height="20" rx="4" fill="#335bb8" />
        <rect x="27" y="37" width="86" height="47" rx="9" fill="#3f6fd8" />
        <rect x="27" y="37" width="86" height="12" rx="6" fill="#6d94ee" opacity="0.55" />
        <circle cx="70" cy="45" r="17" fill="#2d53ab" />
        <circle cx="70" cy="45" r="9" fill="#f7f3e8" />
        <g
          className="servo-arm"
          style={{
            transform: `rotate(${angle - 95}deg)`,
            transformOrigin: '70px 45px',
            transformBox: 'view-box'
          }}
        >
          <line x1="70" y1="45" x2="70" y2="9" stroke="#f7f3e8" strokeWidth="7" strokeLinecap="round" />
          <circle cx="70" cy="9" r="4.6" fill="#ff6b35" stroke="#f7f3e8" strokeWidth="2" />
        </g>
        <circle cx="70" cy="45" r="3.6" fill="#ff6b35" />
        <circle cx="99" cy="69" r="3" fill="#9eb8ff" opacity="0.8" />
        <rect x="35" y="70" width="14" height="5" rx="2.5" fill="#233f88" />
      </svg>
      <div className="part-info">
        <strong>{component.label}</strong>
        <span className="pin-tag">{partPinText(component, wires)}</span>
      </div>
      <Terminals component={component} />
      <span className="part-readout">
        {attached ? (
          <>
            {angle}° <small>/ 180°</small>
          </>
        ) : (
          <small>Non attaché</small>
        )}
      </span>
    </div>
  );
}

function LcdPart({ component, snapshot }: { component: SimComponent; snapshot: SimSnapshot }) {
  const { wires } = useContext(WiringContext);
  const lcd = snapshot.lcd;
  if (!lcd) return null;
  const label = `Écran LCD ${component.label} : ${lcd.lines.map((line) => line.trim()).join(', ')}`;
  return (
    <div className="part part-lcd">
      <div className={`lcd-screen${lcd.backlight ? ' is-lit' : ''}`} role="img" aria-label={label}>
        <div className="lcd-inner">
          {lcd.lines.map((line, index) => (
            <div className="lcd-line" key={index}>
              {line.padEnd(lcd.cols, ' ').slice(0, lcd.cols)}
            </div>
          ))}
        </div>
        <span className="lcd-shine" aria-hidden="true" />
      </div>
      <div className="lcd-caption">
        <strong>{component.label}</strong>
        <span className="pin-tag">{partPinText(component, wires)}</span>
      </div>
      <Terminals component={component} />
    </div>
  );
}

function SerialMonitor({ board, lines }: { board: VirtualBoard; lines: string[] }) {
  const bodyRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    const el = bodyRef.current;
    if (el) el.scrollTop = el.scrollHeight;
  }, [lines]);

  return (
    <div className="serial">
      <div className="serial-head">
        <span className="serial-title">
          <Terminal size={16} aria-hidden="true" />
          Moniteur série
        </span>
        <button
          type="button"
          className="serial-clear"
          onClick={() => board.clearSerial()}
          disabled={lines.length === 0}
        >
          <Trash2 size={13} aria-hidden="true" /> Effacer
        </button>
      </div>
      <div className="serial-body" ref={bodyRef} aria-live="polite" aria-label="Sortie du moniteur série">
        {lines.length === 0 ? (
          <p className="serial-empty">
            <span className="serial-prompt">›</span> Envie un message avec <code>Serial.println("Bonjour");</code> pour le voir ici.
          </p>
        ) : (
          lines.map((line, index) => (
            <div className="serial-line" key={index}>
              <span className="serial-no" aria-hidden="true">
                {String(index + 1).padStart(2, '0')}
              </span>
              <span className="serial-text">{line || '\u00a0'}</span>
            </div>
          ))
        )}
      </div>
      <div className="serial-foot">
        <span>
          <i className="serial-dot" aria-hidden="true" /> 9600 bauds
        </span>
        <span>
          {lines.length} ligne{lines.length > 1 ? 's' : ''}
        </span>
      </div>
    </div>
  );
}

interface Point {
  x: number;
  y: number;
}

interface PartDrag {
  id: string;
  pointerId: number;
  startX: number;
  startY: number;
  originX: number;
  originY: number;
  lastX: number;
  lastY: number;
  moved: boolean;
}

interface WireDrag {
  end: WireEnd;
  startX: number;
  startY: number;
  moved: boolean;
}

export function Simulator({ board, snapshot, labMode = false }: SimulatorProps) {
  const running = snapshot.running;
  const led13 = running ? (snapshot.pins[13]?.output ?? 0) : 0;
  const status = snapshot.error ? 'error' : running ? 'running' : 'idle';
  const statusLabel = snapshot.error ? 'Erreur' : running ? 'En cours' : 'À l’arrêt';
  const components = snapshot.components;
  const wires = snapshot.wires;

  const canvasRef = useRef<HTMLDivElement>(null);
  const [pending, setPending] = useState<WireEnd | null>(null);
  const [pointer, setPointer] = useState<Point | null>(null);
  const [positions, setPositions] = useState<Record<string, Point>>({});
  const [canvasWidth, setCanvasWidth] = useState(0);
  const [drag, setDrag] = useState<{ id: string; x: number; y: number } | null>(null);
  const positionsRef = useRef('');
  const partDragRef = useRef<PartDrag | null>(null);
  const wireDragRef = useRef<WireDrag | null>(null);

  const pendingKey = pending ? endKey(pending) : null;

  const canvasPoint = useCallback((clientX: number, clientY: number): Point | null => {
    const canvas = canvasRef.current;
    if (!canvas) return null;
    const rect = canvas.getBoundingClientRect();
    return { x: clientX - rect.left, y: clientY - rect.top };
  }, []);

  /** Emplacement libre du canevas pour un composant sans position enregistrée. */
  const labSlot = (index: number): Point => {
    const width = canvasWidth || canvasRef.current?.clientWidth || 420;
    const { cols, cell } = labColumn(width);
    return {
      x: 12 + (index % cols) * cell,
      y: LAB_TOP + Math.floor(index / cols) * LAB_ROW
    };
  };

  const slotOf = (component: SimComponent, index: number): Point => {
    if (drag && drag.id === component.id) return drag;
    const width = canvasWidth || canvasRef.current?.clientWidth || 420;
    const maxX = Math.max(LAB_EDGE, width - PART_WIDTH);
    if (typeof component.x === 'number' && typeof component.y === 'number') {
      // Si la fenêtre a rétréci, le composant reste visible dans la planche.
      return { x: Math.min(component.x, maxX), y: component.y };
    }
    return labSlot(index);
  };

  const measure = useCallback(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    const canvasRect = canvas.getBoundingClientRect();
    const width = canvas.clientWidth;
    setCanvasWidth((current) => (current === width ? current : width));
    const next: Record<string, Point> = {};
    canvas.querySelectorAll<HTMLElement>('[data-terminal]').forEach((element) => {
      const key = element.dataset.terminal;
      if (!key) return;
      const rect = element.getBoundingClientRect();
      next[key] = {
        x: rect.left - canvasRect.left + rect.width / 2,
        y: rect.top - canvasRect.top + rect.height / 2
      };
    });
    const signature = JSON.stringify(next);
    if (signature !== positionsRef.current) {
      positionsRef.current = signature;
      setPositions(next);
    }
  }, []);

  useLayoutEffect(() => {
    measure();
    const frame = requestAnimationFrame(measure);
    const timer = window.setTimeout(measure, 160);
    const canvas = canvasRef.current;
    const observer = canvas ? new ResizeObserver(() => measure()) : null;
    if (canvas && observer) observer.observe(canvas);
    window.addEventListener('resize', measure);
    return () => {
      cancelAnimationFrame(frame);
      window.clearTimeout(timer);
      observer?.disconnect();
      window.removeEventListener('resize', measure);
    };
  }, [measure, snapshot.revision, pendingKey, labMode, drag]);

  // Échap annule le fil en cours.
  useEffect(() => {
    if (!pending) return;
    const onKey = (event: globalThis.KeyboardEvent) => {
      if (event.key === 'Escape') {
        wireDragRef.current = null;
        setPending(null);
        setPointer(null);
      }
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [pending]);

  // Fil élastique : le fil suit le doigt ou la souris, et se pose sur la borne visée.
  useEffect(() => {
    if (!pending) return;
    const onMove = (event: globalThis.PointerEvent) => {
      const info = wireDragRef.current;
      if (info && !info.moved && Math.hypot(event.clientX - info.startX, event.clientY - info.startY) > 8) {
        info.moved = true;
      }
      const point = canvasPoint(event.clientX, event.clientY);
      if (point) setPointer(point);
    };
    const onUp = (event: globalThis.PointerEvent) => {
      const info = wireDragRef.current;
      wireDragRef.current = null;
      if (!info || !info.moved) return;
      const target = document.elementFromPoint(event.clientX, event.clientY)?.closest<HTMLElement>('[data-terminal]');
      const other = target?.dataset.terminal ? parseEndKey(target.dataset.terminal) : null;
      if (!other || endKey(other) === endKey(info.end)) return;
      board.addWire(info.end, other);
      setPending(null);
      setPointer(null);
    };
    const onCancel = () => {
      wireDragRef.current = null;
    };
    window.addEventListener('pointermove', onMove);
    window.addEventListener('pointerup', onUp);
    window.addEventListener('pointercancel', onCancel);
    return () => {
      window.removeEventListener('pointermove', onMove);
      window.removeEventListener('pointerup', onUp);
      window.removeEventListener('pointercancel', onCancel);
    };
  }, [pending, board, canvasPoint]);

  // Déplacement d'un composant sur le canevas du labo.
  useEffect(() => {
    const onMove = (event: globalThis.PointerEvent) => {
      const info = partDragRef.current;
      if (!info || event.pointerId !== info.pointerId) return;
      const dx = event.clientX - info.startX;
      const dy = event.clientY - info.startY;
      if (!info.moved && Math.abs(dx) < 4 && Math.abs(dy) < 4) return;
      info.moved = true;
      const canvas = canvasRef.current;
      const maxX = canvas ? Math.max(LAB_EDGE, canvas.clientWidth - PART_WIDTH) : Number.POSITIVE_INFINITY;
      const x = Math.round(Math.max(LAB_EDGE, Math.min(maxX, info.originX + dx)));
      const y = Math.round(Math.max(LAB_EDGE, info.originY + dy));
      info.lastX = x;
      info.lastY = y;
      setDrag({ id: info.id, x, y });
    };
    const onUp = (event: globalThis.PointerEvent) => {
      const info = partDragRef.current;
      if (!info || event.pointerId !== info.pointerId) return;
      partDragRef.current = null;
      if (info.moved) board.moveComponent(info.id, info.lastX, info.lastY);
      setDrag(null);
    };
    window.addEventListener('pointermove', onMove);
    window.addEventListener('pointerup', onUp);
    window.addEventListener('pointercancel', onUp);
    return () => {
      window.removeEventListener('pointermove', onMove);
      window.removeEventListener('pointerup', onUp);
      window.removeEventListener('pointercancel', onUp);
    };
  }, [board]);

  const handleTerminalDown = useCallback(
    (end: WireEnd, event: ReactPointerEvent<HTMLElement>) => {
      if (event.pointerType === 'mouse' && event.button !== 0) return;
      event.stopPropagation();
      if (pending && pendingKey === endKey(end)) {
        wireDragRef.current = null;
        setPending(null);
        setPointer(null);
        return;
      }
      if (pending) {
        wireDragRef.current = null;
        board.addWire(pending, end);
        setPending(null);
        setPointer(null);
        return;
      }
      wireDragRef.current = { end, startX: event.clientX, startY: event.clientY, moved: false };
      setPending(end);
      const point = canvasPoint(event.clientX, event.clientY);
      if (point) setPointer(point);
    },
    [pending, pendingKey, board, canvasPoint]
  );

  // Un clic clavier (Entrée ou Espace) n'envoie pas d'événement pointeur : on le traite ici.
  const handleTerminalClick = useCallback(
    (end: WireEnd, event: ReactMouseEvent<HTMLElement>) => {
      if (event.detail !== 0) return;
      if (pending && pendingKey === endKey(end)) {
        setPending(null);
        setPointer(null);
        return;
      }
      if (pending) {
        board.addWire(pending, end);
        setPending(null);
        setPointer(null);
        return;
      }
      setPending(end);
    },
    [pending, pendingKey, board]
  );

  const handleCanvasPointerDown = (event: ReactPointerEvent<HTMLDivElement>) => {
    if ((event.target as Element).closest('[data-terminal]')) return;
    if (pending) {
      wireDragRef.current = null;
      setPending(null);
      setPointer(null);
    }
  };

  const startPartDrag = (component: SimComponent, index: number, event: ReactPointerEvent<HTMLDivElement>) => {
    if (!labMode) return;
    if (event.pointerType === 'mouse' && event.button !== 0) return;
    const target = event.target as Element;
    if (target.closest('button, input, select, textarea, a, [data-terminal]')) return;
    // Sur écran tactile, la poignée sert à déplacer le composant sans gêner le défilement.
    if (event.pointerType !== 'mouse' && !target.closest('.part-grip')) return;
    event.preventDefault();
    const origin = slotOf(component, index);
    partDragRef.current = {
      id: component.id,
      pointerId: event.pointerId,
      startX: event.clientX,
      startY: event.clientY,
      originX: origin.x,
      originY: origin.y,
      lastX: origin.x,
      lastY: origin.y,
      moved: false
    };
  };

  const addLabComponent = (type: ComponentType) => {
    const width = canvasWidth || canvasRef.current?.clientWidth || 420;
    const { cols, cell } = labColumn(width);
    const taken = (x: number, y: number) =>
      components.some((component, index) => {
        const slot = slotOf(component, index);
        return Math.abs(slot.x - x) < PART_WIDTH * 0.8 && Math.abs(slot.y - y) < 120;
      });
    let slot: Point = { x: 12, y: LAB_TOP };
    let found = false;
    for (let row = 0; row < 24 && !found; row += 1) {
      for (let col = 0; col < cols && !found; col += 1) {
        const x = 12 + col * cell;
        const y = LAB_TOP + row * LAB_ROW;
        if (!taken(x, y)) {
          slot = { x: Math.round(x), y };
          found = true;
        }
      }
    }
    board.addComponent(type, slot);
  };

  const pendingLabel = (() => {
    if (!pending) return '';
    if (pending.kind === 'board') return boardTerminalLabel(pending.pin);
    const component = components.find((item) => item.id === pending.part);
    const terminal = component ? terminalsOf(component.type).find((item) => item.id === pending.terminal) : undefined;
    return component ? `${component.label} · ${terminal?.label ?? pending.terminal}` : pending.terminal;
  })();

  const pendingPoint = pendingKey ? positions[pendingKey] : undefined;

  const labHeight = labMode
    ? Math.max(
        LAB_MIN_HEIGHT,
        ...components.map((component, index) => slotOf(component, index).y + 186)
      )
    : undefined;

  const wiringUi: WiringUi = { wires, pendingKey, onTerminalDown: handleTerminalDown, onTerminalClick: handleTerminalClick };

  const renderPart = (component: SimComponent): ReactNode => {
    switch (component.type) {
      case 'led':
        return <LedPart component={component} level={snapshot.ledLevels[component.id] ?? 0} />;
      case 'resistor':
        return <ResistorPart component={component} />;
      case 'button':
        return <ButtonPart component={component} pressed={snapshot.buttons[component.id] ?? false} board={board} />;
      case 'potentiometer':
        return <PotentiometerPart component={component} value={snapshot.pots[component.id] ?? 50} board={board} />;
      case 'light':
        return <LightPart component={component} value={snapshot.lights[component.id] ?? 80} board={board} />;
      case 'buzzer':
        return <BuzzerPart component={component} snapshot={snapshot} />;
      case 'servo':
        return <ServoPart component={component} snapshot={snapshot} />;
      case 'lcd':
        return <LcdPart component={component} snapshot={snapshot} />;
      default:
        return null;
    }
  };

  return (
    <section className="sim-panel" aria-label="Simulateur de montage">
      <header className="sim-head">
        <div>
          <p className="panel-kicker">Simulateur</p>
          <h2>{labMode ? 'Labo · ton montage' : 'Montage en direct'}</h2>
        </div>
        <span className={`sim-status status-${status}`} role="status">
          <i aria-hidden="true" />
          {statusLabel}
        </span>
      </header>

      <div className="sim-stage">
        {labMode && (
          <div className="lab-palette">
            <div className="lab-palette-head">
              <span>
                <Cable size={15} aria-hidden="true" /> Ajouter un composant
              </span>
              <button
                type="button"
                className="lab-clear"
                onClick={() => board.clearLab()}
                disabled={components.length === 0 && wires.length === 0}
              >
                <Trash2 size={12} aria-hidden="true" /> Vider
              </button>
            </div>
            <div className="lab-palette-grid">
              {COMPONENT_CATALOG.map((entry) => {
                const Icon = PALETTE_ICONS[entry.type];
                return (
                  <button
                    type="button"
                    key={entry.type}
                    className="lab-add"
                    title={entry.hint}
                    onClick={() => addLabComponent(entry.type)}
                  >
                    <Icon size={15} aria-hidden="true" />
                    {entry.label}
                  </button>
                );
              })}
            </div>
          </div>
        )}

        <div
          className={`sim-canvas${labMode ? ' is-lab' : ''}`}
          ref={canvasRef}
          style={labMode ? { height: labHeight } : undefined}
          onPointerDown={handleCanvasPointerDown}
        >
          <div className="board-wrap">
            <ArduinoBoard led13={led13} powered={running} />
            {BOARD_TERMINAL_IDS.map((pin) => {
              const pos = BOARD_PIN_POS[pin];
              const end = boardEnd(pin);
              const key = endKey(end);
              const wire = wires.find((item) => endKey(item.from) === key || endKey(item.to) === key);
              const isPending = pendingKey === key;
              const state = boardPinState(pin, running, snapshot.pins);
              const stateLabel = state === 'high' ? ' · HIGH' : state === 'low' ? ' · LOW' : state === 'pwm' ? ' · PWM' : '';
              const role = pin === 'GND' ? 'gnd' : pin === '5V' || pin === '3V3' ? 'power' : 'signal';
              const classes = [
                'term',
                'term-board',
                `role-${role}`,
                `pin-${state}`,
                wire ? 'is-wired' : '',
                isPending ? 'is-pending' : ''
              ]
                .filter(Boolean)
                .join(' ');
              return (
                <button
                  type="button"
                  key={pin}
                  className={classes}
                  data-terminal={key}
                  style={{ left: `${(pos.x / 360) * 100}%`, top: `${(pos.y / 224) * 100}%` }}
                  aria-label={`${boardTerminalLabel(pin)}${stateLabel}${wire ? ' (reliée)' : ' (libre)'}`}
                  aria-pressed={isPending}
                  title={`${boardTerminalLabel(pin)}${stateLabel}${wire ? ' · reliée' : ' · libre'}`}
                  onPointerDown={(event) => handleTerminalDown(end, event)}
                  onClick={(event) => handleTerminalClick(end, event)}
                >
                  <span
                    className="term-dot"
                    style={
                      wire
                        ? { boxShadow: `0 0 0 2px rgba(255, 255, 255, 0.92), 0 0 0 3.6px ${wireColor(wire)}` }
                        : undefined
                    }
                    aria-hidden="true"
                  />
                </button>
              );
            })}
          </div>

          {components.length > 0 && (
            <WiringContext.Provider value={wiringUi}>
              {labMode ? (
                components.map((component, index) => {
                  const slot = slotOf(component, index);
                  const dragging = drag?.id === component.id;
                  return (
                    <div
                      key={component.id}
                      className={`part-slot part-slot-canvas${dragging ? ' is-dragging' : ''}`}
                      data-part={component.id}
                      style={{ left: slot.x, top: slot.y, width: PART_WIDTH }}
                      onPointerDown={(event) => startPartDrag(component, index, event)}
                    >
                      {renderPart(component)}
                      <span className="part-grip" title="Glisser pour déplacer" aria-hidden="true">
                        <GripVertical size={13} />
                      </span>
                      <button
                        type="button"
                        className="part-remove"
                        aria-label={`Retirer ${component.label}`}
                        title={`Retirer ${component.label}`}
                        onClick={() => board.removeComponent(component.id)}
                      >
                        <X size={12} aria-hidden="true" />
                      </button>
                    </div>
                  );
                })
              ) : (
                <div className="sim-parts">
                  {components.map((component) => (
                    <div className="part-slot" key={component.id}>
                      {renderPart(component)}
                    </div>
                  ))}
                </div>
              )}
            </WiringContext.Provider>
          )}

          {running && (
            <div className="pin-legend" aria-hidden="true">
              <span>
                <i className="legend-dot pin-high" />
                HIGH
              </span>
              <span>
                <i className="legend-dot pin-low" />
                LOW
              </span>
              <span>
                <i className="legend-dot pin-pwm" />
                PWM
              </span>
            </div>
          )}

          <svg className="wires-layer" aria-hidden="true">
            {wires.map((wire) => {
              const a = positions[endKey(wire.from)];
              const b = positions[endKey(wire.to)];
              if (!a || !b) return null;
              const d = wirePath(a, b);
              const color = wireColor(wire);
              return (
                <g key={wire.id} className="wire-group">
                  <path d={d} className="wire-shadow" />
                  <path d={d} className="wire-line" style={{ stroke: color }} />
                  <path
                    d={d}
                    className="wire-hit"
                    onClick={(event) => {
                      event.stopPropagation();
                      board.removeWire(wire.id);
                    }}
                  >
                    <title>Retirer ce fil</title>
                  </path>
                </g>
              );
            })}
            {pending && pointer && pendingPoint && (
              <g className="wire-preview">
                <path d={wirePath(pendingPoint, pointer)} className="wire-preview-line" />
                <circle cx={pointer.x} cy={pointer.y} r="4.5" className="wire-preview-dot" />
              </g>
            )}
          </svg>
        </div>

        {snapshot.diagnostics.length > 0 && (
          <div className="wiring-diag" role="note">
            <AlertTriangle size={16} aria-hidden="true" />
            <div>
              <strong>Branchement à compléter</strong>
              <ul>
                {snapshot.diagnostics.slice(0, 5).map((message, index) => (
                  <li key={index}>{message}</li>
                ))}
              </ul>
              {snapshot.diagnostics.length > 5 && <span className="wiring-diag-more">+ {snapshot.diagnostics.length - 5} autre(s)</span>}
            </div>
          </div>
        )}

        {components.length === 0 &&
          (labMode ? (
            <div className="sim-empty">
              <span className="sim-empty-led" aria-hidden="true" />
              <div>
                <strong>Ton labo est vide.</strong>
                <p>Ajoute un composant ci-dessus, pose-le où tu veux sur la planche, relie ses bornes à la carte avec des fils, puis écris ton programme.</p>
              </div>
            </div>
          ) : (
            <div className="sim-empty">
              <span className={`sim-empty-led${led13 > 0 ? ' is-on' : ''}`} aria-hidden="true" />
              <div>
                <strong>La carte est seule…</strong>
                <p>
                  Ce montage utilise la LED intégrée « L », près de la broche 13.{' '}
                  {running ? 'Regarde-la clignoter ou changer d’intensité.' : 'Lance le programme pour voir ce qu’elle fait.'}
                </p>
              </div>
            </div>
          ))}

        <div className="wiring-bar">
          <p className="wiring-hint" aria-live="polite">
            {pending ? (
              <>
                <strong>{pendingLabel}</strong> sélectionnée. Choisis une autre borne pour relier le fil.
              </>
            ) : labMode ? (
              'Glisse d’une borne à une autre pour créer un fil. Glisse un composant pour le déplacer. Touche un fil pour l’enlever.'
            ) : (
              'Glisse d’une borne à une autre pour créer un fil. Touche un fil pour l’enlever.'
            )}
          </p>
          <div className="wiring-actions">
            <span className="wiring-count">
              {wires.length} fil{wires.length > 1 ? 's' : ''}
            </span>
            {labMode ? (
              <button type="button" className="wiring-btn" onClick={() => board.clearWires()} disabled={wires.length === 0}>
                <Trash2 size={12} aria-hidden="true" /> Effacer les fils
              </button>
            ) : (
              <button type="button" className="wiring-btn" onClick={() => board.resetWires()} title="Rétablir le câblage d’origine du montage">
                <Undo2 size={12} aria-hidden="true" /> Câblage d’origine
              </button>
            )}
          </div>
        </div>
      </div>

      <SerialMonitor board={board} lines={snapshot.serial} />
    </section>
  );
}
