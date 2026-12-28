import 'package:material_ui/material_ui.dart';

import '../data/curriculum.dart';
import '../engine/pins.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/rich_text.dart';

const Map<String, String> _componentNames = {
  'led': 'LED',
  'button': 'Bouton poussoir',
  'potentiometer': 'Potentiomètre',
  'light': 'Photorésistance',
  'buzzer': 'Buzzer',
  'servo': 'Servomoteur',
  'lcd': 'Écran LCD 16×2',
};

class LessonScreen extends StatefulWidget {
  const LessonScreen({super.key, required this.state, required this.slug});

  final AppState state;
  final String slug;

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  final ScrollController _scroll = ScrollController();
  late int _quizLength;
  late List<int?> _answers;
  bool _submitted = false;
  int _score = 0;
  bool _showHint = false;

  AppState get state => widget.state;
  Lesson? get _lesson => state.curriculum.lesson(widget.slug);

  @override
  void initState() {
    super.initState();
    _quizLength = _lesson?.quiz.length ?? 0;
    _answers = List<int?>.filled(_quizLength, null);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) state.visitLesson(widget.slug);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _openWorkshop(String source) {
    final lesson = _lesson;
    if (lesson == null) return;
    state.openWorkshop(WorkshopRequest(
      presetId: lesson.preset,
      code: source == 'solution' ? lesson.solutionCode : lesson.starterCode,
      source: source,
      lessonSlug: lesson.slug,
    ));
    state.goToTab(2);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _openLesson(String slug) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => LessonScreen(state: state, slug: slug)),
    );
  }

  void _selectAnswer(int questionIndex, int optionIndex) {
    if (_submitted) return;
    setState(() => _answers[questionIndex] = optionIndex);
  }

  void _submitQuiz() {
    final lesson = _lesson;
    if (lesson == null || _submitted || _answers.any((answer) => answer == null)) return;
    var correct = 0;
    for (var i = 0; i < lesson.quiz.length; i++) {
      if (_answers[i] == lesson.quiz[i].answer) correct += 1;
    }
    setState(() {
      _score = correct;
      _submitted = true;
    });
    if (correct == lesson.quiz.length && correct > 0) {
      state.completeLesson(lesson.slug, 100);
    }
  }

  void _retryQuiz() {
    setState(() {
      _answers = List<int?>.filled(_quizLength, null);
      _submitted = false;
      _score = 0;
    });
  }

  void _relire() {
    _scroll.animateTo(0, duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final curriculum = state.curriculum;
    final lesson = _lesson;
    if (lesson == null) {
      return Scaffold(
        backgroundColor: AppColors.paper,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('404', style: kMono.copyWith(fontSize: 16, color: AppColors.orangeInk)),
                  const SizedBox(height: 8),
                  Text('Cette leçon n’existe pas.', style: kDisplay.copyWith(fontSize: 25), textAlign: TextAlign.center),
                  const SizedBox(height: 10),
                  Text(
                    'Elle a peut-être changé de nom. Le parcours complet t’attend juste à côté.',
                    style: kBody,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back_rounded, size: 17),
                    label: const Text('Retour au parcours'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final module = curriculum.moduleFor(lesson.slug);
    final preset = curriculum.preset(lesson.preset);
    final accent = AppColors.accent(module.accent);
    final accentSoft = AppColors.accentSoft(module.accent);
    final accentInk = AppColors.accentInk(module.accent);
    final isDone = state.isCompleted(lesson.slug);
    final bestScore = state.quizScore(lesson.slug);
    final previous = curriculum.previousLessonBefore(lesson.slug);
    final next = curriculum.nextLessonAfter(lesson.slug);
    final pad = lesson.number.toString().padLeft(2, '0');
    final allAnswered = _answers.every((answer) => answer != null);
    final passed = _submitted && _score == _quizLength;

    return Scaffold(
      backgroundColor: AppColors.paper,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 36),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      TextButton.icon(
                        onPressed: () => Navigator.of(context).pop(),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.inkSoft,
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                        ),
                        icon: const Icon(Icons.arrow_back_rounded, size: 18),
                        label: const Text('Parcours'),
                      ),
                      const Spacer(),
                      Flexible(
                        child: PillTag(
                          label: 'Module ${module.number} · ${module.title}',
                          background: accentSoft,
                          foreground: accentInk,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  PaperCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 62,
                              height: 62,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(color: accentSoft, borderRadius: BorderRadius.circular(17)),
                              child: Text(pad, style: kDisplay.copyWith(fontSize: 26, color: accentInk)),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  EyebrowText('Leçon ${lesson.number} sur ${curriculum.lessons.length}', color: AppColors.orangeInk),
                                  const SizedBox(height: 5),
                                  Text(lesson.title, style: kDisplay.copyWith(fontSize: 26)),
                                  const SizedBox(height: 8),
                                  Text(lesson.summary, style: kBody.copyWith(fontSize: 14.5, color: AppColors.muted)),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 14,
                          runSpacing: 6,
                          children: [
                            _MetaItem(icon: Icons.schedule_rounded, text: '${lesson.duration} min'),
                            _MetaItem(icon: Icons.code_rounded, text: preset.label),
                            const _MetaItem(icon: Icons.track_changes_rounded, text: 'Niveau débutant'),
                          ],
                        ),
                        if (isDone) ...[
                          const SizedBox(height: 12),
                          const PillTag(
                            label: 'Leçon validée',
                            icon: Icons.check_circle_rounded,
                            background: AppColors.tealSoft,
                            foreground: AppColors.tealInk,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  PaperCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const EyebrowText('Objectifs', color: AppColors.muted),
                        const SizedBox(height: 4),
                        Text('À la fin de cette leçon', style: kDisplay.copyWith(fontSize: 21)),
                        const SizedBox(height: 12),
                        for (final objective in lesson.objectives)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 9),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 22,
                                  height: 22,
                                  margin: const EdgeInsets.only(top: 1),
                                  decoration: const BoxDecoration(color: AppColors.tealSoft, shape: BoxShape.circle),
                                  child: const Icon(Icons.check_rounded, size: 14, color: AppColors.tealInk),
                                ),
                                const SizedBox(width: 10),
                                Expanded(child: Text(objective, style: kBody.copyWith(fontSize: 14, color: AppColors.inkSoft))),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  PaperCard(
                    borderColor: accent.withValues(alpha: 0.45),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const EyebrowText('Ton montage', color: AppColors.muted),
                        const SizedBox(height: 4),
                        Text(preset.label, style: kDisplay.copyWith(fontSize: 21)),
                        const SizedBox(height: 6),
                        Text(preset.description, style: kBody.copyWith(fontSize: 14, color: AppColors.muted)),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            if (preset.components.isEmpty)
                              const PillTag(label: 'LED intégrée · broche 13', background: AppColors.paper2, foreground: AppColors.inkSoft)
                            else
                              for (final component in preset.components)
                                PillTag(
                                  label:
                                      '${_componentNames[component.type] ?? component.label}${component.type == 'lcd' || component.type == 'servo' ? '' : ' · ${pinLabel(component.pin)}'}',
                                  background: AppColors.paper2,
                                  foreground: AppColors.inkSoft,
                                ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: () => _openWorkshop('solution'),
                            style: FilledButton.styleFrom(backgroundColor: AppColors.ink, foregroundColor: AppColors.paper),
                            icon: const Icon(Icons.code_rounded, size: 18),
                            label: const Text('Ouvrir l’atelier'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Le code de la leçon et le bon montage seront chargés automatiquement.',
                          style: kBody.copyWith(fontSize: 12, color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  for (final block in lesson.blocks)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _BlockView(block: block, accentSoft: accentSoft, accentInk: accentInk),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const EyebrowText('Le code à essayer', color: AppColors.orangeInk),
                            const SizedBox(height: 5),
                            Text('Ton programme complet', style: kDisplay.copyWith(fontSize: 23)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: () => _openWorkshop('solution'),
                        icon: const Icon(Icons.play_arrow_rounded, size: 18),
                        label: const Text('Tester ce code'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  CodeBlock(
                    code: lesson.solutionCode,
                    filename: 'lecon-$pad.ino',
                    maxHeight: 380,
                    footer: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Aucune installation : le code s’ouvre directement dans l’atelier avec le bon montage.',
                          style: TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w500, fontSize: 12.5, height: 1.4, color: Color(0xFFB9C7C0)),
                        ),
                        const SizedBox(height: 10),
                        FilledButton.icon(
                          onPressed: () => _openWorkshop('solution'),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                            textStyle: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 13.5),
                          ),
                          icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                          iconAlignment: IconAlignment.end,
                          label: const Text('Ouvrir dans l’atelier'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF0E4),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(0xFFFFC9AE)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: const BoxDecoration(color: AppColors.orange, shape: BoxShape.circle),
                              child: const Icon(Icons.auto_awesome_rounded, size: 22, color: AppColors.ink),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const EyebrowText('À toi de jouer', color: AppColors.orangeInk),
                                  const SizedBox(height: 4),
                                  Text(lesson.challenge.title, style: kDisplay.copyWith(fontSize: 21)),
                                  const SizedBox(height: 6),
                                  Text(lesson.challenge.brief, style: kBody.copyWith(fontSize: 14.5, color: AppColors.inkSoft)),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (_showHint) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.card,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: const Color(0xFFFFC9AE)),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.lightbulb_outline_rounded, size: 18, color: AppColors.orangeInk),
                                const SizedBox(width: 8),
                                Expanded(child: Text(lesson.challenge.hint, style: kBody.copyWith(fontSize: 13.5, color: AppColors.inkSoft))),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            FilledButton.icon(
                              onPressed: () => _openWorkshop('starter'),
                              style: FilledButton.styleFrom(backgroundColor: AppColors.ink, foregroundColor: AppColors.paper),
                              icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                              iconAlignment: IconAlignment.end,
                              label: const Text('Relever le défi'),
                            ),
                            TextButton.icon(
                              onPressed: () => setState(() => _showHint = !_showHint),
                              style: TextButton.styleFrom(foregroundColor: AppColors.orangeInk),
                              icon: const Icon(Icons.lightbulb_outline_rounded, size: 17),
                              label: Text(_showHint ? 'Masquer l’indice' : 'Voir un indice'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  PaperCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const EyebrowText('Vérifie tes acquis', color: AppColors.orangeInk),
                                  const SizedBox(height: 5),
                                  Text('Le petit quiz', style: kDisplay.copyWith(fontSize: 23)),
                                  const SizedBox(height: 6),
                                  Text(
                                    '$_quizLength question${_quizLength > 1 ? 's' : ''} pour valider la leçon. Tu peux recommencer autant de fois que tu veux.',
                                    style: kBody.copyWith(fontSize: 13.5, color: AppColors.muted),
                                  ),
                                ],
                              ),
                            ),
                            if (isDone) ...[
                              const SizedBox(width: 8),
                              PillTag(
                                label: 'Validée${bestScore != null ? ' · $bestScore%' : ''}',
                                icon: Icons.check_rounded,
                                background: AppColors.tealSoft,
                                foreground: AppColors.tealInk,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 16),
                        for (var qi = 0; qi < lesson.quiz.length; qi++)
                          Padding(
                            padding: EdgeInsets.only(top: qi == 0 ? 0 : 18),
                            child: _buildQuestion(lesson.quiz[qi], qi),
                          ),
                        const SizedBox(height: 6),
                        if (!_submitted) ...[
                          FilledButton.icon(
                            onPressed: allAnswered ? _submitQuiz : null,
                            icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                            iconAlignment: IconAlignment.end,
                            label: const Text('Valider mes réponses'),
                          ),
                          if (!allAnswered)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text('Réponds à toutes les questions pour valider.', style: kBody.copyWith(fontSize: 12.5, color: AppColors.muted)),
                            ),
                        ] else if (passed) ...[
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.tealSoft,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: AppColors.teal.withValues(alpha: 0.4)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(Icons.auto_awesome_rounded, size: 24, color: AppColors.tealInk),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('$_score/$_quizLength bonnes réponses : leçon validée !', style: kDisplay.copyWith(fontSize: 20)),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Tu peux enchaîner avec la suite, ou refaire le quiz pour consolider.',
                                            style: kBody.copyWith(fontSize: 13.5, color: AppColors.inkSoft),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                if (next != null) ...[
                                  const SizedBox(height: 10),
                                  Text('La suite : ${next.title}', style: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 13.5, color: AppColors.tealInk)),
                                ],
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    if (next != null)
                                      FilledButton.icon(
                                        onPressed: () => _openLesson(next.slug),
                                        icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                                        iconAlignment: IconAlignment.end,
                                        label: const Text('Leçon suivante'),
                                      )
                                    else
                                      FilledButton.icon(
                                        onPressed: () => Navigator.of(context).pop(),
                                        icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                                        iconAlignment: IconAlignment.end,
                                        label: const Text('Retour au parcours'),
                                      ),
                                    TextButton.icon(
                                      onPressed: _retryQuiz,
                                      style: TextButton.styleFrom(foregroundColor: AppColors.inkSoft),
                                      icon: const Icon(Icons.restart_alt_rounded, size: 17),
                                      label: const Text('Refaire le quiz'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ] else ...[
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFBE3E1),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: AppColors.danger.withValues(alpha: 0.35)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(Icons.warning_amber_rounded, size: 24, color: AppColors.danger),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('$_score/$_quizLength bonnes réponses', style: kDisplay.copyWith(fontSize: 20)),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Il faut toutes les bonnes réponses pour valider. Relis les explications ci-dessus, puis retente ta chance.',
                                            style: kBody.copyWith(fontSize: 13.5, color: AppColors.inkSoft),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    FilledButton.icon(
                                      onPressed: _retryQuiz,
                                      style: FilledButton.styleFrom(backgroundColor: AppColors.ink, foregroundColor: AppColors.paper),
                                      icon: const Icon(Icons.restart_alt_rounded, size: 17),
                                      label: const Text('Réessayer'),
                                    ),
                                    TextButton(
                                      onPressed: _relire,
                                      style: TextButton.styleFrom(foregroundColor: AppColors.inkSoft),
                                      child: const Text('Relire la leçon'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      if (previous != null)
                        Expanded(
                          child: _PagerCard(
                            icon: Icons.arrow_back_rounded,
                            label: 'Leçon précédente',
                            title: previous.title,
                            onTap: () => _openLesson(previous.slug),
                          ),
                        )
                      else
                        const Spacer(),
                      const SizedBox(width: 10),
                      Expanded(
                        child: next != null
                            ? _PagerCard(
                                icon: Icons.arrow_forward_rounded,
                                iconAfter: true,
                                label: 'Leçon suivante',
                                title: next.title,
                                onTap: () => _openLesson(next.slug),
                              )
                            : _PagerCard(
                                icon: Icons.arrow_forward_rounded,
                                iconAfter: true,
                                label: 'Fin du parcours',
                                title: 'Retour au parcours',
                                onTap: () => Navigator.of(context).pop(),
                              ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQuestion(QuizQuestion question, int questionIndex) {
    final selected = _answers[questionIndex];
    final isCorrect = _submitted && selected == question.answer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: AppColors.paper2, shape: BoxShape.circle),
              child: Text('${questionIndex + 1}', style: const TextStyle(fontFamily: 'JetBrainsMono', fontWeight: FontWeight.w700, fontSize: 12, color: AppColors.inkSoft)),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  question.question,
                  style: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 14.5, height: 1.35, color: AppColors.ink),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (var oi = 0; oi < question.options.length; oi++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _OptionTile(
              text: question.options[oi],
              letter: String.fromCharCode(65 + oi),
              selected: selected == oi,
              correct: _submitted && oi == question.answer,
              wrong: _submitted && selected == oi && oi != question.answer,
              onTap: () => _selectAnswer(questionIndex, oi),
            ),
          ),
        if (_submitted)
          Container(
            margin: const EdgeInsets.only(top: 2),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isCorrect ? AppColors.tealSoft : const Color(0xFFFBE3E1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(isCorrect ? Icons.check_circle_rounded : Icons.warning_amber_rounded, size: 18, color: isCorrect ? AppColors.tealInk : AppColors.danger),
                const SizedBox(width: 8),
                Expanded(
                  child: richText(
                    '**${isCorrect ? 'Bien vu !' : 'Pas tout à fait.'}** ${question.explanation}',
                    kBody.copyWith(fontSize: 13.5, color: AppColors.inkSoft, height: 1.45),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _MetaItem extends StatelessWidget {
  const _MetaItem({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: AppColors.tealInk),
        const SizedBox(width: 5),
        Text(text, style: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w500, fontSize: 13, color: AppColors.inkSoft)),
      ],
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.text,
    required this.letter,
    required this.selected,
    required this.correct,
    required this.wrong,
    required this.onTap,
  });

  final String text;
  final String letter;
  final bool selected;
  final bool correct;
  final bool wrong;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color background;
    final Color border;
    final Color letterBg;
    final Color letterFg;
    if (correct) {
      background = AppColors.tealSoft;
      border = AppColors.teal;
      letterBg = AppColors.teal;
      letterFg = Colors.white;
    } else if (wrong) {
      background = const Color(0xFFFBE3E1);
      border = AppColors.danger;
      letterBg = AppColors.danger;
      letterFg = Colors.white;
    } else if (selected) {
      background = AppColors.orangeSoft;
      border = AppColors.orange;
      letterBg = AppColors.orange;
      letterFg = AppColors.ink;
    } else {
      background = AppColors.paper;
      border = AppColors.line;
      letterBg = AppColors.paper2;
      letterFg = AppColors.inkSoft;
    }

    return Material(
      color: background,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: border, width: selected || correct || wrong ? 1.5 : 1)),
          child: Row(
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: letterBg, shape: BoxShape.circle),
                child: correct
                    ? Icon(Icons.check_rounded, size: 16, color: letterFg)
                    : wrong
                        ? Icon(Icons.close_rounded, size: 16, color: letterFg)
                        : Text(letter, style: TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 12.5, color: letterFg)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    fontFamily: 'DMSans',
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 14,
                    color: AppColors.ink,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PagerCard extends StatelessWidget {
  const _PagerCard({
    required this.icon,
    required this.label,
    required this.title,
    required this.onTap,
    this.iconAfter = false,
  });

  final IconData icon;
  final String label;
  final String title;
  final VoidCallback onTap;
  final bool iconAfter;

  @override
  Widget build(BuildContext context) {
    final iconWidget = Icon(icon, size: 15, color: AppColors.muted);
    return PaperCard(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!iconAfter) iconWidget,
              if (!iconAfter) const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 12, color: AppColors.muted),
                ),
              ),
              if (iconAfter) const SizedBox(width: 5),
              if (iconAfter) iconWidget,
            ],
          ),
          const SizedBox(height: 5),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 13.5, height: 1.3, color: AppColors.ink),
          ),
        ],
      ),
    );
  }
}

class _BlockView extends StatelessWidget {
  const _BlockView({required this.block, required this.accentSoft, required this.accentInk});

  final LessonBlock block;
  final Color accentSoft;
  final Color accentInk;

  @override
  Widget build(BuildContext context) {
    switch (block.type) {
      case 'p':
        return richText(block.text ?? '', kBody.copyWith(fontSize: 15.5, height: 1.65, color: AppColors.inkSoft));
      case 'h':
        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(block.text ?? '', style: kDisplay.copyWith(fontSize: 21)),
        );
      case 'list':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final item in block.items)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      margin: const EdgeInsets.only(top: 9),
                      decoration: const BoxDecoration(color: AppColors.orange, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: richText(item, kBody.copyWith(fontSize: 15, height: 1.6, color: AppColors.inkSoft))),
                  ],
                ),
              ),
          ],
        );
      case 'steps':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < block.items.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: accentSoft, shape: BoxShape.circle),
                      child: Text('${i + 1}', style: TextStyle(fontFamily: 'JetBrainsMono', fontWeight: FontWeight.w700, fontSize: 12, color: accentInk)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: richText(block.items[i], kBody.copyWith(fontSize: 15, height: 1.6, color: AppColors.inkSoft))),
                  ],
                ),
              ),
          ],
        );
      case 'tip':
        Color bg;
        Color fg;
        IconData icon;
        switch (block.tone) {
          case 'astuce':
            bg = const Color(0xFFFDEFD0);
            fg = const Color(0xFF7A560B);
            icon = Icons.lightbulb_outline_rounded;
            break;
          case 'attention':
            bg = AppColors.orangeSoft;
            fg = AppColors.orangeInk;
            icon = Icons.warning_amber_rounded;
            break;
          default:
            bg = accentSoft;
            fg = accentInk;
            icon = Icons.flag_outlined;
        }
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(18)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(color: AppColors.card.withValues(alpha: 0.75), shape: BoxShape.circle),
                child: Icon(icon, size: 19, color: fg),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(block.title ?? '', style: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.ink)),
                    const SizedBox(height: 3),
                    richText(block.text ?? '', kBody.copyWith(fontSize: 13.5, color: AppColors.inkSoft, height: 1.55)),
                  ],
                ),
              ),
            ],
          ),
        );
      case 'syntax':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(block.title ?? '', style: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.ink)),
            const SizedBox(height: 8),
            CodeBlock(code: block.code ?? '', filename: 'syntaxe.ino', maxHeight: 260),
            if (block.caption != null && block.caption!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(block.caption!, style: kBody.copyWith(fontSize: 13, fontStyle: FontStyle.italic, color: AppColors.muted)),
              ),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }
}
