import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/curriculum.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/arduino_board.dart';
import '../widgets/logo.dart';
import '../widgets/progress_ring.dart';
import '../widgets/rich_text.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.state,
    required this.onOpenLesson,
    required this.onOpenAtelier,
  });

  final AppState state;
  final void Function(String slug) onOpenLesson;
  final VoidCallback onOpenAtelier;

  @override
  Widget build(BuildContext context) {
    final curriculum = state.curriculum;
    final lessons = curriculum.lessons;
    final completedCount = state.completedCount;
    final nextLesson = state.nextLesson;
    final nextModule = curriculum.moduleFor(nextLesson.slug);
    final nextPreset = curriculum.preset(nextLesson.preset);
    final percent = state.percent.toDouble();
    final allDone = completedCount == lessons.length;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  BricodeLogo(compact: true, onTap: () => state.goToTab(0)),
                  const Spacer(),
                  const PillTag(label: '100 % hors ligne', icon: Icons.wifi_off_rounded, background: AppColors.tealSoft, foreground: AppColors.tealInk),
                ],
              ),
              const SizedBox(height: 20),
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 820;
                  final copy = _HeroCopy(
                    state: state,
                    nextLesson: nextLesson,
                    allDone: allDone,
                    onOpenLesson: onOpenLesson,
                    onOpenAtelier: onOpenAtelier,
                  );
                  const art = _HeroArt();
                  if (wide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(flex: 11, child: copy),
                        const SizedBox(width: 28),
                        const Expanded(flex: 9, child: art),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [copy, const SizedBox(height: 18), art],
                  );
                },
              ),
              const SizedBox(height: 24),
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 780;
                  final nextCard = _NextLessonCard(
                    state: state,
                    nextLesson: nextLesson,
                    nextModule: nextModule,
                    nextPreset: nextPreset,
                    allDone: allDone,
                    onOpenLesson: onOpenLesson,
                  );
                  final progressCard = _ProgressCard(state: state, percent: percent, allDone: allDone);
                  if (wide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 6, child: nextCard),
                        const SizedBox(width: 14),
                        Expanded(flex: 5, child: progressCard),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [nextCard, const SizedBox(height: 14), progressCard],
                  );
                },
              ),
              const SizedBox(height: 28),
              SectionTitle(
                eyebrow: 'Le parcours',
                title: 'Quatre modules, douze étapes',
                trailing: TextButton(
                  onPressed: () => state.goToTab(1),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [Text('Tout voir'), SizedBox(width: 2), Icon(Icons.chevron_right_rounded, size: 18)],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 780;
                  final gap = 14.0;
                  final width = wide ? (constraints.maxWidth - gap) / 2 : constraints.maxWidth;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final module in curriculum.modules)
                        SizedBox(
                          width: width,
                          child: _ModulePreviewCard(
                            module: module,
                            lessons: module.lessonSlugs.map(curriculum.lesson).whereType<Lesson>().toList(),
                            completed: state.completed,
                            onOpenLesson: onOpenLesson,
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 22),
              _AtelierCta(onOpenAtelier: onOpenAtelier),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroCopy extends StatelessWidget {
  const _HeroCopy({
    required this.state,
    required this.nextLesson,
    required this.allDone,
    required this.onOpenLesson,
    required this.onOpenAtelier,
  });

  final AppState state;
  final Lesson nextLesson;
  final bool allDone;
  final void Function(String slug) onOpenLesson;
  final VoidCallback onOpenAtelier;

  @override
  Widget build(BuildContext context) {
    final curriculum = state.curriculum;
    final completedCount = state.completedCount;
    final ctaLabel = allDone
        ? 'Revoir les leçons'
        : completedCount == 0
            ? 'Commencer le parcours'
            : 'Continuer le parcours';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(color: AppColors.orange, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'Parcours débutant · ${curriculum.lessons.length} leçons',
                style: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 12.5, letterSpacing: 0.4, color: AppColors.inkSoft),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text.rich(
          TextSpan(
            style: kDisplay.copyWith(fontSize: 40),
            children: const [
              TextSpan(text: 'L’Arduino s’apprend '),
              TextSpan(text: 'en le faisant.', style: TextStyle(color: AppColors.orangeStrong)),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Écris ton code, lance le simulateur et regarde ta LED s’allumer en direct. Pas de carte à acheter, pas de compte à créer, pas de connexion à chercher.',
          style: kBody.copyWith(fontSize: 16, color: AppColors.inkSoft),
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              onPressed: () => onOpenLesson(nextLesson.slug),
              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
              iconAlignment: IconAlignment.end,
              label: Text(ctaLabel),
            ),
            OutlinedButton.icon(
              onPressed: onOpenAtelier,
              icon: const Icon(Icons.code_rounded, size: 18),
              label: const Text('Ouvrir l’atelier'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            _Meta(icon: Icons.check_circle_outline_rounded, text: '$completedCount/${curriculum.lessons.length} leçons'),
            _Meta(icon: Icons.schedule_rounded, text: '≈ ${curriculum.totalDuration} min'),
            const _Meta(icon: Icons.wifi_off_rounded, text: '100 % hors ligne'),
          ],
        ),
      ],
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: AppColors.tealInk),
        const SizedBox(width: 5),
        Text(text, style: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w500, fontSize: 13, color: AppColors.inkSoft)),
      ],
    );
  }
}

