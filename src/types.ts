export type ComponentType =
  | 'led'
  | 'resistor'
  | 'button'
  | 'potentiometer'
  | 'light'
  | 'buzzer'
  | 'servo'
  | 'lcd';

export type TerminalRole = 'signal' | 'power' | 'gnd' | 'neutral';

export interface TerminalDef {
  id: string;
  label: string;
  short: string;
  role: TerminalRole;
}

export interface ComponentCatalogEntry {
  type: ComponentType;
  label: string;
  hint: string;
  terminals: TerminalDef[];
  defaults: Partial<SimComponent>;
}

export type WireEnd =
  | { kind: 'board'; pin: string }
  | { kind: 'part'; part: string; terminal: string };

export interface Wire {
  id: string;
  from: WireEnd;
  to: WireEnd;
}

export interface SimComponent {
  id: string;
  type: ComponentType;
  label: string;
  pin: number | string;
  color?: 'red' | 'yellow' | 'green' | 'amber';
  mode?: 'pullup' | 'pulldown';
  cols?: number;
  rows?: number;
  /** Position libre sur le canevas du labo (pixels, coin haut gauche). Absent : disposition en grille. */
  x?: number;
  y?: number;
}

export interface Preset {
  id: string;
  label: string;
  description: string;
  components: SimComponent[];
  /** Fils du montage. Absent : le câblage est déduit des broches (pin) de chaque composant. */
  wires?: Wire[];
}

export type LessonBlock =
  | { type: 'p'; text: string }
  | { type: 'h'; text: string }
  | { type: 'list'; items: string[] }
  | { type: 'steps'; items: string[] }
  | { type: 'tip'; tone: 'astuce' | 'attention' | 'cle'; title: string; text: string }
  | { type: 'syntax'; title: string; code: string; caption?: string };

export interface QuizQuestion {
  question: string;
  options: string[];
  answer: number;
  explanation: string;
}

export interface Challenge {
  title: string;
  brief: string;
  hint: string;
}

export interface Lesson {
  slug: string;
  number: number;
  title: string;
  summary: string;
  duration: number;
  objectives: string[];
  preset: string;
  blocks: LessonBlock[];
  solutionCode: string;
  starterCode: string;
  challenge: Challenge;
  quiz: QuizQuestion[];
}

export interface Module {
  id: string;
  number: number;
  title: string;
  description: string;
  accent: string;
  lessonSlugs: string[];
}

export interface Curriculum {
  title: string;
  modules: Module[];
  lessons: Lesson[];
  presets: Preset[];
}

export interface ProgressState {
  completed: string[];
  quizScores: Record<string, number>;
  lastLesson: string | null;
}
