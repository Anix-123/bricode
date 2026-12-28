import 'package:material_ui/material_ui.dart';

import '../data/curriculum.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/logo.dart';
import '../widgets/progress_ring.dart';

class _Badge {
  const _Badge(this.title, this.description, this.need, this.icon);
  final String title;
  final String description;
  final int need;
  final IconData icon;
}

const List<_Badge> _badges = [
  _Badge('Première étincelle', 'Valider sa première leçon.', 1, Icons.auto_awesome_rounded),
  _Badge('Câblage maîtrisé', 'Valider 4 leçons.', 4, Icons.memory_rounded),
  _Badge('As des signaux', 'Valider 8 leçons.', 8, Icons.speed_rounded),
  _Badge('Artisan Arduino', 'Valider les 12 leçons.', 12, Icons.emoji_events_rounded),
];

class ProgresScreen extends StatelessWidget {
  const ProgresScreen({super.key, required this.state, required this.onOpenLesson});

  final AppState state;
  final void Function(String slug) onOpenLesson;

  @override
  Widget build(BuildContext context) {
    final curriculum = state.curriculum;
    final lessons = curriculum.lessons;
    final completed = state.completed;
    final completedCount = state.completedCount;
    final total = lessons.length;
    final percent = state.percent;
    final scored = lessons.where((lesson) => completed.contains(lesson.slug) && state.quizScore(lesson.slug) != null).toList();
    final average = scored.isEmpty
        ? null
        : (scored.fold<int>(0, (sum, lesson) => sum + (state.quizScore(lesson.slug) ?? 0)) / scored.length).round();
    final unlocked = _badges.where((badge) => completedCount >= badge.need).length;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 940),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  BricodeLogo(compact: true, onTap: () => state.goToTab(0)),
                  const Spacer(),
                  PillTag(label: '$completedCount/$total validées', background: AppColors.tealSoft, foreground: AppColors.tealInk),
                ],
              ),
              const SizedBox(height: 20),
              const EyebrowText('Tes progrès', color: AppColors.orangeInk),
              const SizedBox(height: 8),
              Text('Le chemin parcouru', style: kDisplay.copyWith(fontSize: 30)),
              const SizedBox(height: 10),
              Text(
                'Tout est enregistré sur cet appareil, même sans connexion. Reviens quand tu veux, ta progression t’attend.',
                style: kBody.copyWith(fontSize: 15.5),
              ),
              const SizedBox(height: 18),
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 760;
                  final main = PaperCard(
                    child: Row(
                      children: [
                        ProgressRing(
                          value: percent.toDouble(),
                          size: 118,
                          stroke: 10,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('$percent%', style: kDisplay.copyWith(fontSize: 25)),
                              Text('du parcours', style: kBody.copyWith(fontSize: 10.5, color: AppColors.muted, height: 1.1)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const EyebrowText('Leçons terminées', color: AppColors.muted),
                              const SizedBox(height: 4),
                              Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(text: '$completedCount', style: kDisplay.copyWith(fontSize: 30)),
                                    TextSpan(text: ' / $total', style: kDisplay.copyWith(fontSize: 20, color: AppColors.muted)),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                completedCount == 0
                                    ? 'Lance-toi : la première leçon prend moins de 10 minutes.'
                                    : completedCount == total
                                        ? 'Parcours complet. Bravo pour la régularité !'
                                        : 'Chaque leçon validée t’apprend une nouvelle brique.',
                                style: kBody.copyWith(fontSize: 13.5, color: AppColors.muted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                  final scoreCard = _StatCard(
                    icon: Icons.speed_rounded,
                    iconBg: AppColors.tealSoft,
                    iconColor: AppColors.tealInk,
                    kicker: 'Score moyen aux quiz',
                    value: average == null ? '—' : '$average%',
                    note: scored.isEmpty ? 'Aucun quiz validé pour le moment.' : 'Sur ${scored.length} quiz validé${scored.length > 1 ? 's' : ''}.',
                  );
                  final badgeCard = _StatCard(
                    icon: Icons.emoji_events_rounded,
                    iconBg: AppColors.orangeSoft,
                    iconColor: AppColors.orangeInk,
                    kicker: 'Badges débloqués',
                    value: '$unlocked / ${_badges.length}',
                    note: unlocked == _badges.length ? 'Collection complète !' : 'Continue ton parcours pour tous les obtenir.',
                  );
                  if (wide) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        main,
                        const SizedBox(height: 14),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: scoreCard),
                            const SizedBox(width: 14),
                            Expanded(child: badgeCard),
                          ],
                        ),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      main,
                      const SizedBox(height: 14),
                      scoreCard,
                      const SizedBox(height: 14),
                      badgeCard,
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
              const _SectionTitle(eyebrow: 'Par module', title: 'Où tu en es'),
              const SizedBox(height: 12),
              PaperCard(
                child: Column(
                  children: [
                    for (var i = 0; i < curriculum.modules.length; i++) ...[
                      _BreakdownRow(
                        module: curriculum.modules[i],
                        lessons: curriculum.modules[i].lessonSlugs.map(curriculum.lesson).whereType<Lesson>().toList(),
                        completed: completed,
                      ),
                      if (i < curriculum.modules.length - 1) const SizedBox(height: 14),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const _SectionTitle(eyebrow: 'Récompenses', title: 'Tes badges'),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final two = constraints.maxWidth >= 560;
                  final gap = 12.0;
                  final width = two ? (constraints.maxWidth - gap) / 2 : constraints.maxWidth;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final badge in _badges)
                        SizedBox(
                          width: width,
                          child: _BadgeCard(badge: badge, completedCount: completedCount),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
              _SectionTitle(
                eyebrow: 'Détail',
                title: 'Tes quiz',
                trailing: Text('$completedCount/$total validés', style: kBody.copyWith(fontSize: 12.5, color: AppColors.muted)),
              ),
              const SizedBox(height: 12),
              PaperCard(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Column(
                  children: [
                    for (var i = 0; i < lessons.length; i++) ...[
                      _HistoryRow(
                        lesson: lessons[i],
                        done: completed.contains(lessons[i].slug),
                        score: state.quizScore(lessons[i].slug),
                        onTap: () => onOpenLesson(lessons[i].slug),
                      ),
                      if (i < lessons.length - 1) const Divider(indent: 12, endIndent: 12),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Center(
                child: TextButton.icon(
                  onPressed: () => _confirmReset(context),
                  style: TextButton.styleFrom(foregroundColor: AppColors.muted),
                  icon: const Icon(Icons.restart_alt_rounded, size: 17),
                  label: const Text('Réinitialiser ma progression'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmReset(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Réinitialiser ta progression ?'),
        content: const Text('Effacer toute ta progression, tes scores et tes badges ? Cette action est définitive.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            style: TextButton.styleFrom(foregroundColor: AppColors.inkSoft),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger, foregroundColor: Colors.white),
            child: const Text('Oui, tout effacer'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await state.resetProgress();
    }
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.kicker,
    required this.value,
    required this.note,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String kicker;
  final String value;
  final String note;

  @override
  Widget build(BuildContext context) {
    return PaperCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(height: 12),
          EyebrowText(kicker, color: AppColors.muted),
          const SizedBox(height: 4),
          Text(value, style: kDisplay.copyWith(fontSize: 26)),
          const SizedBox(height: 4),
          Text(note, style: kBody.copyWith(fontSize: 13, color: AppColors.muted)),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.eyebrow, required this.title, this.trailing});

  final String eyebrow;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              EyebrowText(eyebrow, color: AppColors.orangeInk),
              const SizedBox(height: 5),
              Text(title, style: kDisplay.copyWith(fontSize: 23)),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({required this.module, required this.lessons, required this.completed});

  final Module module;
  final List<Lesson> lessons;
  final Set<String> completed;

  @override
  Widget build(BuildContext context) {
    final done = lessons.where((lesson) => completed.contains(lesson.slug)).length;
    final percent = lessons.isEmpty ? 0 : ((done / lessons.length) * 100).round();
    final accent = AppColors.accent(module.accent);
    final accentSoft = AppColors.accentSoft(module.accent);
    final accentInk = AppColors.accentInk(module.accent);
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: accentSoft, borderRadius: BorderRadius.circular(11)),
          child: Text(module.number.toString().padLeft(2, '0'), style: kDisplay.copyWith(fontSize: 15, color: accentInk)),
        ),
        const SizedBox(width: 11),
        Expanded(
          flex: 5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(module.title, style: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.ink)),
              const SizedBox(height: 2),
              Text('$done/${lessons.length} leçons', style: kBody.copyWith(fontSize: 12.5, color: AppColors.muted)),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 4,
          child: Row(
            children: [
              Expanded(child: MiniProgressBar(value: percent / 100, color: accent)),
              const SizedBox(width: 8),
              SizedBox(
                width: 38,
                child: Text('$percent%', textAlign: TextAlign.right, style: kMono.copyWith(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.inkSoft)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BadgeCard extends StatelessWidget {
  const _BadgeCard({required this.badge, required this.completedCount});

  final _Badge badge;
  final int completedCount;

  @override
  Widget build(BuildContext context) {
    final unlocked = completedCount >= badge.need;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: unlocked ? AppColors.card : AppColors.paper,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: unlocked ? AppColors.orange : AppColors.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: unlocked ? AppColors.orangeSoft : AppColors.paper2,
              shape: BoxShape.circle,
            ),
            child: Icon(unlocked ? badge.icon : Icons.lock_outline_rounded, size: 22, color: unlocked ? AppColors.orangeInk : AppColors.muted),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  badge.title,
                  style: TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 14, color: unlocked ? AppColors.ink : AppColors.inkSoft),
                ),
                const SizedBox(height: 3),
                Text(badge.description, style: kBody.copyWith(fontSize: 12.5, color: AppColors.muted)),
                const SizedBox(height: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(unlocked ? Icons.check_circle_rounded : Icons.lock_outline_rounded, size: 13, color: unlocked ? AppColors.tealInk : AppColors.muted),
                    const SizedBox(width: 4),
                    Text(
                      unlocked ? 'Débloqué' : '${completedCount < badge.need ? completedCount : badge.need}/${badge.need} leçons',
                      style: TextStyle(
                        fontFamily: 'DMSans',
                        fontWeight: FontWeight.w700,
                        fontSize: 11.5,
                        color: unlocked ? AppColors.tealInk : AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.lesson, required this.done, required this.score, required this.onTap});

  final Lesson lesson;
  final bool done;
  final int? score;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, color: done ? AppColors.teal : AppColors.paper2),
              child: done
                  ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                  : Text('${lesson.number}', style: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 11.5, color: AppColors.inkSoft)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                lesson.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'DMSans',
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                  color: done ? AppColors.ink : AppColors.muted,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              done ? '${score ?? 100}%' : 'À valider',
              style: TextStyle(
                fontFamily: 'JetBrainsMono',
                fontWeight: FontWeight.w600,
                fontSize: 11.5,
                color: done ? AppColors.tealInk : AppColors.muted,
              ),
            ),
            const SizedBox(width: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(done ? 'Revoir' : 'Ouvrir', style: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 12.5, color: AppColors.orangeInk)),
                const Icon(Icons.arrow_forward_rounded, size: 13, color: AppColors.orangeInk),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
