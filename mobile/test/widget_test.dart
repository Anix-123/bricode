import 'dart:convert';
import 'dart:io';

import 'package:bricode_mobile/data/curriculum.dart';
import 'package:bricode_mobile/main.dart';
import 'package:bricode_mobile/state/app_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> bootApp(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final raw = File('assets/curriculum.json').readAsStringSync();
  final curriculum = Curriculum.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  final state = AppState(curriculum);
  await state.init();
  await tester.pumpWidget(BricodeApp(state: state));
  await tester.pump(const Duration(milliseconds: 60));
  return state;
}

void main() {
  testWidgets('les quatre onglets répondent et le simulateur démarre', (tester) async {
    await bootApp(tester);

    expect(find.textContaining('L’Arduino s’apprend'), findsOneWidget);

    await tester.tap(find.text('Parcours'));
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text('Les bases de l’Arduino, pas à pas'), findsOneWidget);

    await tester.tap(find.text('Atelier'));
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('Écris. Simule. Recommence.'), findsOneWidget);
    expect(find.text('Montage en direct'), findsOneWidget);

    await tester.tap(find.text('Exécuter'));
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text('En cours'), findsOneWidget);

    await tester.tap(find.text('Arrêter'));
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text('À l’arrêt'), findsOneWidget);

    await tester.tap(find.text('Progrès'));
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text('Le chemin parcouru'), findsOneWidget);
  });

  testWidgets('une leçon s’ouvre et envoie son code dans l’atelier', (tester) async {
    await bootApp(tester);

    await tester.tap(find.text('Commencer le parcours'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Découvrir la carte Arduino'), findsWidgets);
    expect(find.text('LEÇON 1 SUR 12'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Tester ce code'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.text('Tester ce code'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Écris. Simule. Recommence.'), findsOneWidget);
    expect(find.textContaining('pinMode(LED_BUILTIN, OUTPUT);'), findsWidgets);
    expect(find.text('À l’arrêt'), findsOneWidget);
  });
}
