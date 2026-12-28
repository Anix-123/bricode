import { useCallback, useEffect, useMemo, useRef, useState, useSyncExternalStore } from 'react';
import CodeMirror from '@uiw/react-codemirror';
import { cpp } from '@codemirror/lang-cpp';
import { oneDark } from '@codemirror/theme-one-dark';
import { autocompletion, snippetCompletion, type CompletionContext, type CompletionResult, type Completion } from '@codemirror/autocomplete';
import { keymap, EditorView } from '@codemirror/view';
import { AlertTriangle, Check, Play, RotateCcw, Square } from 'lucide-react';
import { getPreset, lessons } from '../data/curriculum';
import { formatArduinoError } from '../engine/errors';
import { Interpreter } from '../engine/interpreter';
import { parseProgram } from '../engine/parser';
import { VirtualBoard } from '../engine/virtual-board';
import type { WorkshopRequest } from '../state/AppContext';
import { Simulator } from './Simulator';

type DraftSource = 'solution' | 'starter' | 'custom';

interface Draft {
  presetId: string;
  code: string;
  source: DraftSource;
  lessonSlug: string;
}

const DRAFT_KEY = 'bricode.atelier.v1';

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
      program = parseProgram(draft.code);
    } catch (err) {
      board.stopRun(formatArduinoError(err));
      return;
    }

    const interpreter = new Interpreter(program, board);
    interpreterRef.current = interpreter;
    void interpreter.run().then(() => {
      if (interpreterRef.current === interpreter) interpreterRef.current = null;
    });
  }, [draft.code, session.board, stopCurrent]);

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
  const lesson = lessons.find((item) => item.slug === draft.lessonSlug) ?? lessonForPreset(session.presetId);
  const lineCount = draft.code.split('\n').length;

  return (
    <div className="workbench">
      <div className="workbench-toolbar card">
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
        <p className="toolbar-desc">{preset.description}</p>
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
              <span className="mono editor-filename">croquis.ino</span>
              <span className="autosave">
                <Check size={13} aria-hidden="true" /> Sauvegardé
              </span>
            </div>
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
          </header>

          <div className="editor-body">
            <CodeMirror
              value={draft.code}
              theme={oneDark}
              height="100%"
              extensions={extensions}
              basicSetup={BASIC_SETUP}
              onChange={(value) => setDraft((current) => ({ ...current, code: value, source: 'custom' }))}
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
                {draft.source === 'custom' ? 'Code modifié · ' : ''}
                {lineCount} ligne{lineCount > 1 ? 's' : ''}
              </span>
            </div>
          )}
        </section>

        <Simulator board={session.board} preset={preset} snapshot={snapshot} />
      </div>
    </div>
  );
}
