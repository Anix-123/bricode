import { Link } from 'react-router-dom';
import { ArrowRight, Check, ChevronRight, Clock, Code2 } from 'lucide-react';
import { PageHeader } from '../components/AppShell';
import { lessons, modules, getLesson, getNextIncomplete, getPreset } from '../data/curriculum';
import { useApp } from '../state/AppContext';

export function Parcours() {
  const { progress, completedCount } = useApp();
  const nextLesson = getNextIncomplete(progress.completed);
  const percent = Math.round((completedCount / lessons.length) * 100);
  const allDone = completedCount === lessons.length;

  return (
    <div className="page parcours">
      <PageHeader
        eyebrow="Ton parcours"
        title="Les bases de l’Arduino, pas à pas"
        description="Chaque leçon tient en quelques minutes : une idée, un montage, un code à essayer, puis un petit quiz pour vérifier que c’est acquis."
      />

      <section className="card path-summary">
        <div className="path-summary-main">
          <div className="path-summary-top">
            <span className="pill pill-soft">
              {allDone ? 'Parcours terminé' : `Prochaine étape · Leçon ${nextLesson.number}`}
            </span>
            <span className="muted-small">{percent}% du parcours</span>
          </div>
          <div className="path-bar" aria-hidden="true">
            <span style={{ width: `${percent}%` }} />
          </div>
          <p className="path-summary-text">
            {allDone
              ? 'Toutes les leçons sont validées. Tu peux revoir n’importe quelle étape ou aller bricoler dans l’atelier.'
              : `Encore ${lessons.length - completedCount} leçon${lessons.length - completedCount > 1 ? 's' : ''} pour terminer. On enchaîne avec « ${nextLesson.title} ».`}
          </p>
        </div>
        <Link to={`/lecon/${nextLesson.slug}`} className="btn btn-primary btn-lg">
          {completedCount === 0 ? 'Commencer' : allDone ? 'Revoir' : 'Continuer'} <ArrowRight size={18} aria-hidden="true" />
        </Link>
      </section>

      <div className="path-modules">
        {modules.map((mod) => {
          const moduleLessons = mod.lessonSlugs.map((slug) => getLesson(slug)!).filter(Boolean);
          const done = moduleLessons.filter((lesson) => progress.completed.includes(lesson.slug)).length;
          const modPercent = Math.round((done / moduleLessons.length) * 100);
          return (
            <section className={`card module-section accent-${mod.accent}`} key={mod.id} aria-labelledby={`module-${mod.id}`}>
              <header className="module-section-head">
                <div className="module-badge" aria-hidden="true">
                  {String(mod.number).padStart(2, '0')}
                </div>
                <div className="module-section-title">
                  <p className="card-kicker">Module {mod.number}</p>
                  <h2 id={`module-${mod.id}`}>{mod.title}</h2>
                  <p>{mod.description}</p>
                </div>
                <div className="module-section-progress">
                  <span>
                    <strong>{done}</strong>/{moduleLessons.length}
                  </span>
                  <div className="mini-progress" aria-hidden="true">
                    <span style={{ width: `${modPercent}%` }} />
                  </div>
                </div>
              </header>

              <ol className="lesson-list">
                {moduleLessons.map((lesson) => {
                  const isDone = progress.completed.includes(lesson.slug);
                  const isNext = !isDone && lesson.slug === nextLesson.slug;
                  return (
                    <li key={lesson.slug}>
                      <Link to={`/lecon/${lesson.slug}`} className={`lesson-row${isDone ? ' is-done' : ''}${isNext ? ' is-next' : ''}`}>
                        <span className="lesson-row-marker" aria-hidden="true">
                          {isDone ? <Check size={17} strokeWidth={2.8} /> : String(lesson.number).padStart(2, '0')}
                        </span>
                        <span className="lesson-row-content">
                          <span className="lesson-row-title-line">
                            <strong>{lesson.title}</strong>
                            {isDone && <span className="status-pill status-done">Terminée</span>}
                            {isNext && <span className="status-pill status-next">Prochaine étape</span>}
                          </span>
                          <span className="lesson-row-summary">{lesson.summary}</span>
                          <span className="lesson-row-meta">
                            <span>
                              <Clock size={14} aria-hidden="true" /> {lesson.duration} min
                            </span>
                            <span>
                              <Code2 size={14} aria-hidden="true" /> {getPreset(lesson.preset).label}
                            </span>
                          </span>
                        </span>
                        <ChevronRight size={20} className="lesson-row-arrow" aria-hidden="true" />
                      </Link>
                    </li>
                  );
                })}
              </ol>
            </section>
          );
        })}
      </div>
    </div>
  );
}
