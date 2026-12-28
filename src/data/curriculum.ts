import raw from './curriculum.json';
import type { Curriculum, Lesson, Module, Preset } from '../types';

export const curriculum = raw as unknown as Curriculum;
export const modules: Module[] = curriculum.modules;
export const lessons: Lesson[] = curriculum.lessons;
export const presets: Preset[] = curriculum.presets;

export const lessonBySlug = new Map(lessons.map((lesson) => [lesson.slug, lesson]));
export const presetById = new Map(presets.map((preset) => [preset.id, preset]));

export function getLesson(slug: string | undefined): Lesson | undefined {
  return slug ? lessonBySlug.get(slug) : undefined;
}

export function getPreset(id: string): Preset {
  return presetById.get(id) ?? presets[0];
}

export function getModuleForLesson(slug: string): Module {
  return modules.find((m) => m.lessonSlugs.includes(slug)) ?? modules[0];
}

export function getLessonIndex(slug: string): number {
  return lessons.findIndex((lesson) => lesson.slug === slug);
}

export function getAdjacentLessons(slug: string): { previous?: Lesson; next?: Lesson } {
  const index = getLessonIndex(slug);
  if (index < 0) return {};
  return {
    previous: index > 0 ? lessons[index - 1] : undefined,
    next: index < lessons.length - 1 ? lessons[index + 1] : undefined
  };
}

export function getNextIncomplete(completed: string[]): Lesson {
  return lessons.find((lesson) => !completed.includes(lesson.slug)) ?? lessons[lessons.length - 1];
}

export function totalDuration(): number {
  return lessons.reduce((sum, lesson) => sum + lesson.duration, 0);
}

export const accentLabels: Record<string, string> = {
  orange: 'Découverte',
  teal: 'Entrées / sorties',
  blue: 'Analogique',
  plum: 'Création'
};
