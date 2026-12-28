/** Convertit une broche (numéro ou nom « A0 ») en numéro interne. A0 = 14 … A5 = 19. */
export function normalizePin(pin: number | string): number {
  if (typeof pin === 'string') {
    const analog = /^A([0-5])$/i.exec(pin.trim());
    if (analog) return 14 + Number(analog[1]);
    const parsed = Number(pin);
    if (Number.isFinite(parsed)) return Math.trunc(parsed);
    return -1;
  }
  if (!Number.isFinite(pin)) return -1;
  return Math.trunc(pin);
}

/** Nom lisible d'une broche : 14 → « A0 », 9 → « 9 ». */
export function pinLabel(pin: number | string): string {
  const n = normalizePin(pin);
  if (n >= 14 && n <= 19) return `A${n - 14}`;
  return String(n);
}

export const PWM_PINS = new Set([3, 5, 6, 9, 10, 11]);
