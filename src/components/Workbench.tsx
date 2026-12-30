import { useCallback, useEffect, useMemo, useRef, useState, useSyncExternalStore } from 'react';
import CodeMirror from '@uiw/react-codemirror';
import { cpp } from '@codemirror/lang-cpp';
import { oneDark } from '@codemirror/theme-one-dark';
import { autocompletion, snippetCompletion, type CompletionContext, type CompletionResult, type Completion } from '@codemirror/autocomplete';
import { keymap, EditorView } from '@codemirror/view';
import { AlertTriangle, BookOpen, Check, FlaskConical, Play, RotateCcw, Square } from 'lucide-react';
import { getPreset, lessons } from '../data/curriculum';
import { BOARD_TERMINAL_IDS, COMPONENT_CATALOG, createComponent, terminalsOf } from '../engine/components';
import { formatArduinoError } from '../engine/errors';
import { Interpreter } from '../engine/interpreter';
import { parseProgram } from '../engine/parser';
import { VirtualBoard } from '../engine/virtual-board';
import type { WorkshopRequest } from '../state/AppContext';
import type { ComponentType, SimComponent, Wire, WireEnd } from '../types';
import { Simulator } from './Simulator';

type DraftSource = 'solution' | 'starter' | 'custom';

interface Draft {
  presetId: string;
  code: string;
  source: DraftSource;
  lessonSlug: string;
}

const DRAFT_KEY = 'bricode.atelier.v1';
const LAB_KEY = 'bricode.labo.v1';

const LAB_CODE = `// Labo : câble ton montage, puis écris ton programme ici.
// Exemple : la LED intégrée clignote, même sans aucun fil.
void setup() {
  pinMode(LED_BUILTIN, OUTPUT);
}

void loop() {
  digitalWrite(LED_BUILTIN, HIGH);
  delay(500);
  digitalWrite(LED_BUILTIN, LOW);
  delay(500);
}
`;

interface LabContent {
  components: SimComponent[];
  wires: Wire[];
  code: string;
}

const EMPTY_LAB: LabContent = { components: [], wires: [], code: LAB_CODE };

function sanitizeLab(input: unknown): LabContent {
  if (!input || typeof input !== 'object') return EMPTY_LAB;
  const value = input as { components?: unknown; wires?: unknown; code?: unknown };
  const types = new Set<string>(COMPONENT_CATALOG.map((entry) => entry.type));
  const components: SimComponent[] = [];
  if (Array.isArray(value.components)) {
    for (const raw of value.components) {
      if (!raw || typeof raw !== 'object') continue;
      const c = raw as Partial<SimComponent>;
      if (typeof c.id !== 'string' || typeof c.type !== 'string' || !types.has(c.type)) continue;
      if (components.some((item) => item.id === c.id)) continue;
      const base = createComponent(c.type as ComponentType, c.id);
      const coord = (value: unknown) => (typeof value === 'number' && Number.isFinite(value) && value >= 0 ? Math.round(value) : undefined);
      components.push({
        ...base,
        label: typeof c.label === 'string' ? c.label : base.label,
        color: c.color === 'red' || c.color === 'yellow' || c.color === 'green' || c.color === 'amber' ? c.color : base.color,
        cols: typeof c.cols === 'number' ? c.cols : base.cols,
        rows: typeof c.rows === 'number' ? c.rows : base.rows,
        x: coord(c.x),
        y: coord(c.y)
      });
    }
  }
  const parts = new Map(components.map((item) => [item.id, new Set(terminalsOf(item.type).map((terminal) => terminal.id))]));
  const isEnd = (raw: unknown): WireEnd | null => {
    if (!raw || typeof raw !== 'object') return null;
    const e = raw as { kind?: unknown; pin?: unknown; part?: unknown; terminal?: unknown };
    if (e.kind === 'board' && typeof e.pin === 'string' && BOARD_TERMINAL_IDS.includes(e.pin)) {
      return { kind: 'board', pin: e.pin };
    }
    if (e.kind === 'part' && typeof e.part === 'string' && typeof e.terminal === 'string' && parts.get(e.part)?.has(e.terminal)) {
      return { kind: 'part', part: e.part, terminal: e.terminal };
    }
    return null;
  };
  const wires: Wire[] = [];
  if (Array.isArray(value.wires)) {
    for (const raw of value.wires) {
      if (!raw || typeof raw !== 'object') continue;
      const w = raw as { id?: unknown; from?: unknown; to?: unknown };
      const from = isEnd(w.from);
      const to = isEnd(w.to);
      if (typeof w.id !== 'string' || !from || !to) continue;
      if (wires.some((item) => item.id === w.id)) continue;
      wires.push({ id: w.id, from, to });
    }
  }
  return { components, wires, code: typeof value.code === 'string' ? value.code : LAB_CODE };
}

