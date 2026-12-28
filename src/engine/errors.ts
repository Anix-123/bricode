export type ArduinoErrorKind = 'syntax' | 'runtime';

export class ArduinoError extends Error {
  readonly line?: number;
  readonly kind: ArduinoErrorKind;

  constructor(message: string, line?: number, kind: ArduinoErrorKind = 'syntax') {
    super(message);
    this.name = 'ArduinoError';
    this.line = line;
    this.kind = kind;
  }
}

export function formatArduinoError(error: unknown): string {
  if (error instanceof ArduinoError) {
    return error.line ? `Ligne ${error.line} : ${error.message}` : error.message;
  }
  if (error instanceof Error) return error.message;
  return 'Une erreur inconnue est survenue.';
}
