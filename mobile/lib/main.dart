import 'package:material_ui/material_ui.dart';

import 'data/curriculum.dart';
import 'screens/root_shell.dart';
import 'state/app_state.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final curriculum = await Curriculum.load();
  final state = AppState(curriculum);
  await state.init();
  runApp(BricodeApp(state: state));
}

class BricodeApp extends StatelessWidget {
  const BricodeApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bricode',
      debugShowCheckedModeBanner: false,
      theme: buildBricodeTheme(),
      home: RootShell(state: state),
    );
  }
}
