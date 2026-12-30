import 'dart:convert';
import 'dart:io';

import 'package:bricode_mobile/data/curriculum.dart';
import 'package:bricode_mobile/engine/components.dart';
import 'package:bricode_mobile/main.dart';
import 'package:bricode_mobile/widgets/arduino_board.dart';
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

  testWidgets('le Labo ajoute un composant et relie deux bornes par un fil', (tester) async {
    await bootApp(tester);
    await tester.tap(find.text('Atelier'));
    await tester.pump(const Duration(milliseconds: 160));

    await tester.tap(find.text('Labo'));
    await tester.pump(const Duration(milliseconds: 160));
    expect(find.text('Labo · ton montage'), findsOneWidget);
    expect(find.text('Ton labo est vide.'), findsOneWidget);

    await tester.ensureVisible(find.text('LED'));
    await tester.tap(find.text('LED'));
    await tester.pump(const Duration(milliseconds: 160));
    expect(find.text('LED rouge'), findsOneWidget);
    expect(find.text('Branchement à compléter'), findsOneWidget);

    await tester.ensureVisible(find.text('+'));
    await tester.tap(find.text('+'));
    await tester.pump(const Duration(milliseconds: 160));
    await tester.ensureVisible(find.text('−'));
    await tester.tap(find.text('−'));
    await tester.pump(const Duration(milliseconds: 160));
    expect(find.text('1 fil'), findsOneWidget);

    // Un fil vers la broche 8 de la carte.
    await tester.ensureVisible(find.byType(ArduinoBoard));
    await tester.pump(const Duration(milliseconds: 160));
    final rect = tester.getRect(find.byType(ArduinoBoard));
    final scale = rect.width / 360;
    final pin8 = boardPinPos['8']!;
    await tester.tapAt(rect.topLeft + Offset(pin8.dx * scale, pin8.dy * scale));
    await tester.pump(const Duration(milliseconds: 160));
    await tester.ensureVisible(find.text('+'));
    await tester.tap(find.text('+'));
    await tester.pump(const Duration(milliseconds: 160));
    expect(find.text('2 fils'), findsOneWidget);
    expect(find.textContaining('relie la borne − à GND'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('bricode.labo.v1');
    expect(saved, isNotNull);
    expect(saved, contains('"led1"'));
    expect(saved, contains('"anode"'));
  });

  testWidgets('le Labo relie deux bornes en glissant d’une borne à l’autre', (tester) async {
    await bootApp(tester);
    await tester.tap(find.text('Atelier'));
    await tester.pump(const Duration(milliseconds: 160));
    await tester.tap(find.text('Labo'));
    await tester.pump(const Duration(milliseconds: 160));

    await tester.ensureVisible(find.text('LED'));
    await tester.tap(find.text('LED'));
    await tester.pump(const Duration(milliseconds: 160));

    await tester.ensureVisible(find.text('−'));
    await tester.pump(const Duration(milliseconds: 160));
    final plus = tester.getCenter(find.text('+'));
    final minus = tester.getCenter(find.text('−'));

    // Glisser depuis la borne + jusqu'à la borne − : le fil se pose à la fin du geste.
    final gesture = await tester.startGesture(plus);
    await tester.pump(const Duration(milliseconds: 30));
    await gesture.moveTo(Offset.lerp(plus, minus, 0.5)!);
    await tester.pump(const Duration(milliseconds: 30));
    await gesture.moveTo(minus);
    await tester.pump(const Duration(milliseconds: 30));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 160));

    expect(find.text('1 fil'), findsOneWidget);
  });

  testWidgets('le Labo tire un fil depuis une broche de la carte jusqu’à une borne', (tester) async {
    await bootApp(tester);
    await tester.tap(find.text('Atelier'));
    await tester.pump(const Duration(milliseconds: 160));
    await tester.tap(find.text('Labo'));
    await tester.pump(const Duration(milliseconds: 160));

    await tester.ensureVisible(find.text('LED'));
    await tester.tap(find.text('LED'));
    await tester.pump(const Duration(milliseconds: 160));

    await tester.ensureVisible(find.byType(ArduinoBoard));
    await tester.pump(const Duration(milliseconds: 160));
    final rect = tester.getRect(find.byType(ArduinoBoard));
    final scale = rect.width / 360;
    final pin8 = rect.topLeft + Offset(boardPinPos['8']!.dx * scale, boardPinPos['8']!.dy * scale);
    final plus = tester.getCenter(find.text('+'));

    final gesture = await tester.startGesture(pin8);
    await tester.pump(const Duration(milliseconds: 30));
    await gesture.moveTo(Offset.lerp(pin8, plus, 0.5)!);
    await tester.pump(const Duration(milliseconds: 30));
    await gesture.moveTo(plus);
    await tester.pump(const Duration(milliseconds: 30));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 160));

    expect(find.text('1 fil'), findsOneWidget);
  });
}
