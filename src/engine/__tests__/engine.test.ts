import { describe, expect, it } from 'vitest';
import rawCurriculum from '../../data/curriculum.json';
import type { Curriculum, Preset } from '../../types';
import { parseProgram } from '../parser';
import { Interpreter } from '../interpreter';
import { VirtualBoard, type SimSnapshot } from '../virtual-board';

const curriculum = rawCurriculum as unknown as Curriculum;

function preset(id: string): Preset {
  const found = curriculum.presets.find((p) => p.id === id);
  if (!found) throw new Error(`Montage inconnu : ${id}`);
  return found;
}

function lesson(slug: string) {
  const found = curriculum.lessons.find((l) => l.slug === slug);
  if (!found) throw new Error(`Leçon inconnue : ${slug}`);
  return found;
}

interface Run {
  board: VirtualBoard;
  interpreter: Interpreter;
  done: Promise<void>;
  seen: SimSnapshot[];
}

function start(source: string, presetId: string): Run {
  const board = new VirtualBoard(preset(presetId));
  board.prepareRun();
  const seen: SimSnapshot[] = [];
  board.subscribe(() => seen.push(board.getSnapshot()));
  const interpreter = new Interpreter(parseProgram(source), board);
  const done = interpreter.run();
  return { board, interpreter, done, seen };
}

async function pause(ms: number): Promise<void> {
  await new Promise((resolve) => setTimeout(resolve, ms));
}

async function stop(run: Run): Promise<void> {
  run.interpreter.stop();
  if (run.board.getSnapshot().running) run.board.stopRun();
  await run.done;
}

