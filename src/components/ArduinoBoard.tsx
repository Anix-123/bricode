import { useId } from 'react';
import { BOARD_PIN_POS } from '../engine/components';

interface ArduinoBoardProps {
  /** Niveau de la LED intégrée : 0 à 255. */
  led13: number;
  powered: boolean;
}

const TOP_PINS = ['13', '12', '11', '10', '9', '8', '7', '6', '5', '4', '3', '2', '1', '0'];
const BOTTOM_PINS = ['A0', 'A1', 'A2', 'A3', 'A4', 'A5', '5V', 'GND', '3V3', 'RST'];

export function ArduinoBoard({ led13, powered }: ArduinoBoardProps) {
  const rawId = useId().replace(/[^a-zA-Z0-9]/g, '');
  const boardGrad = `board-grad-${rawId}`;
  const usbGrad = `usb-grad-${rawId}`;
  const ledGlow = `led-glow-${rawId}`;
  const shadow = `board-shadow-${rawId}`;
  const level = Math.max(0, Math.min(1, led13 / 255));

  return (
    <svg
      className="uno-svg"
      viewBox="0 0 360 224"
      role="img"
      aria-label={`Carte Arduino Uno. LED intégrée ${level > 0.05 ? 'allumée' : 'éteinte'}.`}
    >
      <defs>
        <linearGradient id={boardGrad} x1="0" y1="0" x2="1" y2="1">
          <stop offset="0" stopColor="#1aa3a8" />
          <stop offset="1" stopColor="#0a666b" />
        </linearGradient>
        <linearGradient id={usbGrad} x1="0" y1="0" x2="0" y2="1">
          <stop offset="0" stopColor="#f3efe5" />
          <stop offset="0.55" stopColor="#c9ccc6" />
          <stop offset="1" stopColor="#979d98" />
        </linearGradient>
        <radialGradient id={ledGlow}>
          <stop offset="0" stopColor="#ffd27a" stopOpacity="0.95" />
          <stop offset="0.45" stopColor="#ff8a3d" stopOpacity="0.5" />
          <stop offset="1" stopColor="#ff6b35" stopOpacity="0" />
        </radialGradient>
        <filter id={shadow} x="-20%" y="-20%" width="150%" height="160%">
          <feDropShadow dx="0" dy="8" stdDeviation="7" floodColor="#0b2422" floodOpacity="0.28" />
        </filter>
      </defs>

      <g filter={`url(#${shadow})`}>
        {/* Connecteur USB */}
        <rect x="0" y="62" width="54" height="64" rx="7" fill={`url(#${usbGrad})`} stroke="#7f8681" strokeWidth="1.2" />
        <rect x="14" y="74" width="26" height="14" rx="2" fill="#6a716d" opacity="0.5" />
        <rect x="14" y="94" width="26" height="14" rx="2" fill="#6a716d" opacity="0.5" />
        <path d="M5 68v52" stroke="#ffffff" strokeOpacity="0.7" strokeWidth="2.6" strokeLinecap="round" />

        {/* Circuit imprimé */}
        <rect x="32" y="22" width="312" height="184" rx="20" fill={`url(#${boardGrad})`} />
        <rect x="32" y="22" width="312" height="184" rx="20" fill="none" stroke="#70d6d4" strokeOpacity="0.32" strokeWidth="1.4" />

        {/* Pistes décoratives */}
        <g fill="none" stroke="#b9f1ee" strokeOpacity="0.22" strokeWidth="1.6" strokeLinecap="round">
          <path d="M92 52 C 130 52, 136 70, 158 86" />
          <path d="M276 70 C 308 70, 316 96, 322 132" />
          <path d="M244 140 C 266 140, 280 150, 300 166" />
          <path d="M190 154 C 190 166, 168 170, 142 176" />
          <path d="M104 138 C 122 138, 130 128, 148 124" />
        </g>

        {/* Trous de fixation */}
        {[
          [46, 36],
          [330, 36],
          [46, 194],
          [330, 194]
        ].map(([cx, cy]) => (
          <g key={`${cx}-${cy}`}>
            <circle cx={cx} cy={cy} r="5" fill="#b7c6c2" opacity="0.85" />
            <circle cx={cx} cy={cy} r="2.7" fill="#0b3f42" />
          </g>
        ))}

        {/* Barrettes de broches */}
        <rect x="98" y="31" width="204" height="16" rx="4" fill="#13201d" />
        <rect x="98" y="181" width="204" height="16" rx="4" fill="#13201d" />
        {TOP_PINS.map((label) => {
          const pos = BOARD_PIN_POS[label];
          return (
            <g key={label}>
              <text x={pos.x} y={pos.y - 12.5} textAnchor="middle" fill="#e9fbf9" fontSize="5.8" fontWeight="700" fontFamily="JetBrains Mono Variable, JetBrains Mono, monospace" opacity="0.9">
                {label}
              </text>
              <circle cx={pos.x} cy={pos.y} r="3.2" fill="#e8c66a" stroke="#8f6f1f" strokeWidth="0.7" />
              <circle cx={pos.x} cy={pos.y} r="1.2" fill="#6f5415" />
            </g>
          );
        })}
        {BOTTOM_PINS.map((label) => {
          const pos = BOARD_PIN_POS[label];
          return (
            <g key={label}>
              <circle cx={pos.x} cy={pos.y} r="3.4" fill="#e8c66a" stroke="#8f6f1f" strokeWidth="0.7" />
              <circle cx={pos.x} cy={pos.y} r="1.3" fill="#6f5415" />
              <text x={pos.x} y={pos.y + 21.5} textAnchor="middle" fill="#e9fbf9" fontSize="6.2" fontWeight="700" fontFamily="JetBrains Mono Variable, JetBrains Mono, monospace" opacity="0.9">
                {label}
              </text>
            </g>
          );
        })}

        {/* Bouton de réinitialisation */}
        <rect x="58" y="78" width="25" height="25" rx="5" fill="#dcd9ce" stroke="#a9a599" strokeWidth="1" />
        <circle cx="70.5" cy="90.5" r="7.3" fill="#b9b4a5" />
        <circle cx="70.5" cy="90.5" r="3.2" fill="#e86a3e" />

        {/* Résonateur et condensateurs */}
        <rect x="128" y="84" width="14" height="30" rx="6" fill="#d7d9d2" stroke="#9fa39d" strokeWidth="1" />
        <rect x="131" y="89" width="8" height="20" rx="3" fill="#aeb2ab" />
        <circle cx="102" cy="160" r="6.5" fill="#1e2b28" />
        <circle cx="102" cy="160" r="3.6" fill="#3b4a46" />
        <circle cx="120" cy="160" r="4.6" fill="#d79b45" />
        <circle cx="120" cy="160" r="2.2" fill="#7e5620" />

        {/* Microcontrôleur */}
        {Array.from({ length: 7 }).map((_, i) => (
          <g key={i}>
            <rect x="151" y={93 + i * 7.4} width="9" height="4.2" rx="1.2" fill="#d9dad3" />
            <rect x="246" y={93 + i * 7.4} width="9" height="4.2" rx="1.2" fill="#d9dad3" />
          </g>
        ))}
        <rect x="159" y="86" width="88" height="56" rx="7" fill="#182321" />
        <rect x="159" y="86" width="88" height="56" rx="7" fill="none" stroke="#33413d" strokeWidth="1" />
        <circle cx="169" cy="97" r="2.6" fill="#ff9a6b" />
        <text x="203" y="113" textAnchor="middle" fill="#f7f1e4" fontSize="9.4" fontWeight="700" fontFamily="JetBrains Mono Variable, JetBrains Mono, monospace" letterSpacing="0.3">
          ATMEGA
        </text>
        <text x="203" y="126" textAnchor="middle" fill="#aebbb5" fontSize="9.4" fontFamily="JetBrains Mono Variable, JetBrains Mono, monospace">
          328P
        </text>

        {/* LED d'alimentation et LED 13 */}
        <circle cx="65" cy="140" r="3.6" fill={powered ? '#58e68f' : '#29513e'} />
        {powered && <circle cx="65" cy="140" r="7" fill="#58e68f" opacity="0.18" />}
        <text x="74" y="143" fill="#d9f5f2" fontSize="6.2" fontWeight="700" fontFamily="JetBrains Mono Variable, JetBrains Mono, monospace" opacity="0.85">
          ON
        </text>
        <circle cx="65" cy="156" r="3" fill="#3b4c48" />
        <circle cx="65" cy="168" r="3" fill="#3b4c48" />

        <text x="260" y="72" textAnchor="end" fill="#e9fbf9" fontSize="8" fontWeight="700" fontFamily="JetBrains Mono Variable, JetBrains Mono, monospace" opacity="0.9">
          L
        </text>
        <circle cx="284" cy="67" r={13 + level * 25} fill={`url(#${ledGlow})`} opacity={level} />
        <rect x="275" y="59" width="18" height="15" rx="4" fill={level > 0.04 ? '#ff8a3d' : '#5e5034'} />
        <rect x="279" y="61.5" width="10" height="5" rx="2" fill={level > 0.04 ? '#ffe4bd' : '#857555'} opacity={0.55 + level * 0.45} />
        <text x="284" y="84" textAnchor="middle" fill="#d9f5f2" fontSize="6.2" fontWeight="700" fontFamily="JetBrains Mono Variable, JetBrains Mono, monospace" opacity="0.8">
          13
        </text>

        <text x="160" y="174" fill="#e9fbf9" fontSize="6.4" fontWeight="700" fontFamily="JetBrains Mono Variable, JetBrains Mono, monospace" letterSpacing="1.4" opacity="0.6">
          ARDUINO
        </text>
        <text x="336" y="172" textAnchor="end" fill="#f4fffd" fontSize="18" fontWeight="800" fontFamily="Bricolage Grotesque Variable, Bricolage Grotesque, sans-serif" letterSpacing="0.04em">
          UNO
        </text>
      </g>
    </svg>
  );
}
