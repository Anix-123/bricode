import { useState } from 'react';
import { Link } from 'react-router-dom';
import { ArrowRight, Check, CircuitBoard, Gauge, Lock, RotateCcw, Sparkles, Trophy } from 'lucide-react';
import { PageHeader } from '../components/AppShell';
import { ProgressRing } from '../components/ProgressRing';
import { getLesson, lessons, modules } from '../data/curriculum';
import { useApp } from '../state/AppContext';

const BADGES = [
  { id: 'spark', title: 'Première étincelle', description: 'Valider sa première leçon.', need: 1, icon: Sparkles },
  { id: 'wiring', title: 'Câblage maîtrisé', description: 'Valider 4 leçons.', need: 4, icon: CircuitBoard },
  { id: 'signals', title: 'As des signaux', description: 'Valider 8 leçons.', need: 8, icon: Gauge },
  { id: 'artisan', title: 'Artisan Arduino', description: 'Valider les 12 leçons.', need: 12, icon: Trophy }
];

export function Progres() {
  const { progress, completedCount, resetProgress } = useApp();
  const [confirming, setConfirming] = useState(false);
  const total = lessons.length;
  const percent = Math.round((completedCount / total) * 100);
  const scored = lessons.filter((lesson) => progress.completed.includes(lesson.slug) && progress.quizScores[lesson.slug] !== undefined);
  const average = scored.length
    ? Math.round(scored.reduce((sum, lesson) => sum + (progress.quizScores[lesson.slug] ?? 0), 0) / scored.length)
    : null;
  const unlocked = BADGES.filter((badge) => completedCount >= badge.need).length;

  const doReset = () => {
    resetProgress();
    setConfirming(false);
  };

  return (
    <div className="page progres">
      <PageHeader
        eyebrow="Tes progrès"
        title="Le chemin parcouru"
        description="Tout est enregistré dans ce navigateur, même sans connexion. Reviens quand tu veux, ta progression t’attend."
      />

      <section className="stats-grid" aria-label="Résumé des progrès">
        <article className="card stat-card stat-main">
          <ProgressRing value={percent} size={132} stroke={11} tone="orange">
            <strong>{percent}%</strong>
            <span>du parcours</span>
          </ProgressRing>
          <div>
            <p className="card-kicker">Leçons terminées</p>
            <h2>
              {completedCount} <span>/ {total}</span>
            </h2>
            <p className="muted-small">
              {completedCount === 0
                ? 'Lance-toi : la première leçon prend moins de 10 minutes.'
                : completedCount === total
                  ? 'Parcours complet. Bravo pour la régularité !'
                  : 'Chaque leçon validée débloque la suivante dans ton esprit, pas dans l’application.'}
            </p>
          </div>
        </article>

        <article className="card stat-card">
          <span className="stat-icon stat-icon-teal" aria-hidden="true">
            <Gauge size={22} />
          </span>
          <p className="card-kicker">Score moyen aux quiz</p>
          <h2>{average === null ? '—' : `${average}%`}</h2>
          <p className="muted-small">{scored.length ? `Sur ${scored.length} quiz validé${scored.length > 1 ? 's' : ''}.` : 'Aucun quiz validé pour le moment.'}</p>
        </article>

        <article className="card stat-card">
          <span className="stat-icon stat-icon-orange" aria-hidden="true">
            <Trophy size={22} />
          </span>
          <p className="card-kicker">Badges débloqués</p>
          <h2>
            {unlocked} <span>/ {BADGES.length}</span>
          </h2>
          <p className="muted-small">{unlocked === BADGES.length ? 'Collection complète !' : 'Continue ton parcours pour tous les obtenir.'}</p>
        </article>
      </section>

      <div className="progress-columns">
        <section className="card breakdown-card" aria-labelledby="breakdown-title">
          <div className="section-head section-head-tight">
            <div>
              <p className="eyebrow">Par module</p>
              <h2 id="breakdown-title">Où tu en es</h2>
            </div>
          </div>
          <div className="breakdown-list">
            {modules.map((mod) => {
              const moduleLessons = mod.lessonSlugs.map((slug) => getLesson(slug)!).filter(Boolean);
              const done = moduleLessons.filter((lesson) => progress.completed.includes(lesson.slug)).length;
              const modPercent = Math.round((done / moduleLessons.length) * 100);
              return (
                <div className={`breakdown-row accent-${mod.accent}`} key={mod.id}>
                  <div className="breakdown-label">
                    <span className="breakdown-num">{String(mod.number).padStart(2, '0')}</span>
                    <div>
                      <strong>{mod.title}</strong>
                      <span>{done}/{moduleLessons.length} leçons</span>
                    </div>
                  </div>
                  <div className="breakdown-bar-wrap">
                    <div className="mini-progress" aria-hidden="true">
                      <span style={{ width: `${modPercent}%` }} />
                    </div>
                    <span className="breakdown-percent">{modPercent}%</span>
                  </div>
                </div>
              );
            })}
          </div>
        </section>

        <section className="card badges-card" aria-labelledby="badges-title">
          <div className="section-head section-head-tight">
            <div>
              <p className="eyebrow">Récompenses</p>
              <h2 id="badges-title">Tes badges</h2>
            </div>
          </div>
          <div className="badges-grid">
            {BADGES.map((badge) => {
              const isUnlocked = completedCount >= badge.need;
              const Icon = isUnlocked ? badge.icon : Lock;
              return (
                <div className={`badge-card${isUnlocked ? ' is-unlocked' : ''}`} key={badge.id}>
                  <span className="badge-icon" aria-hidden="true">
                    <Icon size={22} />
                  </span>
                  <div>
                    <strong>{badge.title}</strong>
                    <p>{badge.description}</p>
                    <span className="badge-status">
                      {isUnlocked ? (
                        <>
                          <Check size={13} strokeWidth={3} aria-hidden="true" /> Débloqué
                        </>
                      ) : (
                        `${Math.min(completedCount, badge.need)}/${badge.need} leçons`
                      )}
                    </span>
                  </div>
                </div>
              );
            })}
          </div>
        </section>
      </div>

      <section className="card quiz-history" aria-labelledby="quiz-history-title">
        <div className="section-head section-head-tight">
          <div>
            <p className="eyebrow">Détail</p>
            <h2 id="quiz-history-title">Tes quiz</h2>
          </div>
          <span className="muted-small">{completedCount}/{total} validés</span>
        </div>
        <ul className="history-list">
          {lessons.map((lesson) => {
            const isDone = progress.completed.includes(lesson.slug);
            const score = progress.quizScores[lesson.slug];
            return (
              <li key={lesson.slug} className={isDone ? '' : 'is-pending'}>
                <span className={`history-num${isDone ? ' is-done' : ''}`} aria-hidden="true">
                  {isDone ? <Check size={14} strokeWidth={3} /> : String(lesson.number).padStart(2, '0')}
                </span>
                <span className="history-title">{lesson.title}</span>
                <span className={`history-score${isDone ? ' is-done' : ''}`}>{isDone ? `${score ?? 100}%` : 'À valider'}</span>
                <Link to={`/lecon/${lesson.slug}`} className="history-link" aria-label={`Ouvrir la leçon ${lesson.title}`}>
                  {isDone ? 'Revoir' : 'Ouvrir'} <ArrowRight size={14} aria-hidden="true" />
                </Link>
              </li>
            );
          })}
        </ul>
      </section>

      <section className="reset-zone">
        {confirming ? (
          <div className="confirm-box" role="alertdialog" aria-label="Confirmer la remise à zéro">
            <p>Effacer toute ta progression, tes scores et tes badges ? Cette action est définitive.</p>
            <div className="confirm-actions">
              <button type="button" className="btn btn-danger" onClick={doReset}>
                Oui, tout effacer
              </button>
              <button type="button" className="btn btn-ghost" onClick={() => setConfirming(false)}>
                Annuler
              </button>
            </div>
          </div>
        ) : (
          <button type="button" className="text-link text-link-muted" onClick={() => setConfirming(true)}>
            <RotateCcw size={15} aria-hidden="true" /> Réinitialiser ma progression
          </button>
        )}
      </section>
    </div>
  );
}
