import 'package:material_ui/material_ui.dart';

import '../state/app_state.dart';
import '../theme.dart';
import 'atelier_screen.dart';
import 'dashboard_screen.dart';
import 'lesson_screen.dart';
import 'parcours_screen.dart';
import 'progres_screen.dart';

/// Coquille principale : quatre onglets et barre de navigation.
class RootShell extends StatelessWidget {
  const RootShell({super.key, required this.state});

  final AppState state;

  void _openLesson(BuildContext context, String slug) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => LessonScreen(state: state, slug: slug)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final index = state.tabIndex;
        return Scaffold(
          resizeToAvoidBottomInset: true,
          body: SafeArea(
            bottom: false,
            child: IndexedStack(
              index: index,
              children: [
                DashboardScreen(
                  state: state,
                  onOpenLesson: (slug) => _openLesson(context, slug),
                  onOpenAtelier: () => state.goToTab(2),
                ),
                ParcoursScreen(
                  state: state,
                  onOpenLesson: (slug) => _openLesson(context, slug),
                ),
                AtelierScreen(state: state),
                ProgresScreen(
                  state: state,
                  onOpenLesson: (slug) => _openLesson(context, slug),
                ),
              ],
            ),
          ),
          bottomNavigationBar: DecoratedBox(
            decoration: const BoxDecoration(
              color: AppColors.card,
              border: Border(top: BorderSide(color: AppColors.line)),
            ),
            child: SafeArea(
              top: false,
              child: NavigationBar(
                selectedIndex: index,
                onDestinationSelected: state.goToTab,
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home_rounded),
                    label: 'Accueil',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.menu_book_outlined),
                    selectedIcon: Icon(Icons.menu_book_rounded),
                    label: 'Parcours',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.code_outlined),
                    selectedIcon: Icon(Icons.code_rounded),
                    label: 'Atelier',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.insights_outlined),
                    selectedIcon: Icon(Icons.insights_rounded),
                    label: 'Progrès',
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
