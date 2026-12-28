import { useEffect, useState } from 'react';
import { Link, useNavigate, useParams } from 'react-router-dom';
import {
  AlertTriangle,
  ArrowLeft,
  ArrowRight,
  Check,
  CheckCircle2,
  Clock,
  Code2,
  Lightbulb,
  Play,
  RotateCcw,
  Sparkles,
  Target,
  X
} from 'lucide-react';
import { CodeBlock } from '../components/CodeBlock';
import { RichText } from '../components/RichText';
import {
  getAdjacentLessons,
  getLesson,
  getModuleForLesson,
  getPreset,
  lessons
} from '../data/curriculum';
import type { LessonBlock } from '../types';
import { useApp } from '../state/AppContext';

const COMPONENT_NAMES: Record<string, string> = {
  led: 'LED',
  button: 'Bouton poussoir',
  potentiometer: 'Potentiomètre',
  light: 'Photorésistance',
  buzzer: 'Buzzer',
  servo: 'Servomoteur',
  lcd: 'Écran LCD 16×2'
};

function BlockView({ block }: { block: LessonBlock }) {
  switch (block.type) {
    case 'p':
      return (
        <p className="lesson-p">
          <RichText text={block.text} />
        </p>
      );
    case 'h':
      return <h2 className="lesson-h">{block.text}</h2>;
    case 'list':
      return (
        <ul className="lesson-list">
          {block.items.map((item, index) => (
            <li key={index}>
              <RichText text={item} />
            </li>
          ))}
        </ul>
      );
    case 'steps':
      return (
        <ol className="lesson-steps">
          {block.items.map((item, index) => (
            <li key={index}>
              <span className="step-num" aria-hidden="true">
                {index + 1}
              </span>
              <span>
                <RichText text={item} />
              </span>
            </li>
          ))}
        </ol>
      );
    case 'tip': {
      const Icon = block.tone === 'astuce' ? Lightbulb : block.tone === 'attention' ? AlertTriangle : Target;
      return (
        <aside className={`lesson-tip tip-${block.tone}`}>
          <span className="tip-icon" aria-hidden="true">
            <Icon size={19} />
          </span>
          <div>
            <strong>{block.title}</strong>
            <p>
              <RichText text={block.text} />
            </p>
          </div>
        </aside>
      );
    }
    case 'syntax':
      return (
        <div className="syntax-card">
          <p className="syntax-title">{block.title}</p>
          <CodeBlock code={block.code} filename="syntaxe.ino" />
          {block.caption && <p className="syntax-caption">{block.caption}</p>}
        </div>
      );
    default:
      return null;
  }
}