function loadLab(): LabContent {
  try {
    const raw = localStorage.getItem(LAB_KEY);
    if (!raw) return EMPTY_LAB;
    return sanitizeLab(JSON.parse(raw));
  } catch {
    return EMPTY_LAB;
  }
}

function labPreset(content: LabContent) {
  return {
    id: 'lab',
    label: 'Labo',
    description: 'Montage libre : à toi de choisir les composants et de les relier.',
    components: content.components,
    wires: content.wires
  };
}

function lessonForPreset(presetId: string) {
  return lessons.find((lesson) => lesson.preset === presetId) ?? lessons[0];
}

function defaultDraft(): Draft {
  const lesson = lessons.find((item) => item.slug === 'faire-clignoter-la-led') ?? lessons[0];
  return { presetId: lesson.preset, code: lesson.solutionCode, source: 'solution', lessonSlug: lesson.slug };
}

function sanitizeDraft(input: unknown): Draft | null {
  if (!input || typeof input !== 'object') return null;
  const value = input as Partial<Draft>;
  if (typeof value.presetId !== 'string' || !lessons.some((lesson) => lesson.preset === value.presetId)) return null;
  if (typeof value.code !== 'string') return null;
  const lesson = lessonForPreset(value.presetId);
  const source: DraftSource = value.source === 'starter' || value.source === 'solution' || value.source === 'custom' ? value.source : 'custom';
  return {
    presetId: value.presetId,
    code: value.code,
    source,
    lessonSlug: typeof value.lessonSlug === 'string' && lessons.some((item) => item.slug === value.lessonSlug) ? value.lessonSlug : lesson.slug
  };
}

function loadSavedDraft(): Draft | null {
  try {
    const raw = localStorage.getItem(DRAFT_KEY);
    if (!raw) return null;
    return sanitizeDraft(JSON.parse(raw));
  } catch {
    return null;
  }
}

const COMPLETIONS: Completion[] = [
  { label: 'pinMode', type: 'function', detail: '(broche, OUTPUT | INPUT | INPUT_PULLUP)', apply: 'pinMode()' },
  { label: 'digitalWrite', type: 'function', detail: '(broche, HIGH | LOW)', apply: 'digitalWrite()' },
  { label: 'digitalRead', type: 'function', detail: '(broche) → HIGH ou LOW', apply: 'digitalRead()' },
  { label: 'analogRead', type: 'function', detail: '(A0…A5) → 0 à 1023', apply: 'analogRead()' },
  { label: 'analogWrite', type: 'function', detail: '(broche PWM, 0 à 255)', apply: 'analogWrite()' },
  { label: 'delay', type: 'function', detail: '(millisecondes)', apply: 'delay()' },
  { label: 'millis', type: 'function', detail: 'Temps écoulé depuis le démarrage (ms)', apply: 'millis()' },
  { label: 'map', type: 'function', detail: '(valeur, min1, max1, min2, max2)', apply: 'map()' },
  { label: 'constrain', type: 'function', detail: '(valeur, min, max)', apply: 'constrain()' },
  { label: 'tone', type: 'function', detail: '(broche, fréquence [, durée])', apply: 'tone()' },
  { label: 'noTone', type: 'function', detail: '(broche)', apply: 'noTone()' },
  { label: 'Serial.begin', type: 'function', detail: '(9600)', apply: 'Serial.begin(9600)' },
  { label: 'Serial.print', type: 'function', detail: '(texte ou valeur)', apply: 'Serial.print()' },
  { label: 'Serial.println', type: 'function', detail: '(texte ou valeur, puis retour à la ligne)', apply: 'Serial.println()' },
  { label: 'HIGH', type: 'constant', detail: 'Niveau haut (5 V)' },
  { label: 'LOW', type: 'constant', detail: 'Niveau bas (0 V)' },
  { label: 'OUTPUT', type: 'constant', detail: 'Broche en sortie' },
  { label: 'INPUT', type: 'constant', detail: 'Broche en entrée' },
  { label: 'INPUT_PULLUP', type: 'constant', detail: 'Entrée avec résistance de rappel interne' },
  { label: 'LED_BUILTIN', type: 'constant', detail: 'LED intégrée (broche 13)' },
  { label: 'A0', type: 'constant', detail: 'Broche analogique A0' },
  { label: 'A1', type: 'constant', detail: 'Broche analogique A1' },
  snippetCompletion('for (int ${i} = 0; ${i} < ${limite}; ${i}++) {\n  ${}\n}', { label: 'for', type: 'keyword', detail: 'Boucle for' }),
  snippetCompletion('if (${condition}) {\n  ${}\n} else {\n  ${}\n}', { label: 'if', type: 'keyword', detail: 'Condition if / else' }),
  snippetCompletion('void setup() {\n  ${}\n}\n\nvoid loop() {\n  ${}\n}', { label: 'setup + loop', type: 'keyword', detail: 'Structure complète d’un croquis' })
];

