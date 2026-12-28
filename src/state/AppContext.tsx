import { createContext, useCallback, useContext, useEffect, useMemo, useState, type ReactNode } from 'react';
import { lessons } from '../data/curriculum';
import type { ProgressState } from '../types';

export interface WorkshopRequest {
  presetId: string;
  code: string;
  source: 'solution' | 'starter';
  lessonSlug: string;
  nonce: number;
}

interface AppContextValue {
  progress: ProgressState;
  completedCount: number;
  completeLesson: (slug: string, percentage: number) => void;
  visitLesson: (slug: string) => void;
  resetProgress: () => void;
  workshopRequest: WorkshopRequest | null;
  openWorkshop: (request: Omit<WorkshopRequest, 'nonce'>) => void;
  clearWorkshopRequest: () => void;
}

const STORAGE_KEY = 'bricode.progress.v1';
const EMPTY_PROGRESS: ProgressState = { completed: [], quizScores: {}, lastLesson: null };

function loadProgress(): ProgressState {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (!raw) return EMPTY_PROGRESS;
    const parsed = JSON.parse(raw) as Partial<ProgressState>;
    const validSlugs = new Set(lessons.map((lesson) => lesson.slug));
    const completed = Array.isArray(parsed.completed)
      ? parsed.completed.filter((slug): slug is string => typeof slug === 'string' && validSlugs.has(slug))
      : [];
    const quizScores: Record<string, number> = {};
    if (parsed.quizScores && typeof parsed.quizScores === 'object') {
      for (const [slug, score] of Object.entries(parsed.quizScores)) {
        if (validSlugs.has(slug) && typeof score === 'number') quizScores[slug] = score;
      }
    }
    const lastLesson =
      typeof parsed.lastLesson === 'string' && validSlugs.has(parsed.lastLesson) ? parsed.lastLesson : null;
    return { completed: [...new Set(completed)], quizScores, lastLesson };
  } catch {
    return EMPTY_PROGRESS;
  }
}

const AppContext = createContext<AppContextValue | null>(null);

export function AppProvider({ children }: { children: ReactNode }) {
  const [progress, setProgress] = useState<ProgressState>(loadProgress);
  const [workshopRequest, setWorkshopRequest] = useState<WorkshopRequest | null>(null);

  useEffect(() => {
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(progress));
    } catch {
      // Le stockage peut être plein ou bloqué : l'application reste utilisable.
    }
  }, [progress]);

  const completeLesson = useCallback((slug: string, percentage: number) => {
    setProgress((current) => ({
      completed: current.completed.includes(slug) ? current.completed : [...current.completed, slug],
      quizScores: {
        ...current.quizScores,
        [slug]: Math.max(current.quizScores[slug] ?? 0, Math.round(percentage))
      },
      lastLesson: slug
    }));
  }, []);

  const visitLesson = useCallback((slug: string) => {
    setProgress((current) => (current.lastLesson === slug ? current : { ...current, lastLesson: slug }));
  }, []);

  const resetProgress = useCallback(() => {
    setProgress(EMPTY_PROGRESS);
  }, []);

  const openWorkshop = useCallback((request: Omit<WorkshopRequest, 'nonce'>) => {
    setWorkshopRequest({ ...request, nonce: Date.now() });
  }, []);

  const clearWorkshopRequest = useCallback(() => {
    setWorkshopRequest(null);
  }, []);

  const value = useMemo<AppContextValue>(
    () => ({
      progress,
      completedCount: progress.completed.length,
      completeLesson,
      visitLesson,
      resetProgress,
      workshopRequest,
      openWorkshop,
      clearWorkshopRequest
    }),
    [progress, completeLesson, visitLesson, resetProgress, workshopRequest, openWorkshop, clearWorkshopRequest]
  );

  return <AppContext.Provider value={value}>{children}</AppContext.Provider>;
}

export function useApp(): AppContextValue {
  const context = useContext(AppContext);
  if (!context) throw new Error('useApp doit être utilisé dans AppProvider.');
  return context;
}