class _DotPatternPainter extends CustomPainter {
  const _DotPatternPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0x1FFFFFFF);
    for (var y = 12.0; y < size.height; y += 22) {
      for (var x = 12.0; x < size.width; x += 22) {
        canvas.drawCircle(Offset(x, y), 1.6, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _HeroArt extends StatelessWidget {
  const _HeroArt();

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 520 / 400,
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: 520,
          height: 400,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(34),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF173B36), Color(0xFF0E211E)],
                      ),
                    ),
                  ),
                ),
                const Positioned.fill(child: CustomPaint(painter: _DotPatternPainter())),
                Positioned(
                  right: -30,
                  top: -40,
                  child: Container(
                    width: 230,
                    height: 230,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.orange.withValues(alpha: 0.18)),
                  ),
                ),
                Positioned(
                  left: -40,
                  bottom: -60,
                  child: Container(
                    width: 200,
                    height: 200,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.teal.withValues(alpha: 0.28)),
                  ),
                ),
                Positioned(
                  left: 54,
                  top: 142,
                  width: 390,
                  child: Transform.rotate(
                    angle: -5 * math.pi / 180,
                    child: const BoardIllustration(led13: 255, powered: true),
                  ),
                ),
                Positioned(
                  left: 26,
                  top: 30,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F1815),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 16, offset: Offset(0, 8))],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _dot(AppColors.orange),
                        const SizedBox(width: 7),
                        _dot(AppColors.yellow),
                        const SizedBox(width: 7),
                        _dot(AppColors.teal),
                        const SizedBox(width: 14),
                        Text(
                          'digitalWrite(13, HIGH);',
                          style: kMono.copyWith(fontSize: 14, color: const Color(0xFFFFE4D6), fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  right: 24,
                  top: 24,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(8, 8, 15, 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF9EE),
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: const [BoxShadow(color: Color(0x44000000), blurRadius: 14, offset: Offset(0, 6))],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 23,
                          height: 23,
                          decoration: const BoxDecoration(color: AppColors.teal, shape: BoxShape.circle),
                          child: const Icon(Icons.check_rounded, size: 16, color: Colors.white),
                        ),
                        const SizedBox(width: 8),
                        const Text('En direct', style: TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.ink)),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 26,
                  bottom: 30,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    decoration: BoxDecoration(
                      color: AppColors.orange,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 14, offset: Offset(0, 6))],
                    ),
                    child: Text('LED allumée !', style: kDisplay.copyWith(fontSize: 17, fontWeight: FontWeight.w800)),
                  ),
                ),
                Positioned(
                  right: 28,
                  bottom: 28,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(color: const Color(0xFF0E211E).withValues(alpha: 0.85), borderRadius: BorderRadius.circular(12)),
                    child: Text('Arduino UNO · simulé', style: kMono.copyWith(fontSize: 11, color: const Color(0xFFB9F1EE))),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Widget _dot(Color color) => Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle));
}

