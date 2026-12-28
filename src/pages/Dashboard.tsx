import { Link } from 'react-router-dom';
import {
  ArrowRight,
  Check,
  CheckCircle2,
  ChevronRight,
  Clock,
  Code2,
  Play,
  Sparkles,
  WifiOff
} from 'lucide-react';
import { lessons, modules, getLesson, getModuleForLesson, getNextIncomplete, getPreset, totalDuration } from '../data/curriculum';
import { useApp } from '../state/AppContext';
import { ProgressRing } from '../components/ProgressRing';

function HeroIllustration() {
  return (
    <svg className="hero-svg" viewBox="0 0 520 400" role="img" aria-label="Carte Arduino reliée à une LED allumée, avec l’instruction digitalWrite(13, HIGH)">
      <defs>
        <pattern id="hero-dots" width="22" height="22" patternUnits="userSpaceOnUse">
          <circle cx="2" cy="2" r="1.6" fill="#fffdf8" opacity="0.13" />
        </pattern>
        <linearGradient id="hero-board" x1="0" y1="0" x2="1" y2="1">
          <stop offset="0" stopColor="#1aa3a8" />
          <stop offset="1" stopColor="#0c6a6f" />
        </linearGradient>
        <linearGradient id="hero-usb" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0" stopColor="#f4f1e8" />
          <stop offset="1" stopColor="#a9ada8" />
        </linearGradient>
        <radialGradient id="hero-led-glow">
          <stop offset="0" stopColor="#ffd88a" stopOpacity="0.95" />
          <stop offset="0.45" stopColor="#ff8a3d" stopOpacity="0.55" />
          <stop offset="1" stopColor="#ff6b35" stopOpacity="0" />
        </radialGradient>
        <filter id="hero-shadow" x="-30%" y="-30%" width="160%" height="170%">
          <feDropShadow dx="0" dy="18" stdDeviation="16" floodColor="#071c1e" floodOpacity="0.45" />
        </filter>
      </defs>

      <circle cx="388" cy="112" r="150" fill="#ff6b35" opacity="0.17" />
      <circle cx="108" cy="314" r="112" fill="#1d9a8a" opacity="0.22" />
      <rect x="24" y="24" width="472" height="352" rx="44" fill="url(#hero-dots)" />

      {/* Pistes du buzzer et de la LED */}
      <path d="M408 100 C 470 130, 494 190, 440 236 S 492 306, 446 330" fill="none" stroke="#ffb38f" strokeWidth="4" strokeLinecap="round" opacity="0.85" />
      <path d="M382 284 C 372 310, 392 324, 414 334" fill="none" stroke="#8fdcd3" strokeWidth="4" strokeLinecap="round" opacity="0.9" />

      {/* Carte Arduino */}
      <g transform="rotate(-5 260 198)" filter="url(#hero-shadow)">
        <rect x="94" y="92" width="330" height="196" rx="22" fill="url(#hero-board)" />
        <rect x="94" y="92" width="330" height="196" rx="22" fill="none" stroke="#5fd0cf" strokeOpacity="0.35" strokeWidth="1.5" />

        {/* Connecteur USB */}
        <rect x="52" y="122" width="68" height="66" rx="7" fill="url(#hero-usb)" />
        <rect x="66" y="134" width="30" height="16" rx="2" fill="#69706c" opacity="0.55" />
        <rect x="66" y="158" width="30" height="16" rx="2" fill="#69706c" opacity="0.55" />
        <path d="M56 128v54" stroke="#fff" strokeOpacity="0.55" strokeWidth="3" strokeLinecap="round" />

        {/* Barrettes de broches */}
        <rect x="164" y="103" width="220" height="17" rx="4" fill="#14201d" />
        <rect x="164" y="260" width="220" height="17" rx="4" fill="#14201d" />
        {Array.from({ length: 10 }).map((_, i) => (
          <g key={i}>
            <rect x={177 + i * 20} y="107" width="8" height="9" rx="1.5" fill="#e7c66a" />
            <rect x={177 + i * 20} y="264" width="8" height="9" rx="1.5" fill="#e7c66a" />
          </g>
        ))}
        <text x="166" y="134" fill="#d6f3f1" fontSize="8" fontFamily="JetBrains Mono Variable, JetBrains Mono, monospace" opacity="0.8">
          DIGITAL 13 … 4
        </text>
        <text x="166" y="292" fill="#d6f3f1" fontSize="8" fontFamily="JetBrains Mono Variable, JetBrains Mono, monospace" opacity="0.8">
          ANALOG A0 … A5
        </text>

        {/* Puce principale */}
        <g>
          {Array.from({ length: 7 }).map((_, i) => (
            <g key={i}>
              <rect x="230" y={158 + i * 9} width="8" height="14" rx="1.5" fill="#d6d7cf" />
              <rect x="322" y={158 + i * 9} width="8" height="14" rx="1.5" fill="#d6d7cf" />
            </g>
          ))}
          <rect x="236" y="150" width="88" height="78" rx="8" fill="#172220" />
          <circle cx="247" cy="163" r="3" fill="#ff9a6b" />
          <text x="280" y="186" textAnchor="middle" fill="#f6f0e6" fontSize="10" fontWeight="700" fontFamily="JetBrains Mono Variable, JetBrains Mono, monospace">
            ATMEGA
          </text>
          <text x="280" y="202" textAnchor="middle" fill="#b9c4be" fontSize="10" fontFamily="JetBrains Mono Variable, JetBrains Mono, monospace">
            328P
          </text>
        </g>

        {/* Bouton reset et composants */}
        <rect x="128" y="156" width="26" height="26" rx="5" fill="#d9d6ca" />
        <circle cx="141" cy="169" r="7" fill="#a9a598" />
        <circle cx="141" cy="169" r="3" fill="#ff6b35" />
        <rect x="128" y="216" width="30" height="16" rx="4" fill="#172220" />
        <rect x="354" y="208" width="42" height="26" rx="6" fill="#14201d" />
        <circle cx="364" cy="221" r="3" fill="#ff6b35" />
        <circle cx="375" cy="221" r="3" fill="#ffb38f" />
        <circle cx="386" cy="221" r="3" fill="#8fdcd3" />

        {/* LED intégrée */}
        <circle cx="398" cy="156" r="30" fill="url(#hero-led-glow)" className="hero-led-halo" />
        <rect x="386" y="146" width="24" height="20" rx="5" fill="#ff8a3d" />
        <rect x="392" y="137" width="12" height="12" rx="3" fill="#ffe0b5" opacity="0.9" />
        <text x="372" y="134" fill="#e8fbf9" fontSize="9" fontWeight="700" fontFamily="JetBrains Mono Variable, JetBrains Mono, monospace">
          L · 13
        </text>

        {/* Logo et trous de fixation */}
        <text x="360" y="272" fill="#e8fbf9" fontSize="15" fontWeight="800" fontFamily="Bricolage Grotesque Variable, Bricolage Grotesque, sans-serif" letterSpacing="0.08em">
          UNO
        </text>
        <circle cx="110" cy="108" r="5" fill="#0b5155" />
        <circle cx="408" cy="108" r="5" fill="#0b5155" />
        <circle cx="110" cy="272" r="5" fill="#0b5155" />
        <circle cx="408" cy="272" r="5" fill="#0b5155" />
      </g>

      {/* Breadboard et LED externe */}
      <g filter="url(#hero-shadow)">
        <rect x="336" y="300" width="160" height="82" rx="14" fill="#fff9ee" />
        <rect x="336" y="300" width="160" height="82" rx="14" fill="none" stroke="#e2d6c2" strokeWidth="1.5" />
        <g fill="#d8cbb7">
          {Array.from({ length: 8 }).map((_, row) =>
            Array.from({ length: 5 }).map((_, col) => (
              <circle key={`${row}-${col}`} cx={367 + col * 14} cy={318 + row * 8} r="2" />
            ))
          )}
        </g>
        <rect x="424" y="318" width="56" height="46" rx="8" fill="#ff6b35" />
        <text x="452" y="346" textAnchor="middle" fill="#18231f" fontSize="11" fontWeight="800" fontFamily="Bricolage Grotesque Variable, Bricolage Grotesque, sans-serif">
          LED
        </text>
        <circle cx="430" cy="326" r="18" fill="url(#hero-led-glow)" className="hero-led-halo" />
      </g>

      {/* Étiquette de code flottante */}
      <g filter="url(#hero-shadow)">
        <rect x="22" y="42" width="278" height="60" rx="18" fill="#0f1815" />
        <circle cx="44" cy="72" r="5" fill="#ff6b35" />
        <circle cx="60" cy="72" r="5" fill="#f4b942" />
        <circle cx="76" cy="72" r="5" fill="#1d9a8a" />
        <text x="96" y="77" fill="#ffe4d6" fontSize="13.5" fontFamily="JetBrains Mono Variable, JetBrains Mono, monospace">
          digitalWrite(13, HIGH);
        </text>
      </g>

      <g filter="url(#hero-shadow)">
        <rect x="370" y="26" width="128" height="42" rx="21" fill="#fff9ee" />
        <circle cx="393" cy="47" r="11" fill="#1d9a8a" />
        <path d="M388 47.5l3.5 3.5 6-7" fill="none" stroke="#fff" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round" />
        <text x="412" y="52" fill="#18231f" fontSize="14" fontWeight="700" fontFamily="DM Sans Variable, DM Sans, sans-serif">
          En direct
        </text>
      </g>

      <g filter="url(#hero-shadow)">
        <rect x="26" y="326" width="160" height="46" rx="16" fill="#ff6b35" />
        <text x="44" y="355" fill="#18231f" fontSize="15" fontWeight="800" fontFamily="Bricolage Grotesque Variable, Bricolage Grotesque, sans-serif">
          LED allumée !
        </text>
      </g>
    </svg>
  );
}

