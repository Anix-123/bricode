export type ComponentType =
  | 'led'
  | 'button'
  | 'potentiometer'
  | 'light'
  | 'buzzer'
  | 'servo'
  | 'lcd';

export interface SimComponent {
  id: string;
  type: ComponentType;
  label: string;
  pin: number | string;
  color?: 'red' | 'yellow' | 'green' | 'amber';
  mode?: 'pullup' | 'pulldown';
  cols?: number;
  rows?: number;
}

export interface Preset {
  id: string;
  label: string;
  description: string;
  components: SimComponent[];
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
