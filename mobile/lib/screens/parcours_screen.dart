import 'package:material_ui/material_ui.dart';

import '../data/curriculum.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/logo.dart';

class ParcoursScreen extends StatelessWidget {
  const ParcoursScreen({super.key, required this.state, required this.onOpenLesson});

  final AppState state;
  final void Function(String slug) onOpenLesson;

  @override
  Widget build(BuildContext context) {
    final curriculum = state.curriculum;
    final completed = state.completed;
    final completedCount = state.completedCount;
    final nextLesson = state.nextLesson;
    final percent = state.percent;
    final allDone = completedCount == curriculum.lessons.length;
    final remaining = curriculum.lessons.length - completedCount;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  BricodeLogo(compact: true, onTap: () => state.goToTab(0)),
                  const Spacer(),
                  PillTag(label: '$percent % du parcours', background: AppColors.orangeSoft, foreground: AppColors.orangeInk),
                ],
              ),
              const SizedBox(height: 20),
              const EyebrowText('Ton parcours', color: AppColors.orangeInk),
              const SizedBox(height: 8),
              Text('Les bases de l’Arduino, pas à pas', style: kDisplay.copyWith(fontSize: 30)),
              const SizedBox(height: 10),
              Text(
                'Chaque leçon tient en quelques minutes : une idée, un montage, un code à essayer, puis un petit quiz pour vérifier que c’est acquis.',
                style: kBody.copyWith(fontSize: 15.5),
              ),
              const SizedBox(height: 18),
              PaperCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: PillTag(
                            label: allDone ? 'Parcours terminé' : 'Prochaine étape · Leçon ${nextLesson.number}',
                            background: AppColors.tealSoft,
                            foreground: AppColors.tealInk,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text('$percent % du parcours', style: kBody.copyWith(fontSize: 12.5, color: AppColors.muted)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    MiniProgressBar(value: percent / 100, height: 9),
                    const SizedBox(height: 12),
                    Text(
                      allDone
                          ? 'Toutes les leçons sont validées. Tu peux revoir n’importe quelle étape ou aller bricoler dans l’atelier.'
                          : 'Encore $remaining leçon${remaining > 1 ? 's' : ''} pour terminer. On enchaîne avec « ${nextLesson.title} ».',
                      style: kBody.copyWith(fontSize: 14, color: AppColors.muted),
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: () => onOpenLesson(nextLesson.slug),
                      icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                      iconAlignment: IconAlignment.end,
                      label: Text(completedCount == 0 ? 'Commencer' : allDone ? 'Revoir' : 'Continuer'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              for (final module in curriculum.modules) ...[
                _ModuleSection(
                  module: module,
                  curriculum: curriculum,
                  lessons: module.lessonSlugs.map(curriculum.lesson).whereType<Lesson>().toList(),
                  completed: completed,
                  nextSlug: allDone ? null : nextLesson.slug,
                  onOpenLesson: onOpenLesson,
                ),
                const SizedBox(height: 14),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ModuleSection extends StatelessWidget {
  const _ModuleSection({
    required this.module,
    required this.curriculum,
    required this.lessons,
    required this.completed,
    required this.nextSlug,
    required this.onOpenLesson,
  });

  final Module module;
  final Curriculum curriculum;
  final List<Lesson> lessons;
  final Set<String> completed;
  final String? nextSlug;
  final void Function(String slug) onOpenLesson;

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accent(module.accent);
    final accentSoft = AppColors.accentSoft(module.accent);
    final accentInk = AppColors.accentInk(module.accent);
    final done = lessons.where((lesson) => completed.contains(lesson.slug)).length;

    return PaperCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: accentSoft, borderRadius: BorderRadius.circular(13)),
                child: Text(module.number.toString().padLeft(2, '0'), style: kDisplay.copyWith(fontSize: 19, color: accentInk)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Module ${module.number}', style: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 12, color: AppColors.muted)),
                    const SizedBox(height: 2),
                    Text(module.title, style: kDisplay.copyWith(fontSize: 20)),
                    const SizedBox(height: 4),
                    Text(module.description, style: kBody.copyWith(fontSize: 13.5, color: AppColors.muted)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: '$done', style: kDisplay.copyWith(fontSize: 19, color: accentInk)),
                        TextSpan(text: '/${lessons.length}', style: kBody.copyWith(fontSize: 13, color: AppColors.muted)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 5),
                  SizedBox(
                    width: 58,
                    child: MiniProgressBar(value: lessons.isEmpty ? 0 : done / lessons.length, color: accent, height: 6),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(),
          for (final lesson in lessons)
            _LessonRow(
              lesson: lesson,
              presetLabel: curriculum.preset(lesson.preset).label,
              accent: accent,
              accentSoft: accentSoft,
              accentInk: accentInk,
              isDone: completed.contains(lesson.slug),
              isNext: lesson.slug == nextSlug,
              onTap: () => onOpenLesson(lesson.slug),
            ),
        ],
      ),
    );
  }
}

class _LessonRow extends StatelessWidget {
  const _LessonRow({
    required this.lesson,
    required this.presetLabel,
    required this.accent,
    required this.accentSoft,
    required this.accentInk,
    required this.isDone,
    required this.isNext,
    required this.onTap,
  });

  final Lesson lesson;
  final String presetLabel;
  final Color accent;
  final Color accentSoft;
  final Color accentInk;
  final bool isDone;
  final bool isNext;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDone ? accent : isNext ? accentSoft : AppColors.paper2,
                border: isNext ? Border.all(color: accent, width: 1.5) : null,
              ),
              child: isDone
                  ? const Icon(Icons.check_rounded, size: 19, color: Colors.white)
                  : Text(
                      lesson.number.toString().padLeft(2, '0'),
                      style: TextStyle(fontFamily: 'JetBrainsMono', fontWeight: FontWeight.w700, fontSize: 12.5, color: isNext ? accentInk : AppColors.inkSoft),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(lesson.title, style: kDisplay.copyWith(fontSize: 16.5, fontWeight: FontWeight.w700)),
                      if (isDone) PillTag(label: 'Terminée', background: accentSoft, foreground: accentInk),
                      if (isNext) const PillTag(label: 'Prochaine étape', background: AppColors.orangeSoft, foreground: AppColors.orangeInk),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(lesson.summary, style: kBody.copyWith(fontSize: 13.5, color: AppColors.muted)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 12,
                    runSpacing: 3,
                    children: [
                      _SmallMeta(icon: Icons.schedule_rounded, text: '${lesson.duration} min'),
                      _SmallMeta(icon: Icons.code_rounded, text: presetLabel),
                    ],
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Icon(Icons.chevron_right_rounded, size: 22, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _SmallMeta extends StatelessWidget {
  const _SmallMeta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppColors.muted),
        const SizedBox(width: 4),
        Text(text, style: kBody.copyWith(fontSize: 12.5, color: AppColors.muted)),
      ],
    );
  }
}