function arduinoCompletions(context: CompletionContext): CompletionResult | null {
  const word = context.matchBefore(/[A-Za-z_]\w*/);
  if (!word || (word.from === word.to && !context.explicit)) return null;
  return { from: word.from, options: COMPLETIONS, validFor: /^\w*$/ };
}

const editorTheme = EditorView.theme(
  {
    '&': {
      backgroundColor: '#111a17',
      color: '#f1ede2',
      fontSize: '13.5px'
    },
    '.cm-scroller': {
      fontFamily: "'JetBrains Mono Variable', 'JetBrains Mono', ui-monospace, monospace",
      lineHeight: '1.65'
    },
    '.cm-content': {
      caretColor: '#ffb38f',
      padding: '14px 0 18px'
    },
    '.cm-gutters': {
      backgroundColor: '#111a17',
      color: '#586a62',
      border: 'none',
      paddingRight: '6px'
    },
    '.cm-activeLine': { backgroundColor: 'rgba(255, 255, 255, 0.04)' },
    '.cm-activeLineGutter': { backgroundColor: 'rgba(255, 255, 255, 0.04)', color: '#c6d1cb' },
    '.cm-selectionBackground, &.cm-focused .cm-selectionBackground, .cm-content ::selection': {
      backgroundColor: 'rgba(255, 107, 53, 0.28) !important'
    },
    '&.cm-focused': { outline: 'none' },
    '.cm-matchingBracket': { backgroundColor: 'rgba(255, 210, 63, 0.2)', outline: '1px solid rgba(255, 210, 63, 0.45)' },
    '.cm-tooltip': {
      backgroundColor: '#1b2824',
      border: '1px solid #34443e',
      borderRadius: '10px',
      color: '#f1ede2',
      overflow: 'hidden'
    },
    '.cm-tooltip-autocomplete > ul > li[aria-selected]': {
      backgroundColor: '#ff6b35',
      color: '#18231f'
    },
    '.cm-completionDetail': { color: '#94a39c', fontStyle: 'normal' },
    '.cm-tooltip-autocomplete > ul > li[aria-selected] .cm-completionDetail': { color: '#3b2a20' }
  },
  { dark: true }
);

const BASIC_SETUP = {
  lineNumbers: true,
  foldGutter: false,
  highlightActiveLine: true,
  highlightActiveLineGutter: true,
  autocompletion: true,
  bracketMatching: true,
  closeBrackets: true,
  indentOnInput: true,
  tabSize: 2,
  highlightSelectionMatches: false,
  searchKeymap: true
};

const EXTENSIONS = [cpp(), editorTheme, autocompletion({ override: [arduinoCompletions] }), EditorView.lineWrapping];

interface Session {
  board: VirtualBoard;
  presetId: string;
}

interface WorkbenchProps {
  request: WorkshopRequest | null;
  onRequestConsumed: () => void;
}