export function Dashboard() {
  const { progress, completedCount } = useApp();
  const nextLesson = getNextIncomplete(progress.completed);
  const nextModule = getModuleForLesson(nextLesson.slug);
  const nextPreset = getPreset(nextLesson.preset);
  const percent = Math.round((completedCount / lessons.length) * 100);
  const allDone = completedCount === lessons.length;

  return (
    <div className="page dashboard">
      <section className="hero">
        <div className="hero-copy">
          <span className="hero-eyebrow">
            <span className="hero-dot" aria-hidden="true" />
            Parcours débutant · {lessons.length} leçons
          </span>
          <h1>
            L’Arduino s’apprend <span className="hero-accent">en le faisant.</span>
          </h1>
          <p className="hero-lead">
            Écris ton code, lance le simulateur et regarde ta LED s’allumer en direct. Pas de carte à acheter, pas de compte à créer, pas de connexion à chercher.
          </p>
          <div className="hero-actions">
            <Link to={`/lecon/${nextLesson.slug}`} className="btn btn-primary btn-lg">
              {allDone ? 'Revoir les leçons' : completedCount === 0 ? 'Commencer le parcours' : 'Continuer le parcours'}
              <ArrowRight size={18} aria-hidden="true" />
            </Link>
            <Link to="/atelier" className="btn btn-dark-ghost btn-lg">
              <Code2 size={18} aria-hidden="true" />
              Ouvrir l’atelier
            </Link>
          </div>
          <div className="hero-meta">
            <span>
              <CheckCircle2 size={16} aria-hidden="true" /> {completedCount}/{lessons.length} leçons
            </span>
            <span>
              <Clock size={16} aria-hidden="true" /> ≈ {totalDuration()} min
            </span>
            <span>
              <WifiOff size={16} aria-hidden="true" /> 100 % hors ligne
            </span>
          </div>
        </div>
        <div className="hero-art">
          <HeroIllustration />
        </div>
      </section>

      <section className="continue-grid" aria-label="Reprendre le parcours">
        <article className="card next-card">
          <div className="next-topline">
            <span className={`pill accent-bg-${nextModule.accent}`}>Module {String(nextModule.number).padStart(2, '0')}</span>
            <span className="muted-small">{nextModule.title}</span>
          </div>
          {allDone ? (
            <>
              <h2 className="next-title">
                <Sparkles size={24} aria-hidden="true" /> Parcours terminé, bravo !
              </h2>
              <p className="next-summary">
                Tu as validé les {lessons.length} leçons. Revois une leçon quand tu veux, ou ouvre l’atelier pour tester tes propres idées.
              </p>
              <div className="next-actions">
                <Link to="/atelier" className="btn btn-dark">
                  <Play size={17} aria-hidden="true" /> Bricoler dans l’atelier
                </Link>
                <Link to="/progres" className="text-link">
                  Voir mes progrès <ChevronRight size={16} aria-hidden="true" />
                </Link>
              </div>
            </>
          ) : (
            <>
              <div className="next-main">
                <div className="next-number" aria-hidden="true">
                  {String(nextLesson.number).padStart(2, '0')}
                </div>
                <div>
                  <p className="next-kicker">{completedCount === 0 ? 'On commence ici' : 'Ta prochaine étape'}</p>
                  <h2 className="next-title">{nextLesson.title}</h2>
                  <p className="next-summary">{nextLesson.summary}</p>
                  <div className="meta-row">
                    <span>
                      <Clock size={15} aria-hidden="true" /> {nextLesson.duration} min
                    </span>
                    <span>
                      <Code2 size={15} aria-hidden="true" /> {nextPreset.label}
                    </span>
                  </div>
                </div>
              </div>
              <div className="next-actions">
                <Link to={`/lecon/${nextLesson.slug}`} className="btn btn-dark">
                  {completedCount === 0 ? 'Ouvrir la leçon' : 'Reprendre'} <ArrowRight size={17} aria-hidden="true" />
                </Link>
                <Link to="/parcours" className="text-link">
                  Voir tout le parcours <ChevronRight size={16} aria-hidden="true" />
                </Link>
              </div>
            </>
          )}
        </article>

        <article className="card progress-card">
          <div className="progress-card-head">
            <div>
              <p className="card-kicker">Ta progression</p>
              <h2>{completedCount === 0 ? 'C’est le début' : allDone ? 'Objectif atteint' : 'Tu avances bien'}</h2>
            </div>
            <Sparkles size={20} aria-hidden="true" />
          </div>
          <div className="progress-card-body">
            <ProgressRing value={percent} size={118} stroke={10}>
              <strong>{percent}%</strong>
              <span>terminé</span>
            </ProgressRing>
            <div className="progress-card-text">
              <p>
                <strong>{completedCount}</strong> leçon{completedCount > 1 ? 's' : ''} sur {lessons.length}
              </p>
              <p className="muted-small">
                {allDone
                  ? 'Toutes les bases sont acquises. Place à tes propres montages.'
                  : `Encore ${lessons.length - completedCount} leçon${lessons.length - completedCount > 1 ? 's' : ''} pour boucler le parcours.`}
              </p>
              <Link to="/progres" className="text-link">
                Mes progrès <ChevronRight size={15} aria-hidden="true" />
              </Link>
            </div>
          </div>
        </article>
      </section>

      <section className="path-preview" aria-labelledby="path-preview-title">
        <div className="section-head">
          <div>
            <p className="eyebrow">Le parcours</p>
            <h2 id="path-preview-title">Quatre modules, douze étapes</h2>
          </div>
          <Link to="/parcours" className="text-link">
            Tout voir <ChevronRight size={16} aria-hidden="true" />
          </Link>
        </div>
        <div className="module-grid">
          {modules.map((mod) => {
            const moduleLessons = mod.lessonSlugs.map((slug) => getLesson(slug)!).filter(Boolean);
            const done = moduleLessons.filter((lesson) => progress.completed.includes(lesson.slug)).length;
            const modPercent = Math.round((done / moduleLessons.length) * 100);
            return (
              <article className={`card module-preview accent-${mod.accent}`} key={mod.id}>
                <div className="module-preview-head">
                  <span className="module-num">{String(mod.number).padStart(2, '0')}</span>
                  <span className="module-tag">{done}/{moduleLessons.length} terminées</span>
                </div>
                <h3>{mod.title}</h3>
                <p className="module-desc">{mod.description}</p>
                <div className="mini-progress" aria-hidden="true">
                  <span style={{ width: `${modPercent}%` }} />
                </div>
                <ul className="module-lesson-mini">
                  {moduleLessons.map((lesson) => {
                    const isDone = progress.completed.includes(lesson.slug);
                    return (
                      <li key={lesson.slug}>
                        <Link to={`/lecon/${lesson.slug}`} className={`mini-lesson${isDone ? ' is-done' : ''}`}>
                          <span className="mini-status" aria-hidden="true">
                            {isDone ? <Check size={12} strokeWidth={3} /> : lesson.number}
                          </span>
                          <span>{lesson.title}</span>
                        </Link>
                      </li>
                    );
                  })}
                </ul>
              </article>
            );
          })}
        </div>
      </section>

      <section className="atelier-cta">
        <div>
          <p className="eyebrow eyebrow-light">Atelier libre</p>
          <h2>Une idée ? Teste-la tout de suite.</h2>
          <p>L’éditeur et le simulateur sont toujours ouverts. Charge un montage, modifie le code et appuie sur Exécuter.</p>
        </div>
        <Link to="/atelier" className="btn btn-primary btn-lg">
          <Code2 size={18} aria-hidden="true" /> Ouvrir l’atelier
        </Link>
      </section>
    </div>
  );
}