class _NextLessonCard extends StatelessWidget {
  const _NextLessonCard({
    required this.state,
    required this.nextLesson,
    required this.nextModule,
    required this.nextPreset,
    required this.allDone,
    required this.onOpenLesson,
  });

  final AppState state;
  final Lesson nextLesson;
  final Module nextModule;
  final Preset nextPreset;
  final bool allDone;
  final void Function(String slug) onOpenLesson;

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.accent(nextModule.accent);
    final accentSoft = AppColors.accentSoft(nextModule.accent);
    final accentInk = AppColors.accentInk(nextModule.accent);
    return PaperCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PillTag(label: 'Module ${nextModule.number.toString().padLeft(2, '0')}', background: accentSoft, foreground: accentInk),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  nextModule.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: kBody.copyWith(fontSize: 12.5, color: AppColors.muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (allDone) ...[
            Row(
              children: [
                Icon(Icons.auto_awesome_rounded, color: accent, size: 24),
                const SizedBox(width: 8),
                Expanded(child: Text('Parcours terminé, bravo !', style: kDisplay.copyWith(fontSize: 22))),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Tu as validé les ${state.totalLessons} leçons. Revois une leçon quand tu veux, ou ouvre l’atelier pour tester tes propres idées.',
              style: kBody.copyWith(color: AppColors.muted),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: () => state.goToTab(2),
                  style: FilledButton.styleFrom(backgroundColor: AppColors.ink, foregroundColor: AppColors.paper),
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const Text('Bricoler dans l’atelier'),
                ),
                TextButton(
                  onPressed: () => state.goToTab(3),
                  child: const Text('Voir mes progrès'),
                ),
              ],
            ),
          ] else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 58,
                  height: 58,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: accentSoft, borderRadius: BorderRadius.circular(16)),
                  child: Text(
                    nextLesson.number.toString().padLeft(2, '0'),
                    style: kDisplay.copyWith(fontSize: 25, color: accentInk),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        state.completedCount == 0 ? 'On commence ici' : 'Ta prochaine étape',
                        style: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 12, color: AppColors.orangeInk),
                      ),
                      const SizedBox(height: 3),
                      Text(nextLesson.title, style: kDisplay.copyWith(fontSize: 21)),
                      const SizedBox(height: 6),
                      Text(nextLesson.summary, style: kBody.copyWith(fontSize: 14, color: AppColors.muted)),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 14,
                        runSpacing: 4,
                        children: [
                          _Meta(icon: Icons.schedule_rounded, text: '${nextLesson.duration} min'),
                          _Meta(icon: Icons.code_rounded, text: nextPreset.label),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: () => onOpenLesson(nextLesson.slug),
                  style: FilledButton.styleFrom(backgroundColor: AppColors.ink, foregroundColor: AppColors.paper),
                  icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                  iconAlignment: IconAlignment.end,
                  label: Text(state.completedCount == 0 ? 'Ouvrir la leçon' : 'Reprendre'),
                ),
                TextButton(
                  onPressed: () => state.goToTab(1),
                  child: const Text('Voir tout le parcours'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.state, required this.percent, required this.allDone});

  final AppState state;
  final double percent;
  final bool allDone;

  @override
  Widget build(BuildContext context) {
    final completed = state.completedCount;
    final total = state.totalLessons;
    final title = completed == 0 ? 'C’est le début' : allDone ? 'Objectif atteint' : 'Tu avances bien';
    return PaperCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const EyebrowText('Ta progression', color: AppColors.muted),
                    const SizedBox(height: 4),
                    Text(title, style: kDisplay.copyWith(fontSize: 21)),
                  ],
                ),
              ),
              const Icon(Icons.auto_awesome_rounded, size: 20, color: AppColors.orange),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              ProgressRing(
                value: percent,
                size: 106,
                stroke: 9,
                tone: 'teal',
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${percent.round()}%', style: kDisplay.copyWith(fontSize: 23)),
                    Text('terminé', style: kBody.copyWith(fontSize: 11, color: AppColors.muted, height: 1.1)),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        style: kBody.copyWith(color: AppColors.ink),
                        children: [
                          TextSpan(text: '$completed', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17, color: AppColors.ink)),
                          TextSpan(text: ' leçon${completed > 1 ? 's' : ''} sur $total', style: kBody.copyWith(color: AppColors.ink)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      allDone
                          ? 'Toutes les bases sont acquises. Place à tes propres montages.'
                          : 'Encore ${total - completed} leçon${total - completed > 1 ? 's' : ''} pour boucler le parcours.',
                      style: kBody.copyWith(fontSize: 13.5, color: AppColors.muted),
                    ),
                    const SizedBox(height: 4),
                    TextButton(
                      onPressed: () => state.goToTab(3),
                      style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 36), alignment: Alignment.centerLeft),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [Text('Mes progrès'), SizedBox(width: 2), Icon(Icons.chevron_right_rounded, size: 17)],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ModulePreviewCard extends StatelessWidget {
  const _ModulePreviewCard({
    required this.module,
    required this.lessons,
    required this.completed,
    required this.onOpenLesson,
  });

  final Module module;
  final List<Lesson> lessons;
  final Set<String> completed;
  final void Function(String slug) onOpenLesson;

  @override
  Widget build(BuildContext context) {
    final done = lessons.where((lesson) => completed.contains(lesson.slug)).length;
    final accent = AppColors.accent(module.accent);
    final accentSoft = AppColors.accentSoft(module.accent);
    final accentInk = AppColors.accentInk(module.accent);
    return PaperCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                module.number.toString().padLeft(2, '0'),
                style: kDisplay.copyWith(fontSize: 26, color: accentInk),
              ),
              const Spacer(),
              PillTag(label: '$done/${lessons.length} terminées', background: accentSoft, foreground: accentInk),
            ],
          ),
          const SizedBox(height: 6),
          Text(module.title, style: kDisplay.copyWith(fontSize: 19)),
          const SizedBox(height: 5),
          Text(module.description, style: kBody.copyWith(fontSize: 13.5, color: AppColors.muted)),
          const SizedBox(height: 12),
          MiniProgressBar(value: lessons.isEmpty ? 0 : done / lessons.length, color: accent),
          const SizedBox(height: 10),
          for (final lesson in lessons)
            InkWell(
              onTap: () => onOpenLesson(lesson.slug),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: completed.contains(lesson.slug) ? accent : AppColors.paper2,
                      ),
                      child: completed.contains(lesson.slug)
                          ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
                          : Text('${lesson.number}', style: const TextStyle(fontFamily: 'DMSans', fontWeight: FontWeight.w700, fontSize: 11, color: AppColors.inkSoft)),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        lesson.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'DMSans',
                          fontWeight: FontWeight.w500,
                          fontSize: 13.5,
                          color: completed.contains(lesson.slug) ? AppColors.muted : AppColors.ink,
                          decoration: completed.contains(lesson.slug) ? TextDecoration.lineThrough : null,
                        ),
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, size: 17, color: AppColors.muted),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 6),
          richText(
            '**$done** leçon${done > 1 ? 's' : ''} validée${done > 1 ? 's' : ''} · module ${module.number}',
            kBody.copyWith(fontSize: 12.5, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _AtelierCta extends StatelessWidget {
  const _AtelierCta({required this.onOpenAtelier});

  final VoidCallback onOpenAtelier;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1B2B26), Color(0xFF111B17)],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 680;
          final copy = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const EyebrowText('Atelier libre', color: Color(0xFFFFB38F)),
              const SizedBox(height: 8),
              Text('Une idée ? Teste-la tout de suite.', style: kDisplay.copyWith(fontSize: 25, color: AppColors.paper)),
              const SizedBox(height: 8),
              Text(
                'L’éditeur et le simulateur sont toujours ouverts. Charge un montage, modifie le code et appuie sur Exécuter.',
                style: kBody.copyWith(fontSize: 14.5, color: const Color(0xFFC7D2CB)),
              ),
            ],
          );
          final button = FilledButton.icon(
            onPressed: onOpenAtelier,
            icon: const Icon(Icons.code_rounded, size: 18),
            label: const Text('Ouvrir l’atelier'),
          );
          if (wide) {
            return Row(
              children: [
                Expanded(child: copy),
                const SizedBox(width: 20),
                button,
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [copy, const SizedBox(height: 16), button],
          );
        },
      ),
    );
  }
}