describe('moteur Arduino', () => {
  it('allume la LED intégrée (leçon 1)', async () => {
    const run = start(lesson('decouvrir-la-carte').solutionCode, 'discover');
    await pause(40);
    expect(run.board.getSnapshot().pins[13]?.output).toBe(255);
    expect(run.board.getSnapshot().error).toBeNull();
    await stop(run);
  });

  it('fait clignoter la LED intégrée (leçon 2, avec delay accéléré)', async () => {
    const code = lesson('faire-clignoter-la-led').solutionCode.replace(/delay\(1000\)/g, 'delay(40)');
    const run = start(code, 'blink');
    await pause(160);
    const outputs = run.seen.map((s) => s.pins[13]?.output).filter((v) => v !== undefined);
    expect(outputs).toContain(255);
    expect(outputs).toContain(0);
    expect(run.board.getSnapshot().error).toBeNull();
    await stop(run);
  });

  it('affiche les messages dans le moniteur série (leçon 3)', async () => {
    const run = start(lesson('moniteur-serie').solutionCode, 'serial');
    await pause(80);
    expect(run.board.getSnapshot().serial).toEqual(['Bonjour, Arduino !', '2 + 3 = 5']);
    expect(run.board.getSnapshot().error).toBeNull();
    await stop(run);
  });

  it('pilote une LED externe sur la broche 8 (leçon 4)', async () => {
    const run = start(lesson('allumer-une-led-externe').solutionCode, 'led');
    await pause(700);
    const outputs = run.seen.map((s) => s.pins[8]?.output).filter((v) => v !== undefined);
    expect(outputs).toContain(255);
    expect(outputs).toContain(0);
    expect(run.board.getSnapshot().error).toBeNull();
    await stop(run);
  });

  it('réagit au bouton poussoir (leçon 5)', async () => {
    const run = start(lesson('lire-un-bouton').solutionCode, 'button');
    await pause(80);
    expect(run.board.getSnapshot().pins[8]?.output).toBe(0);
    run.board.setButton('button1', true);
    await pause(140);
    expect(run.board.getSnapshot().pins[8]?.output).toBe(255);
    run.board.setButton('button1', false);
    await pause(140);
    expect(run.board.getSnapshot().pins[8]?.output).toBe(0);
    expect(run.board.getSnapshot().serial).toContain('Bouton appuye !');
    expect(run.board.getSnapshot().error).toBeNull();
    await stop(run);
  });

  it('gère les fonctions et les séquences du feu (leçon 6)', async () => {
    const code = lesson('feu-de-circulation').solutionCode
      .replace('delay(3000)', 'delay(120)')
      .replace('delay(2000)', 'delay(120)')
      .replace('delay(1000)', 'delay(120)');
    const run = start(code, 'traffic');
    await pause(60);
    expect(run.board.getSnapshot().pins[9]?.output).toBe(255);
    await pause(110);
    expect(run.board.getSnapshot().pins[11]?.output).toBe(255);
    expect(run.board.getSnapshot().pins[9]?.output).toBe(0);
    await pause(120);
    expect(run.board.getSnapshot().pins[10]?.output).toBe(255);
    expect(run.board.getSnapshot().error).toBeNull();
    await stop(run);
  });

  it('produit un fondu PWM avec une boucle for (leçon 7)', async () => {
    const code = lesson('dosage-de-lumiere').solutionCode.replace(/delay\(30\)/g, 'delay(2)');
    const run = start(code, 'pwm');
    await pause(260);
    const values = run.seen.map((s) => s.pins[9]?.output ?? 0);
    expect(Math.max(...values)).toBeGreaterThanOrEqual(250);
    expect(new Set(values).size).toBeGreaterThan(10);
    expect(run.board.getSnapshot().error).toBeNull();
    await stop(run);
  });

  it('lit le potentiomètre et adapte la luminosité (leçon 8)', async () => {
    const run = start(lesson('lire-un-potentiometre').solutionCode, 'potentiometer');
    run.board.setPot('pot1', 100);
    await pause(260);
    expect(run.board.getSnapshot().pins[9]?.output).toBe(255);
    run.board.setPot('pot1', 0);
    await pause(260);
    expect(run.board.getSnapshot().pins[9]?.output).toBe(0);
    const serial = run.board.getSnapshot().serial.join('\n');
    expect(serial).toContain('Potentiometre : 1023');
    expect(run.board.getSnapshot().error).toBeNull();
    await stop(run);
  });

  it('allume la veilleuse quand il fait sombre (leçon 9)', async () => {
    const code = lesson('veilleuse-automatique').solutionCode.replace(/delay\(500\)/g, 'delay(30)');
    const run = start(code, 'nightlight');
    await pause(60);
    expect(run.board.getSnapshot().pins[8]?.output).toBe(0);
    run.board.setLight('light1', 0);
    await pause(90);
    expect(run.board.getSnapshot().pins[8]?.output).toBe(255);
    run.board.setLight('light1', 100);
    await pause(90);
    expect(run.board.getSnapshot().pins[8]?.output).toBe(0);
    expect(run.board.getSnapshot().error).toBeNull();
    await stop(run);
  });

  it('joue une mélodie avec un tableau et tone() (leçon 10)', async () => {
    const code = lesson('jouer-une-melodie').solutionCode.replace(/delay\(durees\[i\] \+ 80\)/g, 'delay(20)');
    const run = start(code, 'melody');
    await pause(60);
    const frequencies = run.seen.map((s) => s.buzzer.frequency).filter((f) => f > 0);
    expect(frequencies[0]).toBe(262);
    expect(frequencies).toContain(294);
    expect(run.seen.some((s) => s.buzzer.playing)).toBe(true);
    expect(run.board.getSnapshot().error).toBeNull();
    await stop(run);
  });

  it('fait balayer un servomoteur (leçon 11)', async () => {
    const code = lesson('commander-un-servomoteur').solutionCode.replace(/delay\(60\)/g, 'delay(8)');
    const run = start(code, 'servo');
    await pause(180);
    const angles = run.seen.map((s) => s.servo.angle);
    expect(run.board.getSnapshot().servo.attachedPin).toBe(9);
    expect(Math.max(...angles)).toBeGreaterThanOrEqual(100);
    expect(run.board.getSnapshot().error).toBeNull();
    await stop(run);
  });

  it('affiche un texte puis un compteur sur le LCD (leçon 12)', async () => {
    const code = lesson('afficher-sur-un-ecran-lcd').solutionCode.replace(/delay\(1000\)/g, 'delay(30)');
    const run = start(code, 'lcd');
    await pause(20);
    const lcd = run.board.getSnapshot().lcd!;
    expect(lcd.backlight).toBe(true);
    expect(lcd.lines[0].trimEnd()).toBe('Bricode dit :');
    await pause(160);
    expect(run.board.getSnapshot().lcd!.lines[1]).toMatch(/Compteur : [1-9]/);
    expect(run.board.getSnapshot().error).toBeNull();
    await stop(run);
  });

  it('exécute tous les codes de départ sans erreur', async () => {
    for (const l of curriculum.lessons) {
      const run = start(l.starterCode, l.preset);
      await pause(35);
      expect(run.board.getSnapshot().error, `Code de départ de « ${l.title} »`).toBeNull();
      await stop(run);
    }
  });

  it('explique les erreurs de syntaxe avec le numéro de ligne', () => {
    let message = '';
    try {
      parseProgram('void setup() {\n  pinMode(13, OUTPUT)\n}\nvoid loop() {}');
    } catch (err) {
      message = (err as Error).message;
    }
    expect(message).toContain('Point-virgule');
  });

  it('signale une variable non déclarée à l’exécution', async () => {
    const run = start('void setup() {\n  digitalWrite(inconnue, HIGH);\n}\nvoid loop() {}', 'discover');
    await pause(30);
    expect(run.board.getSnapshot().error).toContain('inconnue');
    expect(run.board.getSnapshot().error).toContain('Ligne 2');
    await stop(run);
  });

  it('détecte une boucle infinie sans delay', async () => {
    const run = start('void setup() {\n  while (true) {}\n}\nvoid loop() {}', 'discover');
    await pause(450);
    expect(run.board.getSnapshot().error).toContain('delay');
    expect(run.board.getSnapshot().running).toBe(false);
    await stop(run);
  });

  it('gère les tableaux, les fonctions et les opérateurs', async () => {
    const code = `int carre(int x) { return x * x; }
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
void loop() {}`;
    const run = start(code, 'serial');
    await pause(40);
    expect(run.board.getSnapshot().serial).toEqual(['Total : 29', '8', 'OK']);
    expect(run.board.getSnapshot().error).toBeNull();
    await stop(run);
  });

  it('s’arrête proprement pendant un delay', async () => {
    const run = start('void setup() { pinMode(13, OUTPUT); digitalWrite(13, HIGH); }\nvoid loop() { delay(5000); }', 'discover');
    await pause(30);
    const before = Date.now();
    await stop(run);
    expect(Date.now() - before).toBeLessThan(200);
    expect(run.board.getSnapshot().running).toBe(false);
    expect(run.board.getSnapshot().error).toBeNull();
  });
});