export function Lecon() {
  const { slug } = useParams<{ slug: string }>();
  const navigate = useNavigate();
  const { progress, completeLesson, visitLesson, openWorkshop } = useApp();
  const lesson = getLesson(slug);
  const quizLength = lesson?.quiz.length ?? 0;

  const [answers, setAnswers] = useState<Array<number | null>>(() => Array(quizLength).fill(null));
  const [submitted, setSubmitted] = useState(false);
  const [score, setScore] = useState(0);
  const [showHint, setShowHint] = useState(false);

  const lessonSlug = lesson?.slug;

  useEffect(() => {
    if (!lessonSlug) return;
    visitLesson(lessonSlug);
  }, [lessonSlug, visitLesson]);

  useEffect(() => {
    setAnswers(Array(quizLength).fill(null));
    setSubmitted(false);
    setScore(0);
    setShowHint(false);
  }, [lessonSlug, quizLength]);

  if (!lesson) {
    return (
      <div className="page not-found">
        <div className="card not-found-card">
          <span className="not-found-code">404</span>
          <h1>Cette leçon n’existe pas.</h1>
          <p>Elle a peut-être changé de nom. Le parcours complet t’attend juste à côté.</p>
          <Link to="/parcours" className="btn btn-primary">
            <ArrowLeft size={17} aria-hidden="true" /> Retour au parcours
          </Link>
        </div>
      </div>
    );
  }

  const mod = getModuleForLesson(lesson.slug);
  const preset = getPreset(lesson.preset);
  const { previous, next } = getAdjacentLessons(lesson.slug);
  const isDone = progress.completed.includes(lesson.slug);
  const bestScore = progress.quizScores[lesson.slug];
  const allAnswered = answers.every((answer) => answer !== null);
  const passed = submitted && score === quizLength;

  const goToWorkshop = (source: 'solution' | 'starter') => {
    openWorkshop({
      presetId: lesson.preset,
      code: source === 'solution' ? lesson.solutionCode : lesson.starterCode,
      source,
      lessonSlug: lesson.slug
    });
    navigate('/atelier');
  };

  const selectAnswer = (questionIndex: number, optionIndex: number) => {
    if (submitted) return;
    setAnswers((current) => current.map((value, index) => (index === questionIndex ? optionIndex : value)));
  };

  const submitQuiz = () => {
    if (!allAnswered || submitted) return;
    const correct = answers.reduce<number>((total, answer, index) => total + (answer === lesson.quiz[index].answer ? 1 : 0), 0);
    setScore(correct);
    setSubmitted(true);
    if (correct === quizLength && correct > 0) {
      completeLesson(lesson.slug, (correct / quizLength) * 100);
    }
  };

  const retryQuiz = () => {
    setAnswers(Array(quizLength).fill(null));
    setSubmitted(false);
    setScore(0);
  };

  return (
    <div className="page lecon">
      <div className="lesson-topline">
        <Link to="/parcours" className="back-link">
          <ArrowLeft size={16} aria-hidden="true" /> Parcours
        </Link>
        <span className={`pill accent-bg-${mod.accent}`}>
          Module {mod.number} · {mod.title}
        </span>
      </div>

      <header className="card lesson-hero">
        <div className="lesson-hero-num" aria-hidden="true">
          {String(lesson.number).padStart(2, '0')}
        </div>
        <div className="lesson-hero-copy">
          <p className="eyebrow">
            Leçon {lesson.number} sur {lessons.length}
          </p>
          <h1>{lesson.title}</h1>
          <p className="lesson-hero-summary">{lesson.summary}</p>
          <div className="meta-row">
            <span>
              <Clock size={15} aria-hidden="true" /> {lesson.duration} min
            </span>
            <span>
              <Code2 size={15} aria-hidden="true" /> {preset.label}
            </span>
            <span>
              <Target size={15} aria-hidden="true" /> Niveau débutant
            </span>
          </div>
        </div>
        {isDone && (
          <span className="done-ribbon">
            <CheckCircle2 size={17} aria-hidden="true" /> Leçon validée
          </span>
        )}
      </header>

      <div className="lesson-layout">
        <div className="lesson-main">
          <article className="lesson-content">
            {lesson.blocks.map((block, index) => (
              <BlockView block={block} key={index} />
            ))}
          </article>

          <section className="lesson-example" aria-labelledby="example-title">
            <div className="lesson-section-head">
              <div>
                <p className="eyebrow">Le code à essayer</p>
                <h2 id="example-title">Ton programme complet</h2>
              </div>
              <button type="button" className="btn btn-primary" onClick={() => goToWorkshop('solution')}>
                <Play size={16} fill="currentColor" aria-hidden="true" /> Tester ce code
              </button>
            </div>
            <CodeBlock
              code={lesson.solutionCode}
              filename={`lecon-${String(lesson.number).padStart(2, '0')}.ino`}
              footer={
                <div className="codeblock-cta">
                  <span>Aucune installation : le code s’ouvre directement dans l’atelier avec le bon montage.</span>
                  <button type="button" className="btn btn-primary btn-sm" onClick={() => goToWorkshop('solution')}>
                    Ouvrir dans l’atelier <ArrowRight size={15} aria-hidden="true" />
                  </button>
                </div>
              }
            />
          </section>

          <section className="challenge-card" aria-labelledby="challenge-title">
            <div className="challenge-icon" aria-hidden="true">
              <Sparkles size={22} />
            </div>
            <div className="challenge-body">
              <p className="eyebrow eyebrow-warm">À toi de jouer</p>
              <h2 id="challenge-title">{lesson.challenge.title}</h2>
              <p>{lesson.challenge.brief}</p>
              {showHint && (
                <div className="challenge-hint" role="note">
                  <Lightbulb size={17} aria-hidden="true" />
                  <span>{lesson.challenge.hint}</span>
                </div>
              )}
              <div className="challenge-actions">
                <button type="button" className="btn btn-dark" onClick={() => goToWorkshop('starter')}>
                  Relever le défi <ArrowRight size={16} aria-hidden="true" />
                </button>
                <button type="button" className="text-link text-link-dark" onClick={() => setShowHint((value) => !value)}>
                  <Lightbulb size={15} aria-hidden="true" /> {showHint ? 'Masquer l’indice' : 'Voir un indice'}
                </button>
              </div>
            </div>
          </section>

          <section className="card quiz-card" aria-labelledby="quiz-title">
            <div className="quiz-head">
              <div>
                <p className="eyebrow">Vérifie tes acquis</p>
                <h2 id="quiz-title">Le petit quiz</h2>
                <p className="quiz-intro">
                  {quizLength} question{quizLength > 1 ? 's' : ''} pour valider la leçon. Tu peux recommencer autant de fois que tu veux.
                </p>
              </div>
              {isDone && (
                <span className="status-pill status-done">
                  <Check size={13} strokeWidth={3} aria-hidden="true" /> Validée{bestScore !== undefined ? ` · ${bestScore}%` : ''}
                </span>
              )}
            </div>

            <ol className="quiz-list">
              {lesson.quiz.map((question, questionIndex) => {
                const selected = answers[questionIndex];
                const isCorrect = submitted && selected === question.answer;
                return (
                  <li className="quiz-question" key={questionIndex}>
                    <p className="quiz-question-text">
                      <span className="quiz-index">{questionIndex + 1}</span>
                      <span>{question.question}</span>
                    </p>
                    <div className="quiz-options" role="radiogroup" aria-label={`Question ${questionIndex + 1}`}>
                      {question.options.map((option, optionIndex) => {
                        const isSelected = selected === optionIndex;
                        const showCorrect = submitted && optionIndex === question.answer;
                        const showWrong = submitted && isSelected && optionIndex !== question.answer;
                        const classes = [
                          'quiz-option',
                          isSelected ? 'is-selected' : '',
                          showCorrect ? 'is-correct' : '',
                          showWrong ? 'is-wrong' : ''
                        ]
                          .filter(Boolean)
                          .join(' ');
                        return (
                          <button
                            type="button"
                            key={optionIndex}
                            role="radio"
                            aria-checked={isSelected}
                            className={classes}
                            disabled={submitted}
                            onClick={() => selectAnswer(questionIndex, optionIndex)}
                          >
                            <span className="quiz-letter" aria-hidden="true">
                              {showCorrect ? (
                                <Check size={14} strokeWidth={3} />
                              ) : showWrong ? (
                                <X size={14} strokeWidth={3} />
                              ) : (
                                String.fromCharCode(65 + optionIndex)
                              )}
                            </span>
                            <span>{option}</span>
                          </button>
                        );
                      })}
                    </div>
                    {submitted && (
                      <div className={`quiz-feedback${isCorrect ? ' is-correct' : ' is-wrong'}`} role="note">
                        {isCorrect ? <CheckCircle2 size={18} aria-hidden="true" /> : <AlertTriangle size={18} aria-hidden="true" />}
                        <p>
                          <strong>{isCorrect ? 'Bien vu !' : 'Pas tout à fait.'}</strong> {question.explanation}
                        </p>
                      </div>
                    )}
                  </li>
                );
              })}
            </ol>

            {!submitted ? (
              <div className="quiz-submit-row">
                <button type="button" className="btn btn-primary btn-lg" onClick={submitQuiz} disabled={!allAnswered}>
                  Valider mes réponses <ArrowRight size={17} aria-hidden="true" />
                </button>
                {!allAnswered && <span className="muted-small">Réponds à toutes les questions pour valider.</span>}
              </div>
            ) : passed ? (
              <div className="quiz-result is-pass" role="status">
                <span className="quiz-result-icon" aria-hidden="true">
                  <Sparkles size={24} />
                </span>
                <div>
                  <h3>{score}/{quizLength} bonnes réponses : leçon validée !</h3>
                  <p>Tu peux enchaîner avec la suite, ou refaire le quiz pour consolider.</p>
                  <div className="quiz-result-actions">
                    {next ? (
                      <Link to={`/lecon/${next.slug}`} className="btn btn-primary">
                        Leçon suivante : {next.title} <ArrowRight size={16} aria-hidden="true" />
                      </Link>
                    ) : (
                      <Link to="/parcours" className="btn btn-primary">
                        Retour au parcours <ArrowRight size={16} aria-hidden="true" />
                      </Link>
                    )}
                    <button type="button" className="text-link text-link-dark" onClick={retryQuiz}>
                      <RotateCcw size={15} aria-hidden="true" /> Refaire le quiz
                    </button>
                  </div>
                </div>
              </div>
            ) : (
              <div className="quiz-result is-fail" role="status">
                <span className="quiz-result-icon" aria-hidden="true">
                  <AlertTriangle size={24} />
                </span>
                <div>
                  <h3>{score}/{quizLength} bonnes réponses</h3>
                  <p>Il faut toutes les bonnes réponses pour valider. Relis les explications ci-dessus, puis retente ta chance.</p>
                  <div className="quiz-result-actions">
                    <button type="button" className="btn btn-dark" onClick={retryQuiz}>
                      <RotateCcw size={16} aria-hidden="true" /> Réessayer
                    </button>
                    <a href="#quiz-title" className="text-link text-link-dark" onClick={(event) => { event.preventDefault(); window.scrollTo({ top: 0, behavior: 'smooth' }); }}>
                      Relire la leçon
                    </a>
                  </div>
                </div>
              </div>
            )}
          </section>

          <nav className="lesson-pager" aria-label="Autres leçons">
            {previous ? (
              <Link to={`/lecon/${previous.slug}`} className="card pager-card pager-prev">
                <span className="pager-dir">
                  <ArrowLeft size={15} aria-hidden="true" /> Leçon précédente
                </span>
                <strong>{previous.title}</strong>
              </Link>
            ) : (
              <span className="pager-spacer" />
            )}
            {next ? (
              <Link to={`/lecon/${next.slug}`} className="card pager-card pager-next">
                <span className="pager-dir">
                  Leçon suivante <ArrowRight size={15} aria-hidden="true" />
                </span>
                <strong>{next.title}</strong>
              </Link>
            ) : (
              <Link to="/parcours" className="card pager-card pager-next">
                <span className="pager-dir">
                  Fin du parcours <ArrowRight size={15} aria-hidden="true" />
                </span>
                <strong>Retour au parcours</strong>
              </Link>
            )}
          </nav>
        </div>

        <aside className="lesson-aside">
          <div className="card aside-card">
            <p className="card-kicker">Objectifs</p>
            <h2>À la fin de cette leçon</h2>
            <ul className="objective-list">
              {lesson.objectives.map((objective, index) => (
                <li key={index}>
                  <span className="objective-check" aria-hidden="true">
                    <Check size={13} strokeWidth={3} />
                  </span>
                  <span>{objective}</span>
                </li>
              ))}
            </ul>
          </div>

          <div className={`card aside-card montage-card accent-${mod.accent}`}>
            <p className="card-kicker">Ton montage</p>
            <h2>{preset.label}</h2>
            <p className="montage-desc">{preset.description}</p>
            <div className="part-chips">
              {preset.components.length === 0 ? (
                <span className="part-chip">LED intégrée · broche 13</span>
              ) : (
                preset.components.map((component) => (
                  <span className="part-chip" key={component.id}>
                    {COMPONENT_NAMES[component.type] ?? component.label}
                    {component.type !== 'lcd' && component.type !== 'servo' ? ` · ${String(component.pin)}` : ''}
                  </span>
                ))
              )}
            </div>
            <button type="button" className="btn btn-dark btn-block" onClick={() => goToWorkshop('solution')}>
              <Code2 size={17} aria-hidden="true" /> Ouvrir l’atelier
            </button>
            <p className="aside-note">Le code de la leçon et le bon montage seront chargés automatiquement.</p>
          </div>
        </aside>
      </div>
    </div>
  );
}