export function Workbench({ request, onRequestConsumed }: WorkbenchProps) {
  const [initialDraft] = useState<Draft>(() => {
    if (request) {
      const clean = sanitizeDraft({
        presetId: request.presetId,
        code: request.code,
        source: request.source,
        lessonSlug: request.lessonSlug
      });
      if (clean) return clean;
    }
    return loadSavedDraft() ?? defaultDraft();
  });
  const [draft, setDraft] = useState<Draft>(initialDraft);
  const [session, setSession] = useState<Session>(() => ({
    board: new VirtualBoard(getPreset(initialDraft.presetId)),
    presetId: initialDraft.presetId
  }));
  const interpreterRef = useRef<Interpreter | null>(null);
  const runRef = useRef<() => void>(() => {});

  const snapshot = useSyncExternalStore(session.board.subscribe, session.board.getSnapshot);
  const [mode, setMode] = useState<'lesson' | 'lab'>('lesson');
  const [labCode, setLabCode] = useState(() => loadLab().code);
  const activeCode = mode === 'lab' ? labCode : draft.code;

  // La demande venue d'une leçon est consommée une seule fois, à l'ouverture de l'atelier.
  useEffect(() => {
    if (request) onRequestConsumed();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  useEffect(() => {
    try {
      localStorage.setItem(DRAFT_KEY, JSON.stringify(draft));
    } catch {
      // Le stockage local peut être indisponible : le code reste en mémoire.
    }
  }, [draft]);

  // Le labo (composants, fils et code) est sauvegardé à chaque changement de câblage ou de code.
  useEffect(() => {
    if (mode !== 'lab' || session.presetId !== 'lab') return;
    try {
      localStorage.setItem(
        LAB_KEY,
        JSON.stringify({ code: labCode, components: snapshot.components, wires: snapshot.wires })
      );
    } catch {
      // Le stockage local peut être indisponible : le labo reste en mémoire.
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [mode, session.presetId, snapshot.revision, labCode]);

  // Arrêter proprement l'interpréteur quand on quitte l'atelier.
  useEffect(() => {
    return () => {
      interpreterRef.current?.stop();
    };
  }, []);

  const stopCurrent = useCallback((board: VirtualBoard) => {
    const interpreter = interpreterRef.current;
    interpreterRef.current = null;
    interpreter?.stop();
    if (board.getSnapshot().running) board.stopRun();
  }, []);

  const loadDraft = (next: Draft) => {
    const currentBoard = session.board;
    stopCurrent(currentBoard);
    if (next.presetId !== session.presetId) {
      const nextBoard = new VirtualBoard(getPreset(next.presetId));
      setSession({ board: nextBoard, presetId: next.presetId });
    } else {
      currentBoard.stopRun(null);
    }
    setDraft(next);
  };

  const handleSelectPreset = (presetId: string) => {
    const lesson = lessonForPreset(presetId);
    loadDraft({ presetId, code: lesson.solutionCode, source: 'solution', lessonSlug: lesson.slug });
  };

  const handleSource = (source: 'solution' | 'starter') => {
    const lesson = lessons.find((item) => item.slug === draft.lessonSlug) ?? lessonForPreset(draft.presetId);
    loadDraft({
      ...draft,
      lessonSlug: lesson.slug,
      code: source === 'solution' ? lesson.solutionCode : lesson.starterCode,
      source
    });
  };

  const handleRun = useCallback(() => {
    const board = session.board;
    stopCurrent(board);
    board.prepareRun();

    let program;
    try {
      program = parseProgram(activeCode);
    } catch (err) {
      board.stopRun(formatArduinoError(err));
      return;
    }

    const interpreter = new Interpreter(program, board);
    interpreterRef.current = interpreter;
    void interpreter.run().then(() => {
      if (interpreterRef.current === interpreter) interpreterRef.current = null;
    });
  }, [activeCode, session.board, stopCurrent]);

  const openLab = () => {
    if (mode === 'lab') return;
    stopCurrent(session.board);
    const saved = loadLab();
    const board = new VirtualBoard(labPreset(saved));
    setLabCode(saved.code);
    setMode('lab');
    setSession({ board, presetId: 'lab' });
  };

  const openLessons = () => {
    if (mode === 'lesson') return;
    stopCurrent(session.board);
    const board = new VirtualBoard(getPreset(draft.presetId));
    setMode('lesson');
    setSession({ board, presetId: draft.presetId });
  };

  runRef.current = handleRun;

  const handleStop = () => {
    stopCurrent(session.board);
  };

  const handleReset = () => {
    const board = session.board;
    stopCurrent(board);
    board.prepareRun();
    board.stopRun(null);
  };

  const keymapExtension = useMemo(
    () =>
      keymap.of([
        {
          key: 'Mod-Enter',
          run: () => {
            runRef.current();
            return true;
          }
        }
      ]),
    []
  );

  const extensions = useMemo(() => [...EXTENSIONS, keymapExtension], [keymapExtension]);

  const preset = getPreset(session.presetId);
  const lesson = lessons.find((item) => item.slug === draft.lessonSlug) ?? lessonForPreset(draft.presetId);
  const lineCount = activeCode.split('\n').length;
  const toolbarDescription =
    mode === 'lab'
      ? 'Labo : ajoute des composants, place-les librement sur la planche, relie les fils à la main, puis teste ton programme. Tout reste dans ce navigateur.'
      : preset.description;

  return (
    <div className="workbench">
      <div className="workbench-toolbar card">
        <div className="mode-switch" role="group" aria-label="Mode de l’atelier">
          <button
            type="button"
            className={mode === 'lesson' ? 'is-active' : ''}
            aria-pressed={mode === 'lesson'}
            onClick={openLessons}
          >
            <BookOpen size={14} aria-hidden="true" /> Montages
          </button>
          <button
            type="button"
            className={mode === 'lab' ? 'is-active' : ''}
            aria-pressed={mode === 'lab'}
            onClick={openLab}
          >
            <FlaskConical size={14} aria-hidden="true" /> Labo
          </button>
        </div>
        {mode === 'lesson' && (
          <div className="montage-picker">
            <label htmlFor="montage-select" className="toolbar-label">
              Montage
            </label>
            <select
              id="montage-select"
              className="montage-select"
              value={session.presetId}
              onChange={(event) => handleSelectPreset(event.target.value)}
            >
              {lessons.map((item) => (
                <option key={item.slug} value={item.preset}>
                  {String(item.number).padStart(2, '0')} · {item.title}
                </option>
              ))}
            </select>
          </div>
        )}
        <p className="toolbar-desc">{toolbarDescription}</p>
        <div className="toolbar-actions">
          <button type="button" className="btn btn-primary" onClick={handleRun}>
            <Play size={17} fill="currentColor" aria-hidden="true" /> Exécuter
          </button>
          <button type="button" className="btn btn-ghost" onClick={handleStop} disabled={!snapshot.running}>
            <Square size={15} fill="currentColor" aria-hidden="true" /> Arrêter
          </button>
          <button
            type="button"
            className="btn btn-icon-ghost"
            onClick={handleReset}
            aria-label="Réinitialiser le simulateur"
            title="Réinitialiser le simulateur"
          >
            <RotateCcw size={17} aria-hidden="true" />
          </button>
        </div>
      </div>

      <div className="workbench-grid">
        <section className="editor-panel" aria-label="Éditeur de code Arduino">
          <header className="editor-head">
            <div className="editor-head-left">
              <span className="codeblock-dots" aria-hidden="true">
                <i />
                <i />
                <i />
              </span>
              <span className="mono editor-filename">{mode === 'lab' ? 'labo.ino' : 'croquis.ino'}</span>
              <span className="autosave">
                <Check size={13} aria-hidden="true" /> Sauvegardé
              </span>
            </div>
            {mode === 'lab' ? (
              <span className="lab-badge">
                <FlaskConical size={13} aria-hidden="true" /> Labo
              </span>
            ) : (
              <div className="source-toggle" role="group" aria-label="Charger un code de la leçon">
                <button
                  type="button"
                  className={draft.source === 'starter' ? 'is-active' : ''}
                  onClick={() => handleSource('starter')}
                  title={`Recharger le code de départ de « ${lesson.title} »`}
                >
                  Départ
                </button>
                <button
                  type="button"
                  className={draft.source === 'solution' ? 'is-active' : ''}
                  onClick={() => handleSource('solution')}
                  title={`Recharger la solution de « ${lesson.title} »`}
                >
                  Solution
                </button>
              </div>
            )}
          </header>

          <div className="editor-body">
            <CodeMirror
              value={activeCode}
              theme={oneDark}
              height="100%"
              extensions={extensions}
              basicSetup={BASIC_SETUP}
              onChange={(value) => {
                if (mode === 'lab') setLabCode(value);
                else setDraft((current) => ({ ...current, code: value, source: 'custom' }));
              }}
              aria-label="Code Arduino"
            />
          </div>

          {snapshot.error ? (
            <div className="editor-error" role="alert">
              <AlertTriangle size={17} aria-hidden="true" />
              <span>{snapshot.error}</span>
            </div>
          ) : (
            <div className="editor-hint">
              <span>
                <kbd>Ctrl</kbd>/<kbd>⌘</kbd> + <kbd>Entrée</kbd> pour exécuter
              </span>
              <span>
                {mode === 'lesson' && draft.source === 'custom' ? 'Code modifié · ' : ''}
                {lineCount} ligne{lineCount > 1 ? 's' : ''}
              </span>
            </div>
          )}
        </section>

        <Simulator board={session.board} snapshot={snapshot} labMode={mode === 'lab'} />
      </div>
    </div>
  );
}
