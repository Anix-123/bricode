import { useEffect, useRef, type CSSProperties, type PointerEvent as ReactPointerEvent, type KeyboardEvent as ReactKeyboardEvent } from 'react';
import { Moon, Sun, Terminal, Trash2 } from 'lucide-react';
import type { Preset, SimComponent } from '../types';
import { normalizePin, pinLabel } from '../engine/pins';
import type { VirtualBoard, SimSnapshot } from '../engine/virtual-board';
import { ArduinoBoard } from './ArduinoBoard';

interface SimulatorProps {
  board: VirtualBoard;
  preset: Preset;
  snapshot: SimSnapshot;
}

const LED_COLORS: Record<string, string> = {
  red: '#ff4b3e',
  yellow: '#ffd23f',
  green: '#37d67a',
  amber: '#ff9a2e'
};

function pinText(component: SimComponent): string {
  return component.type === 'lcd' ? 'I2C · 0x27' : `Broche ${pinLabel(component.pin)}`;
}

function LedPart({ component, level }: { component: SimComponent; level: number }) {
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
        <span className="pin-tag">{pinText(component)}</span>
      </div>
      <span className="part-readout part-readout-small">
        {Math.round(brightness * 100)} <small>%</small>
      </span>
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
        aria-label={`Bouton poussoir sur la broche ${pinLabel(component.pin)}. Appuie et maintiens pour fermer le circuit.`}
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
        <span className="pin-tag">{pinText(component)}</span>
      </div>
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
        <span className="pin-tag">{pinText(component)}</span>
      </div>
      <input
        type="range"
        min={0}
        max={100}
        step={1}
        value={Math.round(value)}
        className="sim-range"
        aria-label={`Potentiomètre sur ${pinLabel(component.pin)}`}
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
  const raw = Math.round((value / 100) * 1023);
  const style = { '--lux': value / 100 } as CSSProperties;
  return (
    <div className="part part-analog part-light">
      <div className="light-orb" style={style} aria-hidden="true">
        <Sun size={24} />
      </div>
      <div className="part-info">
        <strong>{component.label}</strong>
        <span className="pin-tag">{pinText(component)}</span>
      </div>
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
        <span className="pin-tag">{pinText(component)}</span>
      </div>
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
        <span className="pin-tag">{attached ? `Broche ${pinLabel(attachedPin)}` : pinText(component)}</span>
      </div>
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
  const lcd = snapshot.lcd;
  if (!lcd) return null;
  const label = `Écran LCD : ${lcd.lines.map((line) => line.trim()).join(', ')}`;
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
        <span className="pin-tag">{pinText(component)}</span>
      </div>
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

export function Simulator({ board, preset, snapshot }: SimulatorProps) {
  const running = snapshot.running;
  const led13 = running ? (snapshot.pins[13]?.output ?? 0) : 0;
  const status = snapshot.error ? 'error' : running ? 'running' : 'idle';
  const statusLabel = snapshot.error ? 'Erreur' : running ? 'En cours' : 'À l’arrêt';

  return (
    <section className="sim-panel" aria-label="Simulateur de montage">
      <header className="sim-head">
        <div>
          <p className="panel-kicker">Simulateur</p>
          <h2>Montage en direct</h2>
        </div>
        <span className={`sim-status status-${status}`} role="status">
          <i aria-hidden="true" />
          {statusLabel}
        </span>
      </header>

      <div className="sim-stage">
        <div className="sim-board-zone">
          <ArduinoBoard led13={led13} powered={running} />
        </div>

        {preset.components.length === 0 ? (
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
        ) : (
          <div className="sim-parts">
            {preset.components.map((component) => {
              switch (component.type) {
                case 'led': {
                  const pin = normalizePin(component.pin);
                  const level = running ? (snapshot.pins[pin]?.output ?? 0) : 0;
                  return <LedPart key={component.id} component={component} level={level} />;
                }
                case 'button':
                  return (
                    <ButtonPart
                      key={component.id}
                      component={component}
                      pressed={snapshot.buttons[component.id] ?? false}
                      board={board}
                    />
                  );
                case 'potentiometer':
                  return (
                    <PotentiometerPart
                      key={component.id}
                      component={component}
                      value={snapshot.pots[component.id] ?? 50}
                      board={board}
                    />
                  );
                case 'light':
                  return (
                    <LightPart
                      key={component.id}
                      component={component}
                      value={snapshot.lights[component.id] ?? 80}
                      board={board}
                    />
                  );
                case 'buzzer':
                  return <BuzzerPart key={component.id} component={component} snapshot={snapshot} />;
                case 'servo':
                  return <ServoPart key={component.id} component={component} snapshot={snapshot} />;
                case 'lcd':
                  return <LcdPart key={component.id} component={component} snapshot={snapshot} />;
                default:
                  return null;
              }
            })}
          </div>
        )}
      </div>

      <SerialMonitor board={board} lines={snapshot.serial} />
    </section>
  );
}
