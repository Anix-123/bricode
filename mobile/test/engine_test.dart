import 'dart:convert';
import 'dart:io';

import 'package:bricode_mobile/data/curriculum.dart';
import 'package:bricode_mobile/engine/interpreter.dart';
import 'package:bricode_mobile/engine/parser.dart';
import 'package:bricode_mobile/engine/virtual_board.dart';
import 'package:flutter_test/flutter_test.dart';

late Curriculum curriculum;

Preset preset(String id) => curriculum.preset(id);
Lesson lesson(String slug) => curriculum.lesson(slug)!;

class Run {
  Run(this.board, this.interpreter);
  final VirtualBoard board;
  final Interpreter interpreter;
  late final Future<void> done;
}

Future<void> pause(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

Run start(String source, String presetId) {
  final board = VirtualBoard(preset(presetId));
  board.prepareRun();
  final interpreter = Interpreter(parseProgram(source), board);
  final run = Run(board, interpreter);
  run.done = interpreter.run();
  return run;
}

Future<void> stop(Run run) async {
  run.interpreter.stop();
  if (run.board.running) run.board.stopRun();
  await run.done;
}

void main() {
  setUpAll(() {
    final raw = File('assets/curriculum.json').readAsStringSync();
    curriculum = Curriculum.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  });

  test('allume la LED intégrée (leçon 1)', () async {
    final run = start(lesson('decouvrir-la-carte').solutionCode, 'discover');
    await pause(40);
    expect(run.board.outputs[13], 255);
    expect(run.board.error, isNull);
    await stop(run);
  });

  test('fait clignoter la LED intégrée (leçon 2)', () async {
    final code = lesson('faire-clignoter-la-led').solutionCode.replaceAll('delay(1000)', 'delay(40)');
    final run = start(code, 'blink');
    final seen = <int>[];
    run.board.addListener(() {
      final value = run.board.outputs[13];
      if (value != null) seen.add(value);
    });
    await pause(170);
    expect(seen, contains(255));
    expect(seen, contains(0));
    expect(run.board.error, isNull);
    await stop(run);
  });

  test('affiche les messages dans le moniteur série (leçon 3)', () async {
    final run = start(lesson('moniteur-serie').solutionCode, 'serial');
    await pause(80);
    expect(run.board.serialLines, ['Bonjour, Arduino !', '2 + 3 = 5']);
    expect(run.board.error, isNull);
    await stop(run);
  });

  test('pilote une LED externe sur la broche 8 (leçon 4)', () async {
    final run = start(lesson('allumer-une-led-externe').solutionCode, 'led');
    final seen = <int>[];
    run.board.addListener(() {
      final value = run.board.outputs[8];
      if (value != null) seen.add(value);
    });
    await pause(650);
    expect(seen, contains(255));
    expect(seen, contains(0));
    await stop(run);
  });

  test('réagit au bouton poussoir (leçon 5)', () async {
    final run = start(lesson('lire-un-bouton').solutionCode, 'button');
    await pause(80);
    expect(run.board.outputs[8], 0);
    run.board.setButton('button1', true);
    await pause(140);
    expect(run.board.outputs[8], 255);
    run.board.setButton('button1', false);
    await pause(140);
    expect(run.board.outputs[8], 0);
    expect(run.board.serialLines, contains('Bouton appuye !'));
    expect(run.board.error, isNull);
    await stop(run);
  });

  test('gère les fonctions et les séquences du feu (leçon 6)', () async {
    final code = lesson('feu-de-circulation')
        .solutionCode
        .replaceAll('delay(3000)', 'delay(120)')
        .replaceAll('delay(2000)', 'delay(120)')
        .replaceAll('delay(1000)', 'delay(120)');
    final run = start(code, 'traffic');
    await pause(60);
    expect(run.board.outputs[9], 255);
    await pause(110);
    expect(run.board.outputs[11], 255);
    expect(run.board.outputs[9], 0);
    await pause(130);
    expect(run.board.outputs[10], 255);
    expect(run.board.error, isNull);
    await stop(run);
  });

  test('produit un fondu PWM avec une boucle for (leçon 7)', () async {
    final code = lesson('dosage-de-lumiere').solutionCode.replaceAll('delay(30)', 'delay(2)');
    final run = start(code, 'pwm');
    final values = <int>[];
    run.board.addListener(() {
      final value = run.board.outputs[9];
      if (value != null) values.add(value);
    });
    await pause(260);
    expect(values.reduce((a, b) => a > b ? a : b), greaterThanOrEqualTo(250));
    expect(values.toSet().length, greaterThan(10));
    await stop(run);
  });

  test('lit le potentiomètre et adapte la luminosité (leçon 8)', () async {
    final run = start(lesson('lire-un-potentiometre').solutionCode, 'potentiometer');
    run.board.setPot('pot1', 100);
    await pause(260);
    expect(run.board.outputs[9], 255);
    run.board.setPot('pot1', 0);
    await pause(260);
    expect(run.board.outputs[9], 0);
    final serial = run.board.serialLines.join('\n');
    expect(serial, contains('Potentiometre : 1023'));
    await stop(run);
  });

  test('allume la veilleuse quand il fait sombre (leçon 9)', () async {
    final code = lesson('veilleuse-automatique').solutionCode.replaceAll('delay(500)', 'delay(30)');
    final run = start(code, 'nightlight');
    await pause(60);
    expect(run.board.outputs[8], 0);
    run.board.setLight('light1', 0);
    await pause(90);
    expect(run.board.outputs[8], 255);
    run.board.setLight('light1', 100);
    await pause(90);
    expect(run.board.outputs[8], 0);
    expect(run.board.error, isNull);
    await stop(run);
  });

  test('joue une mélodie avec un tableau et tone() (leçon 10)', () async {
    final code = lesson('jouer-une-melodie').solutionCode.replaceAll('delay(durees[i] + 80)', 'delay(20)');
    final run = start(code, 'melody');
    final frequencies = <double>[];
    run.board.addListener(() {
      if (run.board.buzzerPlaying && run.board.buzzerFrequency > 0) frequencies.add(run.board.buzzerFrequency);
    });
    await pause(65);
    expect(frequencies.first, 262);
    expect(frequencies, contains(294));
    expect(run.board.error, isNull);
    await stop(run);
  });

  test('fait balayer un servomoteur (leçon 11)', () async {
    final code = lesson('commander-un-servomoteur').solutionCode.replaceAll('delay(60)', 'delay(8)');
    final run = start(code, 'servo');
    final angles = <int>[];
    run.board.addListener(() => angles.add(run.board.servoAngle));
    await pause(180);
    expect(run.board.servoAttachedPin, 9);
    expect(angles.reduce((a, b) => a > b ? a : b), greaterThanOrEqualTo(100));
    expect(run.board.error, isNull);
    await stop(run);
  });

  test('affiche un texte puis un compteur sur le LCD (leçon 12)', () async {
    final code = lesson('afficher-sur-un-ecran-lcd').solutionCode.replaceAll('delay(1000)', 'delay(30)');
    final run = start(code, 'lcd');
    await pause(20);
    expect(run.board.lcd!.backlight, isTrue);
    expect(run.board.lcd!.lines[0].trimRight(), 'Bricode dit :');
    await pause(170);
    expect(run.board.lcd!.lines[1], matches(RegExp(r'Compteur : [1-9]')));
    expect(run.board.error, isNull);
    await stop(run);
  });

  test('exécute tous les codes de départ sans erreur', () async {
    for (final item in curriculum.lessons) {
      final run = start(item.starterCode, item.preset);
      await pause(35);
      expect(run.board.error, isNull, reason: 'Code de départ de « ${item.title} »');
      await stop(run);
    }
  });

  test('explique les erreurs de syntaxe', () {
    expect(
      () => parseProgram('void setup() {\n  pinMode(13, OUTPUT)\n}\nvoid loop() {}'),
      throwsA(predicate((error) => error.toString().contains('Point-virgule'))),
    );
  });

  test('signale une variable non déclarée à l’exécution', () async {
    final run = start('void setup() {\n  digitalWrite(inconnue, HIGH);\n}\nvoid loop() {}', 'discover');
    await pause(30);
    expect(run.board.error, contains('inconnue'));
    expect(run.board.error, contains('Ligne 2'));
    await stop(run);
  });

  test('détecte une boucle infinie sans delay', () async {
    final run = start('void setup() {\n  while (true) {}\n}\nvoid loop() {}', 'discover');
    await pause(120);
    expect(run.board.error, contains('delay'));
    expect(run.board.running, isFalse);
    await stop(run);
  });

  test('gère les tableaux, les fonctions et les opérateurs', () async {
    const code = '''
int carre(int x) { return x * x; }
int valeurs[] = { 2, 3, 4 };
void setup() {
  Serial.begin(9600);
  int total = 0;
  for (int i = 0; i < 3; i++) {
    total += carre(valeurs[i]);
  }
  Serial.print("Total : ");
  Serial.println(total);
  int a = 7;
  a++;
  Serial.println(a);
  Serial.println(a > 5 && total == 29 ? "OK" : "NON");
}
void loop() {}
''';
    final run = start(code, 'serial');
    await pause(40);
    expect(run.board.serialLines, ['Total : 29', '8', 'OK']);
    expect(run.board.error, isNull);
    await stop(run);
  });

  test('s’arrête proprement pendant un delay', () async {
    final run = start('void setup() { pinMode(13, OUTPUT); digitalWrite(13, HIGH); }\nvoid loop() { delay(5000); }', 'discover');
    await pause(30);
    final before = DateTime.now();
    await stop(run);
    expect(DateTime.now().difference(before).inMilliseconds, lessThan(200));
    expect(run.board.running, isFalse);
    expect(run.board.error, isNull);
  });
}
