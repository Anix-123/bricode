// Source unique du parcours Bricode.
// Le web et l'application Flutter lisent tous les deux le JSON généré depuis ce fichier.

const lessons = [
  {
    slug: 'decouvrir-la-carte',
    number: 1,
    title: 'Découvrir la carte Arduino',
    summary: 'Repère les broches, comprends le rôle de setup() et loop(), puis allume la LED intégrée.',
    duration: 6,
    objectives: [
      'Reconnaître les broches numériques et analogiques d’une carte Arduino Uno',
      'Comprendre la différence entre setup() et loop()',
      'Configurer une sortie et envoyer un niveau HIGH'
    ],
    preset: 'discover',
    blocks: [
      { type: 'p', text: "Une carte Arduino, c’est un petit ordinateur que l’on peut brancher sur des LEDs, des boutons, des capteurs ou des moteurs. Elle lit le monde qui l’entoure, puis réagit grâce au programme que tu lui donnes." },
      { type: 'h', text: 'Les broches : les portes d’entrée et de sortie' },
      { type: 'p', text: "Sur une Arduino Uno, tu vois deux rangées de petits trous noirs. Ce sont les broches. Les broches numériques vont de 0 à 13 : elles savent lire ou envoyer un signal « tout ou rien » (HIGH ou LOW). Les broches analogiques A0 à A5 lisent une tension qui varie entre 0 et 5 V." },
      { type: 'list', items: [
        "**HIGH** (5 V) : la sortie est active, la LED s’allume.",
        "**LOW** (0 V) : la sortie est inactive, la LED s’éteint.",
        "**LED_BUILTIN** : la petite LED déjà soudée sur la carte, reliée à la broche 13."
      ] },
      { type: 'h', text: 'Deux fonctions, deux moments' },
      { type: 'p', text: "Tout croquis Arduino contient au moins deux fonctions. `setup()` s’exécute une seule fois, au démarrage : c’est là qu’on prépare le matériel. `loop()` s’exécute ensuite en boucle, sans fin : c’est là que vit le comportement de ton montage." },
      { type: 'tip', tone: 'cle', title: 'À retenir', text: "setup() = une fois. loop() = pour toujours. Si tu oublies loop(), le programme ne se répète pas. Si tu oublies setup(), tu ne peux pas allumer la LED." },
      { type: 'h', text: 'Allumer la LED intégrée' },
      { type: 'p', text: "Pour qu’une broche puisse envoyer du courant, il faut d’abord la déclarer comme sortie avec `pinMode()`. Ensuite, `digitalWrite()` choisit le niveau : HIGH pour allumer, LOW pour éteindre." }
    ],
    solutionCode: `// La LED intégrée est reliée à la broche 13.
void setup() {
  pinMode(LED_BUILTIN, OUTPUT);    // La broche 13 devient une sortie
  digitalWrite(LED_BUILTIN, HIGH); // HIGH = la LED s'allume
}

void loop() {
  // Rien à répéter : la LED reste allumée.
}
`,
    starterCode: `void setup() {
  // 1. Règle la broche LED_BUILTIN en sortie.

  // 2. Allume la LED avec le niveau HIGH.

}

void loop() {
  // Rien à répéter pour l'instant.
}
`,
    challenge: {
      title: 'Éteins-la après une seconde',
      brief: "Modifie le code pour que la LED s’allume au démarrage, puis s’éteigne après 1 seconde. Indice : 1 seconde = 1000 millisecondes.",
      hint: "Ajoute delay(1000); puis digitalWrite(LED_BUILTIN, LOW); à la suite dans setup()."
    },
    quiz: [
      {
        question: 'Combien de fois la fonction setup() s’exécute-t-elle ?',
        options: ['Une seule fois, au démarrage', 'En boucle, sans fin', 'Deux fois par seconde'],
        answer: 0,
        explanation: 'setup() sert à préparer le montage. Elle ne s’exécute qu’une fois, juste après la mise sous tension ou la réinitialisation.'
      },
      {
        question: 'Quelle instruction allume une LED reliée à une broche configurée en sortie ?',
        options: ['digitalWrite(broche, LOW);', 'digitalWrite(broche, HIGH);', 'pinMode(broche, OUTPUT);'],
        answer: 1,
        explanation: 'HIGH envoie 5 V sur la broche : la LED s’allume. pinMode() sert seulement à configurer la broche.'
      }
    ]
  },
  {
    slug: 'faire-clignoter-la-led',
    number: 2,
    title: 'Faire clignoter la LED intégrée',
    summary: 'Donne vie à ton programme avec delay() et la boucle loop().',
    duration: 6,
    objectives: [
      'Utiliser loop() pour répéter des instructions',
      'Marquer une pause avec delay()',
      'Prévoir l’ordre des instructions dans le temps'
    ],
    preset: 'blink',
    blocks: [
      { type: 'p', text: "Un programme qui ne fait rien après le démarrage, c’est un peu comme une lampe sans interrupteur. Avec `loop()`, ton programme peut répéter une série d’actions : allumer, attendre, éteindre, attendre… et recommencer." },
      { type: 'h', text: 'delay() : mettre le programme en pause' },
      { type: 'p', text: "La fonction `delay(1000)` arrête le programme pendant 1000 millisecondes, soit 1 seconde. Pendant cette pause, l’Arduino ne fait rien d’autre : il attend." },
      { type: 'steps', items: [
        "setup() configure la broche 13 en sortie.",
        "loop() envoie HIGH : la LED s’allume.",
        "delay(1000) attend une seconde.",
        "loop() envoie LOW : la LED s’éteint.",
        "delay(1000) attend encore une seconde, puis loop() recommence."
      ] },
      { type: 'tip', tone: 'astuce', title: 'Un clignotement réussi', text: "Il faut toujours un delay() après HIGH et un delay() après LOW. Sans pause, la LED change d’état trop vite pour que l’œil le voie." }
    ],
    solutionCode: `void setup() {
  pinMode(LED_BUILTIN, OUTPUT);
}

void loop() {
  digitalWrite(LED_BUILTIN, HIGH); // Allumée
  delay(1000);                     // Pendant 1 seconde
  digitalWrite(LED_BUILTIN, LOW);  // Éteinte
  delay(1000);                     // Pendant 1 seconde
}
`,
    starterCode: `void setup() {
  pinMode(LED_BUILTIN, OUTPUT);
}

void loop() {
  digitalWrite(LED_BUILTIN, HIGH);
  // 1. Ajoute une pause de 1 seconde.

  digitalWrite(LED_BUILTIN, LOW);
  // 2. Ajoute une autre pause de 1 seconde.

}
`,
    challenge: {
      title: 'Un clignotement plus rapide',
      brief: "Fais clignoter la LED quatre fois par seconde : elle doit rester allumée 250 ms, puis éteinte 250 ms.",
      hint: "Remplace les deux delay(1000) par delay(250)."
    },
    quiz: [
      {
        question: 'Que fait l’instruction delay(500) ?',
        options: ['Allume la LED pendant 500 secondes', 'Met le programme en pause pendant 500 millisecondes', 'Répète loop() 500 fois'],
        answer: 1,
        explanation: 'delay() prend une durée en millisecondes. 500 ms correspondent à une demi-seconde.'
      },
      {
        question: 'Dans quel ordre la LED clignote-t-elle avec le code de la leçon ?',
        options: ['Allumée 1 s, éteinte 1 s, puis on recommence', 'Allumée 2 s, éteinte 2 s, puis on recommence', 'Allumée puis éteinte une seule fois'],
        answer: 0,
        explanation: 'loop() se répète sans fin : la LED est allumée pendant 1000 ms, éteinte pendant 1000 ms, puis le cycle recommence.'
      }
    ]
  },
  {
    slug: 'moniteur-serie',
    number: 3,
    title: 'Faire parler ton programme',
    summary: 'Affiche des messages et des calculs dans le moniteur série pour comprendre ce que fait ton code.',
    duration: 6,
    objectives: [
      'Démarrer la liaison série avec Serial.begin()',
      'Distinguer Serial.print() et Serial.println()',
      'Lire le moniteur série pour vérifier un programme'
    ],
    preset: 'serial',
    blocks: [
      { type: 'p', text: "Quand un programme ne fait pas ce que tu attends, la première question à poser est : « Que se passe-t-il vraiment ? ». Le moniteur série est ta fenêtre sur l’intérieur du programme : il affiche les messages que tu lui envoies." },
      { type: 'h', text: 'Démarrer la liaison' },
      { type: 'p', text: "Dans `setup()`, `Serial.begin(9600)` ouvre la communication entre la carte et ton ordinateur, à la vitesse de 9600 bits par seconde. Cette ligne doit être appelée avant tout envoi de message." },
      { type: 'h', text: 'print ou println ?' },
      { type: 'list', items: [
        "`Serial.print()` affiche un texte ou une valeur, puis reste sur la même ligne.",
        "`Serial.println()` affiche la même chose, puis revient à la ligne suivante."
      ] },
      { type: 'p', text: "On peut afficher du texte entre guillemets, un nombre, ou le résultat d’un calcul. Pour présenter une valeur, on combine souvent un `print()` pour le libellé et un `println()` pour la valeur." },
      { type: 'tip', tone: 'astuce', title: 'Dans le simulateur', text: "Le moniteur série se trouve sous le montage. Tu peux aussi l’utiliser pour afficher la valeur d’un capteur dans les prochaines leçons." }
    ],
    solutionCode: `void setup() {
  Serial.begin(9600);
  Serial.println("Bonjour, Arduino !");
  Serial.print("2 + 3 = ");
  Serial.println(2 + 3);
}

void loop() {
  delay(1000);
  Serial.println("Le programme tourne...");
}
`,
    starterCode: `void setup() {
  // 1. Démarre la liaison série à 9600 bauds.

  // 2. Affiche "Bonjour, Arduino !" puis reviens à la ligne.

  Serial.print("2 + 3 = ");
  // 3. Affiche le résultat de 2 + 3.

}

void loop() {
  delay(1000);
  Serial.println("Le programme tourne...");
}
`,
    challenge: {
      title: 'Compte jusqu’à cinq',
      brief: "Dans setup(), affiche les nombres de 1 à 5, chacun sur sa propre ligne, avec une boucle for.",
      hint: "for (int i = 1; i <= 5; i++) { Serial.println(i); }"
    },
    quiz: [
      {
        question: 'Quelle est la différence entre Serial.print() et Serial.println() ?',
        options: ['println() revient à la ligne après l’affichage', 'print() n’affiche que des nombres', 'println() éteint la carte'],
        answer: 0,
        explanation: 'Les deux affichent la même chose, mais println() ajoute un retour à la ligne.'
      },
      {
        question: 'Où faut-il placer Serial.begin(9600) ?',
        options: ['Dans loop(), après chaque delay()', 'Dans setup(), avant les messages', 'Nulle part : la liaison est automatique'],
        answer: 1,
        explanation: 'On ouvre la liaison une seule fois, dans setup(), avant d’envoyer le premier message.'
      }
    ]
  },
  {
    slug: 'allumer-une-led-externe',
    number: 4,
    title: 'Allumer une LED externe',
    summary: 'Sors du circuit imprimé : câble une LED sur la broche 8 et pilote-la avec une constante.',
    duration: 7,
    objectives: [
      'Relier une LED externe à une broche numérique',
      'Comprendre le rôle de la résistance de protection',
      'Rendre le code plus lisible avec une constante'
    ],
    preset: 'led',
    blocks: [
      { type: 'p', text: "La LED intégrée, c’est pratique pour commencer. Mais très vite, on veut allumer une LED bien visible, placée où l’on veut. Pour cela, on la branche sur une broche numérique libre, par exemple la broche 8." },
      { type: 'h', text: 'Un montage en trois elements' },
      { type: 'list', items: [
        "La **broche 8** envoie le courant quand elle est à HIGH.",
        "La **résistance** (environ 220 Ω) limite le courant pour protéger la LED.",
        "La **LED** s’allume quand le courant la traverse, puis retourne à la masse (GND)."
      ] },
      { type: 'tip', tone: 'attention', title: 'Le sens compte', text: "Une LED a un sens. La patte la plus longue est l’anode (+), côté broche. La patte la plus courte est la cathode (−), côté résistance puis GND. Dans le simulateur, le câblage est déjà fait pour toi." },
      { type: 'h', text: 'Une constante pour s’y retrouver' },
      { type: 'p', text: "Écrire `const int PIN_LED = 8;` en haut du programme donne un nom à la broche. Si tu changes de broche plus tard, tu ne modifies qu’une seule ligne. `const` signifie que la valeur ne changera pas pendant l’exécution." },
      { type: 'p', text: "Le reste ressemble à la leçon précédente : `pinMode(PIN_LED, OUTPUT)` dans `setup()`, puis `digitalWrite()` dans `loop()`." }
    ],
    solutionCode: `const int PIN_LED = 8;

void setup() {
  pinMode(PIN_LED, OUTPUT);
}

void loop() {
  digitalWrite(PIN_LED, HIGH); // La LED s'allume
  delay(500);
  digitalWrite(PIN_LED, LOW);  // La LED s'éteint
  delay(500);
}
`,
    starterCode: `const int PIN_LED = 8;

void setup() {
  pinMode(PIN_LED, OUTPUT);
}

void loop() {
  // 1. Allume la LED externe.

  delay(500);
  // 2. Éteins la LED externe.

  delay(500);
}
`,
    challenge: {
      title: 'Deux temps, trois états',
      brief: "Fais clignoter la LED deux fois plus lentement, puis ajoute un court clignotement rapide après chaque cycle lent.",
      hint: "Remplace les delay(500) par delay(900), puis ajoute deux petits cycles avec delay(100)."
    },
    quiz: [
      {
        question: 'À quoi sert la résistance placée en série avec la LED ?',
        options: ['À limiter le courant qui traverse la LED', 'À augmenter la vitesse du programme', 'À stocker le code du programme'],
        answer: 0,
        explanation: 'Sans résistance, le courant serait trop fort et pourrait abîmer la LED ou la broche de la carte.'
      },
      {
        question: 'Pourquoi écrire const int PIN_LED = 8; plutôt que 8 directement dans digitalWrite() ?',
        options: ['Parce que digitalWrite() refuse les nombres', 'Pour nommer la broche et rendre le code plus facile à modifier', 'Pour empêcher la LED de clignoter'],
        answer: 1,
        explanation: 'La constante rend le code plus lisible. Changer la broche ne demande alors qu’une seule modification.'
      }
    ]
  },
  {
    slug: 'lire-un-bouton',
    number: 5,
    title: 'Lire un bouton poussoir',
    summary: 'Transforme ton montage en vrai montage interactif : la LED s’allume quand tu appuies.',
    duration: 8,
    objectives: [
      'Configurer une entrée avec INPUT_PULLUP',
      'Lire l’état d’un bouton avec digitalRead()',
      'Réagir avec une condition if / else'
    ],
    preset: 'button',
    blocks: [
      { type: 'p', text: "Jusqu’ici, la carte parlait toute seule. Maintenant, elle va écouter. Un bouton poussoir laisse passer le courant quand on appuie dessus : la carte peut donc savoir si tu appuies ou non." },
      { type: 'h', text: 'INPUT_PULLUP : le repos à HIGH' },
      { type: 'p', text: "Avec `pinMode(PIN_BOUTON, INPUT_PULLUP)`, la carte active une résistance interne qui maintient la broche à HIGH quand le bouton est relâché. Quand on appuie, le bouton relie la broche à la masse : elle passe à LOW." },
      { type: 'tip', tone: 'attention', title: 'Attention à l’inversion', text: "Avec INPUT_PULLUP, un bouton appuyé donne LOW, pas HIGH. C’est souvent surprenant au début, mais c’est très pratique : pas besoin de résistance externe." },
      { type: 'h', text: 'if / else : choisir quoi faire' },
      { type: 'p', text: "`digitalRead(PIN_BOUTON)` renvoie HIGH ou LOW. On stocke cette valeur dans une variable, puis on la compare avec `==` (attention : deux signes égal pour comparer)." },
      { type: 'syntax', title: 'Structure conditionnelle', code: `if (etat == LOW) {
  // bouton appuyé
} else {
  // bouton relâché
}`, caption: 'Les accolades délimitent les instructions de chaque cas.' },
      { type: 'p', text: "Dans la boucle, on ajoute un petit `delay(50)` pour ne pas lire le bouton des milliers de fois par seconde. C’est largement assez rapide pour un doigt humain." }
    ],
    solutionCode: `const int PIN_BOUTON = 2;
const int PIN_LED = 8;

void setup() {
  pinMode(PIN_BOUTON, INPUT_PULLUP); // Repos à HIGH
  pinMode(PIN_LED, OUTPUT);
  Serial.begin(9600);
}

void loop() {
  int etat = digitalRead(PIN_BOUTON);

  if (etat == LOW) {                // Bouton appuyé
    digitalWrite(PIN_LED, HIGH);
    Serial.println("Bouton appuye !");
  } else {                          // Bouton relâché
    digitalWrite(PIN_LED, LOW);
  }

  delay(50);
}
`,
    starterCode: `const int PIN_BOUTON = 2;
const int PIN_LED = 8;

void setup() {
  pinMode(PIN_BOUTON, INPUT_PULLUP);
  pinMode(PIN_LED, OUTPUT);
  Serial.begin(9600);
}

void loop() {
  int etat = digitalRead(PIN_BOUTON);

  // 1. Si etat vaut LOW, allume la LED.
  // 2. Sinon, éteins la LED.

  delay(50);
}
`,
    challenge: {
      title: 'Un bouton… ou un interrupteur ?',
      brief: "Fais en sorte que chaque appui allume la LED, et que la LED reste allumée quand tu relâches le bouton. Un second appui l’éteint.",
      hint: "Mémorise l’état de la LED dans une variable booléenne. Quand le bouton passe de HIGH à LOW, inverse cette variable avec !."
    },
    quiz: [
      {
        question: 'Avec INPUT_PULLUP, quelle valeur digitalRead() renvoie-t-il quand le bouton est appuyé ?',
        options: ['HIGH', 'LOW', '1023'],
        answer: 1,
        explanation: 'Le bouton appuyé relie la broche à la masse : la lecture vaut LOW.'
      },
      {
        question: 'Pourquoi utilise-t-on == dans if (etat == LOW) ?',
        options: ['Pour comparer deux valeurs', 'Pour affecter une valeur à etat', 'Pour déclarer une variable'],
        answer: 0,
        explanation: '== compare. Le signe = seul sert à affecter une valeur, par exemple etat = LOW;.'
      }
    ]
  },
  {
    slug: 'feu-de-circulation',
    number: 6,
    title: 'Construire un feu de circulation',
    summary: 'Pilote trois LEDs et regroupe les actions dans une fonction pour un code propre.',
    duration: 9,
    objectives: [
      'Piloter plusieurs sorties dans un même programme',
      'Créer et appeler une fonction personnalisée',
      'Organiser une séquence dans le temps'
    ],
    preset: 'traffic',
    blocks: [
      { type: 'p', text: "Un feu de circulation, c’est trois LEDs et un ordre strict : rouge, puis vert, puis orange, puis on recommence. C’est le projet idéal pour apprendre à organiser un programme qui devient un peu long." },
      { type: 'h', text: 'Écrire une fonction maison' },
      { type: 'p', text: "À chaque changement de couleur, il faut éteindre les trois LEDs avant d’allumer la suivante. Plutôt que de recopier ces trois lignes, on les regroupe dans une fonction `toutEteindre()`." },
      { type: 'syntax', title: 'Une fonction personnalisée', code: `void toutEteindre() {
  digitalWrite(ROUGE, LOW);
  digitalWrite(ORANGE, LOW);
  digitalWrite(VERT, LOW);
}`, caption: 'void signifie que la fonction ne renvoie rien. On l’appelle avec toutEteindre();' },
      { type: 'h', text: 'La séquence du feu' },
      { type: 'steps', items: [
        "Rouge allumé pendant 3 secondes (3000 ms).",
        "Vert allumé pendant 2 secondes (2000 ms).",
        "Orange allumé pendant 1 seconde (1000 ms).",
        "On recommence depuis le début."
      ] },
      { type: 'tip', tone: 'astuce', title: 'Les broches PWM', text: "Les broches 9, 10 et 11 sont marquées d’un petit ~ sur la carte : ce sont des broches PWM. Elles servent ici comme des sorties normales, et nous les réutiliserons pour doser la lumière." }
    ],
    solutionCode: `const int ROUGE = 9;
const int ORANGE = 10;
const int VERT = 11;

void toutEteindre() {
  digitalWrite(ROUGE, LOW);
  digitalWrite(ORANGE, LOW);
  digitalWrite(VERT, LOW);
}

void setup() {
  pinMode(ROUGE, OUTPUT);
  pinMode(ORANGE, OUTPUT);
  pinMode(VERT, OUTPUT);
}

void loop() {
  toutEteindre();
  digitalWrite(ROUGE, HIGH);
  delay(3000);

  toutEteindre();
  digitalWrite(VERT, HIGH);
  delay(2000);

  toutEteindre();
  digitalWrite(ORANGE, HIGH);
  delay(1000);
}
`,
    starterCode: `const int ROUGE = 9;
const int ORANGE = 10;
const int VERT = 11;

void toutEteindre() {
  digitalWrite(ROUGE, LOW);
  digitalWrite(ORANGE, LOW);
  digitalWrite(VERT, LOW);
}

void setup() {
  pinMode(ROUGE, OUTPUT);
  pinMode(ORANGE, OUTPUT);
  pinMode(VERT, OUTPUT);
}

void loop() {
  toutEteindre();
  digitalWrite(ROUGE, HIGH);
  delay(3000);

  // 1. Éteins tout, puis allume le VERT pendant 2 secondes.

  // 2. Éteins tout, puis allume l'ORANGE pendant 1 seconde.

}
`,
    challenge: {
      title: 'Un vert qui clignote',
      brief: "Avant de passer à l’orange, fais clignoter la LED verte trois fois (300 ms allumée, 300 ms éteinte).",
      hint: "Ajoute une boucle for (int i = 0; i < 3; i++) qui alterne digitalWrite(VERT, LOW), delay(300), digitalWrite(VERT, HIGH), delay(300) après les 2 secondes de vert."
    },
    quiz: [
      {
        question: 'À quoi sert la fonction toutEteindre() ?',
        options: ['À éteindre les trois LEDs sans recopier le code', 'À éteindre la carte Arduino', 'À attendre trois secondes'],
        answer: 0,
        explanation: 'La fonction regroupe les trois instructions d’extinction. On peut l’appeler autant de fois que nécessaire.'
      },
      {
        question: 'Quelle est la durée totale d’un cycle complet du feu ?',
        options: ['3 secondes', '6 secondes', '10 secondes'],
        answer: 1,
        explanation: '3 s de rouge + 2 s de vert + 1 s d’orange = 6 secondes.'
      }
    ]
  },
  {
    slug: 'dosage-de-lumiere',
    number: 7,
    title: 'Doser la lumière avec le PWM',
    summary: 'Passe du tout-ou-rien à 256 niveaux de luminosité avec analogWrite().',
    duration: 8,
    objectives: [
      'Comprendre le principe de la modulation de largeur d’impulsion (PWM)',
      'Utiliser analogWrite() sur une broche PWM',
      'Créer un fondu avec une boucle for'
    ],
    preset: 'pwm',
    blocks: [
      { type: 'p', text: "Avec `digitalWrite()`, une LED est soit complètement allumée, soit complètement éteinte. Impossible de la rendre plus ou moins brillante. Pour cela, on utilise le PWM : la carte allume et éteint la broche très vite, et on règle la proportion du temps où elle est allumée." },
      { type: 'h', text: 'analogWrite() : de 0 à 255' },
      { type: 'p', text: "`analogWrite(PIN_LED, 128)` produit une luminosité moyenne. La valeur va de 0 (toujours éteint) à 255 (toujours allumé). Sur une Arduino Uno, les broches PWM sont 3, 5, 6, 9, 10 et 11 (repérées par un ~). Ici, la LED est sur la broche 9." },
      { type: 'tip', tone: 'attention', title: 'PWM, pas vraiment analogique', text: "Le signal reste numérique : il est soit à 0 V, soit à 5 V. C’est la rapidité du clignotement qui donne l’impression d’une lumière continue, plus ou moins forte." },
      { type: 'h', text: 'Un fondu avec une boucle for' },
      { type: 'p', text: "Pour augmenter la luminosité progressivement, on répète `analogWrite()` avec des valeurs de plus en plus grandes. La boucle `for (int l = 0; l <= 255; l += 5)` fait exactement cela. Un petit `delay(30)` entre chaque étape permet à l’œil de voir le fondu." },
      { type: 'p', text: "Pour redescendre, on écrit une seconde boucle qui part de 255 et retire 5 à chaque tour. Les deux boucles forment un effet « respiration »." }
    ],
    solutionCode: `const int PIN_LED = 9; // Broche PWM (marquée ~ sur la carte)

void setup() {
  pinMode(PIN_LED, OUTPUT);
}

void loop() {
  // La LED monte doucement en luminosité
  for (int l = 0; l <= 255; l += 5) {
    analogWrite(PIN_LED, l);
    delay(30);
  }

  // Puis elle redescend
  for (int l = 255; l >= 0; l -= 5) {
    analogWrite(PIN_LED, l);
    delay(30);
  }
}
`,
    starterCode: `const int PIN_LED = 9; // Broche PWM

void setup() {
  pinMode(PIN_LED, OUTPUT);
}

void loop() {
  // 1. Fais monter la luminosité de 0 à 255 par pas de 5.
  //    Utilise une boucle for, analogWrite() et delay(30).

  analogWrite(PIN_LED, 255);
  delay(100);

  // 2. Fais redescendre la luminosité de 255 à 0.

}
`,
    challenge: {
      title: 'Respiration express',
      brief: "Le fondu complet (montée + descente) dure environ 3 secondes. Réduis les délais pour qu’il dure environ 2 secondes, sans changer les pas de 5.",
      hint: "Il y a 52 étapes par fondu, soit 104 au total. Pour environ 2 secondes, essaie delay(20)."
    },
    quiz: [
      {
        question: 'Quelle plage de valeurs analogWrite() accepte-t-il ?',
        options: ['De 0 à 5', 'De 0 à 255', 'De 0 à 1023'],
        answer: 1,
        explanation: 'Le PWM est réglé sur 8 bits, soit 256 niveaux : de 0 à 255. Les valeurs 0 à 1023 concernent analogRead().'
      },
      {
        question: 'Sur quelles broches peut-on utiliser analogWrite() sur une Arduino Uno ?',
        options: ['Toutes les broches numériques', 'Les broches 3, 5, 6, 9, 10 et 11', 'Uniquement A0 à A5'],
        answer: 1,
        explanation: 'Seules les broches marquées ~ (3, 5, 6, 9, 10, 11) savent générer un signal PWM.'
      }
    ]
  },
  {
    slug: 'lire-un-potentiometre',
    number: 8,
    title: 'Lire un potentiomètre',
    summary: 'Tourne un bouton, lis une valeur analogique et transforme-la en luminosité avec map().',
    duration: 8,
    objectives: [
      'Lire une tension variable avec analogRead()',
      'Convertir une plage de valeurs avec map()',
      'Afficher une valeur dans le moniteur série'
    ],
    preset: 'potentiometer',
    blocks: [
      { type: 'p', text: "Un potentiomètre est une résistance réglable : plus tu tournes le bouton, plus la tension lue par la carte change. C’est le capteur analogique le plus simple, et il est parfait pour piloter une luminosité." },
      { type: 'h', text: 'analogRead() : de 0 à 1023' },
      { type: 'p', text: "`analogRead(A0)` lit la tension présente sur la broche A0 et la convertit en un nombre entier entre 0 et 1023. 0 correspond à 0 V, 1023 à 5 V. Pour la carte, A0 est une entrée : inutile d’appeler `pinMode()`." },
      { type: 'h', text: 'map() : changer d’échelle' },
      { type: 'p', text: "La lecture donne une valeur entre 0 et 1023, mais `analogWrite()` attend une valeur entre 0 et 255. La fonction `map()` fait la conversion :" },
      { type: 'syntax', title: 'Changer d’échelle', code: `int luminosite = map(valeur, 0, 1023, 0, 255);`, caption: 'map(valeur, début_source, fin_source, début_cible, fin_cible)' },
      { type: 'p', text: "Quand le potentiomètre est au minimum, la LED est éteinte. Au maximum, elle brille à fond. Entre les deux, la luminosité varie progressivement." },
      { type: 'tip', tone: 'astuce', title: 'Observe les valeurs', text: "Le code affiche la lecture et la luminosité dans le moniteur série toutes les 150 ms. Bouge le curseur du potentiomètre dans le simulateur et regarde les nombres changer." }
    ],
    solutionCode: `const int PIN_POT = A0;
const int PIN_LED = 9;

void setup() {
  Serial.begin(9600);
  pinMode(PIN_LED, OUTPUT);
}

void loop() {
  int valeur = analogRead(PIN_POT);       // De 0 à 1023
  int luminosite = map(valeur, 0, 1023, 0, 255);
  analogWrite(PIN_LED, luminosite);

  Serial.print("Potentiometre : ");
  Serial.print(valeur);
  Serial.print("  |  LED : ");
  Serial.println(luminosite);

  delay(150);
}
`,
    starterCode: `const int PIN_POT = A0;
const int PIN_LED = 9;

void setup() {
  Serial.begin(9600);
  pinMode(PIN_LED, OUTPUT);
}

void loop() {
  int valeur = analogRead(PIN_POT);

  // 1. Convertis valeur (0-1023) en luminosite (0-255) avec map().

  // 2. Envoie luminosite à la LED avec analogWrite().

  Serial.print("Potentiometre : ");
  Serial.println(valeur);
  delay(150);
}
`,
    challenge: {
      title: 'Un pourcentage, c’est plus clair',
      brief: "En plus de la luminosité, affiche dans le moniteur série la position du potentiomètre en pourcentage (0 à 100 %).",
      hint: "int pourcentage = map(valeur, 0, 1023, 0, 100); puis affiche-le avec Serial.print() et Serial.println()."
    },
    quiz: [
      {
        question: 'Quelles valeurs analogRead(A0) peut-il renvoyer ?',
        options: ['De 0 à 255', 'De 0 à 1023', 'Seulement 0 ou 1'],
        answer: 1,
        explanation: 'Le convertisseur analogique-numérique de l’Arduino Uno est sur 10 bits : 1024 valeurs possibles, de 0 à 1023.'
      },
      {
        question: 'Que fait map(valeur, 0, 1023, 0, 255) ?',
        options: ['Allume la LED à 255', 'Convertit une valeur de la plage 0–1023 vers la plage 0–255', 'Lit la broche A0'],
        answer: 1,
        explanation: 'map() met une valeur à l’échelle. Une lecture de 1023 devient 255, une lecture de 0 reste 0.'
      }
    ]
  },
  {
    slug: 'veilleuse-automatique',
    number: 9,
    title: 'Créer une veilleuse automatique',
    summary: 'Utilise une photorésistance pour allumer la LED dès qu’il fait sombre.',
    duration: 8,
    objectives: [
      'Lire un capteur de lumière sur une broche analogique',
      'Prendre une décision avec un seuil et if / else',
      'Comprendre qu’un capteur analogique renvoie toujours une plage de valeurs'
    ],
    preset: 'nightlight',
    blocks: [
      { type: 'p', text: "Une veilleuse automatique s’allume quand la pièce devient sombre, et s’éteint quand le jour revient. Pour cela, il faut un capteur de lumière : ici, une photorésistance branchée sur la broche A1." },
      { type: 'h', text: 'Plus il fait clair, plus la valeur monte' },
      { type: 'p', text: "La photorésistance change de résistance selon la lumière reçue. Le montage la transforme en tension, que `analogRead(A1)` convertit en nombre entre 0 et 1023. Dans notre simulateur, plus tu augmentes la luminosité, plus la valeur est grande." },
      { type: 'h', text: 'Choisir un seuil' },
      { type: 'p', text: "On fixe une limite, par exemple `const int SEUIL = 350;`. Si la lecture est inférieure au seuil, il fait sombre : on allume la LED. Sinon, il fait assez clair : on l’éteint." },
      { type: 'syntax', title: 'Décider avec un seuil', code: `if (lumiere < SEUIL) {
  digitalWrite(PIN_LED, HIGH); // sombre
} else {
  digitalWrite(PIN_LED, LOW);  // clair
}` },
      { type: 'tip', tone: 'astuce', title: 'Essaie dans le simulateur', text: "Lance le programme, puis fais glisser le curseur « Lumière ambiante » sous 35 %. La LED doit s’allumer et le moniteur série afficher « Nuit ». Remonte au-dessus de 35 % : elle s’éteint." }
    ],
    solutionCode: `const int PIN_LUMIERE = A1;
const int PIN_LED = 8;
const int SEUIL = 350; // Environ 35 % de luminosite

void setup() {
  pinMode(PIN_LED, OUTPUT);
  Serial.begin(9600);
}

void loop() {
  int lumiere = analogRead(PIN_LUMIERE);

  if (lumiere < SEUIL) {
    digitalWrite(PIN_LED, HIGH); // Sombre : la veilleuse s'allume
    Serial.println("Nuit : veilleuse allumee");
  } else {
    digitalWrite(PIN_LED, LOW);  // Clair : la veilleuse s'eteint
    Serial.println("Jour : veilleuse eteinte");
  }

  delay(500);
}
`,
    starterCode: `const int PIN_LUMIERE = A1;
const int PIN_LED = 8;
const int SEUIL = 350;

void setup() {
  pinMode(PIN_LED, OUTPUT);
  Serial.begin(9600);
}

void loop() {
  int lumiere = analogRead(PIN_LUMIERE);

  // 1. Si lumiere est inferieure a SEUIL, allume la LED.
  // 2. Sinon, eteins la LED.

  Serial.print("Lumiere : ");
  Serial.println(lumiere);
  delay(500);
}
`,
    challenge: {
      title: 'Deux fois plus prudent',
      brief: "Fais en sorte que la LED ne s’allume que si la lumière reste sombre pendant deux lectures consécutives. Une seule lecture sombre ne doit pas suffire.",
      hint: "Crée une variable int sombreDepuis = 0; avant loop(). Si lumiere < SEUIL, incrémente-la ; sinon remets-la à 0. Allume la LED seulement quand sombreDepuis >= 2."
    },
    quiz: [
      {
        question: 'Que renvoie analogRead(A1) quand la pièce est très lumineuse ?',
        options: ['Une valeur proche de 0', 'Une valeur proche de 1023', 'Toujours exactement 500'],
        answer: 1,
        explanation: 'Dans ce montage, plus la lumière augmente, plus la tension lue augmente. Une pièce très claire donne donc une valeur proche de 1023.'
      },
      {
        question: 'Avec SEUIL = 350, quand la LED s’allume-t-elle ?',
        options: ['Quand lumiere est strictement inférieure à 350', 'Quand lumiere est supérieure à 350', 'Quand lumiere vaut exactement 350'],
        answer: 0,
        explanation: 'L’opérateur < signifie « strictement inférieur à ». En dessous de 350, on considère qu’il fait sombre.'
      }
    ]
  },
  {
    slug: 'jouer-une-melodie',
    number: 10,
    title: 'Jouer une mélodie avec un buzzer',
    summary: 'Range des notes dans un tableau et fais-les chanter avec tone() et une boucle for.',
    duration: 9,
    objectives: [
      'Utiliser tone() et noTone() pour piloter un buzzer',
      'Stocker plusieurs valeurs dans un tableau',
      'Parcourir un tableau avec une boucle for'
    ],
    preset: 'melody',
    blocks: [
      { type: 'p', text: "Un buzzer piézoélectrique transforme un signal électrique en son. La fonction `tone(broche, frequence)` envoie sur la broche un signal carré à la fréquence choisie : plus la fréquence est élevée, plus le son est aigu." },
      { type: 'h', text: 'Des notes et des durées' },
      { type: 'p', text: "On peut nommer quelques notes avec des constantes : `DO4 = 262` Hz, `RE4 = 294` Hz, `MI4 = 330` Hz… Puis on range la mélodie dans un tableau : `int melodie[] = { DO4, RE4, MI4, ... };`. Un tableau est une liste ordonnée de valeurs, accessibles par leur position (indice)." },
      { type: 'tip', tone: 'attention', title: 'Le premier indice est 0', text: "melodie[0] est la première note, melodie[1] la deuxième, et ainsi de suite. La dernière note d’un tableau de 8 éléments est melodie[7]." },
      { type: 'h', text: 'La boucle qui joue les notes' },
      { type: 'p', text: "Pour chaque note, on appelle `tone(PIN_BUZZER, melodie[i], durees[i])`, puis on attend la durée de la note avec `delay()`. Le paramètre `durees[i]` dans tone() arrête automatiquement le son au bout de cette durée." },
      { type: 'p', text: "`noTone(PIN_BUZZER)` coupe ensuite le son. Une pause de 2000 ms sépare chaque répétition de la mélodie." }
    ],
    solutionCode: `const int PIN_BUZZER = 8;

// Quelques notes de musique (en hertz)
const int DO4 = 262;
const int RE4 = 294;
const int MI4 = 330;
const int SOL4 = 392;
const int DO5 = 523;

int melodie[] = { DO4, RE4, MI4, SOL4, DO5, SOL4, MI4, DO4 };
int durees[] = { 300, 300, 300, 400, 600, 400, 300, 500 };
int nombreDeNotes = 8;

void setup() {
  pinMode(PIN_BUZZER, OUTPUT);
  Serial.begin(9600);
}

void loop() {
  Serial.println("Melodie en cours...");
  for (int i = 0; i < nombreDeNotes; i++) {
    tone(PIN_BUZZER, melodie[i], durees[i]);
    delay(durees[i] + 80); // Un petit silence entre les notes
  }
  noTone(PIN_BUZZER);
  delay(2000);
}
`,
    starterCode: `const int PIN_BUZZER = 8;

const int DO4 = 262;
const int RE4 = 294;
const int MI4 = 330;
const int SOL4 = 392;
const int DO5 = 523;

int melodie[] = { DO4, RE4, MI4, SOL4, DO5, SOL4, MI4, DO4 };
int durees[] = { 300, 300, 300, 400, 600, 400, 300, 500 };
int nombreDeNotes = 8;

void setup() {
  pinMode(PIN_BUZZER, OUTPUT);
  Serial.begin(9600);
}

void loop() {
  Serial.println("Melodie en cours...");
  // 1. Parcours les notes avec une boucle for.
  // 2. Joue chaque note avec tone() et attends sa duree + 80 ms.

  noTone(PIN_BUZZER);
  delay(2000);
}
`,
    challenge: {
      title: 'Accélère le tempo',
      brief: "Joue la même mélodie deux fois plus vite, sans modifier les tableaux melodie[] et durees[]. Indice : les durées passées à tone() et à delay() peuvent être calculées.",
      hint: "Crée int duree = durees[i] / 2; puis appelle tone(PIN_BUZZER, melodie[i], duree); et delay(duree + 40);"
    },
    quiz: [
      {
        question: 'Que fait tone(8, 440) ?',
        options: ['Allume la LED sur la broche 8', 'Envoie sur la broche 8 un signal de fréquence 440 Hz', 'Lit une note sur la broche A8'],
        answer: 1,
        explanation: 'tone() génère un signal carré à la fréquence demandée. 440 Hz correspond au la du diapason.'
      },
      {
        question: 'Dans un tableau de 8 éléments, quel est l’indice du dernier élément ?',
        options: ['8', '7', '1'],
        answer: 1,
        explanation: 'Les indices commencent à 0 : le dernier élément d’un tableau de 8 éléments est à l’indice 7.'
      }
    ]
  },
  {
    slug: 'commander-un-servomoteur',
    number: 11,
    title: 'Commander un servomoteur',
    summary: 'Attache un servo à la broche 9 et fais-le balayer de 0 à 180 degrés.',
    duration: 9,
    objectives: [
      'Déclarer un objet Servo et l’attacher à une broche',
      'Positionner le servo avec write() entre 0 et 180',
      'Utiliser une bibliothèque Arduino'
    ],
    preset: 'servo',
    blocks: [
      { type: 'p', text: "Un servomoteur tourne jusqu’à une position précise, puis s’y arrête. Contrairement à un moteur classique qui tourne en continu, un servo se commande par un angle : de 0 à 180 degrés pour les modèles courants. Parfait pour une barrière, une aiguille ou un petit bras robotisé." },
      { type: 'h', text: 'La bibliothèque Servo' },
      { type: 'p', text: "Pour piloter un servo, on utilise la bibliothèque `Servo`, déjà fournie avec Arduino. La ligne `#include <Servo.h>` l’importe dans le programme. On crée ensuite un objet : `Servo monServo;`." },
      { type: 'list', items: [
        "`monServo.attach(PIN_SERVO);` relie le servo à la broche 9. On l’appelle une seule fois, dans setup().",
        "`monServo.write(angle);` place le servo à l’angle voulu (0 à 180).",
        "`monServo.read();` renvoie la dernière position envoyée."
      ] },
      { type: 'h', text: 'Un balayage régulier' },
      { type: 'p', text: "Une boucle `for` fait passer l’angle de 0 à 180 par pas de 10. À chaque étape, `write()` déplace le servo et `delay(60)` lui laisse le temps d’arriver. Une seconde boucle le ramène de 180 à 0." },
      { type: 'tip', tone: 'astuce', title: 'Dans le simulateur', text: "Le bras du servo suit les ordres du programme. Regarde-le pivoter : chaque write() correspond à une nouvelle position." }
    ],
    solutionCode: `#include <Servo.h>

Servo monServo;
const int PIN_SERVO = 9;

void setup() {
  monServo.attach(PIN_SERVO);
  Serial.begin(9600);
}

void loop() {
  for (int angle = 0; angle <= 180; angle += 10) {
    monServo.write(angle);
    delay(60);
  }

  for (int angle = 180; angle >= 0; angle -= 10) {
    monServo.write(angle);
    delay(60);
  }

  Serial.print("Position du servo : ");
  Serial.println(monServo.read());
  delay(600);
}
`,
    starterCode: `#include <Servo.h>

Servo monServo;
const int PIN_SERVO = 9;

void setup() {
  // 1. Attache le servo à la broche PIN_SERVO.
  Serial.begin(9600);
}

void loop() {
  // 2. Fais balayer le servo de 0 à 180 degrés par pas de 10.
  //    Place le servo avec monServo.write(angle) puis attends 60 ms.

  // 3. Fais-le revenir de 180 à 0 degrés.

  Serial.print("Position du servo : ");
  Serial.println(monServo.read());
  delay(600);
}
`,
    challenge: {
      title: 'Un balayage plus doux',
      brief: "Fais balayer le servo de 0 à 180 degrés par pas de 1 degré, avec une pause de 15 ms entre chaque position.",
      hint: "Remplace angle += 10 par angle += 1, angle -= 10 par angle -= 1, et delay(60) par delay(15)."
    },
    quiz: [
      {
        question: 'Quelle plage d’angles monServo.write() accepte-t-il pour un servo standard ?',
        options: ['De 0 à 1023', 'De 0 à 180 degrés', 'De −90 à 90 degrés uniquement'],
        answer: 1,
        explanation: 'Un servo standard peut se positionner de 0 à 180 degrés. La bibliothèque limite les valeurs à cette plage.'
      },
      {
        question: 'Pourquoi monServo.attach(PIN_SERVO) est-il appelé dans setup() ?',
        options: ['Parce qu’il faut relier le servo une seule fois, au démarrage', 'Parce qu’il faut l’appeler à chaque boucle pour que le servo tourne', 'Pour éteindre le servo'],
        answer: 0,
        explanation: 'attach() relie le servo à sa broche. Une seule fois suffit avant d’envoyer des positions avec write().'
      }
    ]
  },
  {
    slug: 'afficher-sur-un-ecran-lcd',
    number: 12,
    title: 'Afficher un message sur un écran LCD',
    summary: 'Utilise un écran 16 × 2 et la bibliothèque LiquidCrystal_I2C pour afficher texte et compteur.',
    duration: 10,
    objectives: [
      'Initialiser un écran LCD I2C avec la bibliothèque LiquidCrystal_I2C',
      'Positionner le curseur avec setCursor()',
      'Afficher du texte et une valeur qui change'
    ],
    preset: 'lcd',
    blocks: [
      { type: 'p', text: "Un écran LCD 16 × 2 affiche deux lignes de 16 caractères. C’est le moyen le plus direct de donner une interface à ton montage : un message, une mesure, un compteur. Notre écran utilise une interface I2C : seulement quatre fils suffisent." },
      { type: 'h', text: 'Préparer l’écran' },
      { type: 'p', text: "On importe la bibliothèque avec `#include <LiquidCrystal_I2C.h>`, puis on crée l’objet : `LiquidCrystal_I2C lcd(0x27, 16, 2);`. Les trois nombres sont l’adresse I2C de l’écran (0x27), le nombre de colonnes (16) et le nombre de lignes (2)." },
      { type: 'p', text: "Dans `setup()`, `lcd.init()` initialise l’écran et `lcd.backlight()` allume le rétroéclairage." },
      { type: 'h', text: 'Écrire au bon endroit' },
      { type: 'list', items: [
        "`lcd.setCursor(colonne, ligne)` place le curseur. Les colonnes vont de 0 à 15, les lignes de 0 à 1.",
        "`lcd.print()` écrit à partir du curseur, puis avance d’un caractère par symbole affiché.",
        "`lcd.clear()` efface tout l’écran et replace le curseur en haut à gauche."
      ] },
      { type: 'tip', tone: 'attention', title: 'Effacer les vieux caractères', text: "Quand un nombre raccourcit (par exemple 100 → 99), un chiffre ancien peut rester affiché. On ajoute donc quelques espaces après la valeur pour nettoyer la ligne." },
      { type: 'p', text: "Dans `loop()`, on réécrit la deuxième ligne à chaque seconde avec un compteur qui augmente. L’écran devient une petite interface vivante." }
    ],
    solutionCode: `#include <Wire.h>
#include <LiquidCrystal_I2C.h>

LiquidCrystal_I2C lcd(0x27, 16, 2);
int compteur = 0;

void setup() {
  lcd.init();
  lcd.backlight();
  lcd.setCursor(0, 0);
  lcd.print("Bricode dit :");
  lcd.setCursor(0, 1);
  lcd.print("Bonjour !");
  Serial.begin(9600);
  Serial.println("Ecran LCD pret.");
}

void loop() {
  lcd.setCursor(0, 1);
  lcd.print("Compteur : ");
  lcd.print(compteur);
  lcd.print("  "); // Efface les anciens chiffres
  compteur = compteur + 1;
  delay(1000);
}
`,
    starterCode: `#include <Wire.h>
#include <LiquidCrystal_I2C.h>

LiquidCrystal_I2C lcd(0x27, 16, 2);
int compteur = 0;

void setup() {
  lcd.init();
  lcd.backlight();
  // 1. Affiche "Bricode dit :" sur la premiere ligne.
  // 2. Affiche "Bonjour !" sur la deuxieme ligne.
  Serial.begin(9600);
  Serial.println("Ecran LCD pret.");
}

void loop() {
  // 3. Affiche "Compteur : " suivi de compteur sur la deuxieme ligne.
  // 4. Incremente compteur, puis attends 1 seconde.

}
`,
    challenge: {
      title: 'Un écran qui compte les secondes',
      brief: "Affiche sur la première ligne le temps écoulé depuis le démarrage, en secondes : « Duree : 12 s ». Utilise la fonction millis().",
      hint: "int secondes = millis() / 1000; puis place le curseur en (0, 0), affiche \"Duree : \", secondes et \" s  \" pour effacer la fin de la ligne."
    },
    quiz: [
      {
        question: 'Que signifie le 2 dans LiquidCrystal_I2C lcd(0x27, 16, 2); ?',
        options: ['Le nombre de lignes de l’écran', 'Le numéro de la broche utilisée', 'La vitesse de l’écran'],
        answer: 0,
        explanation: 'Les paramètres sont l’adresse I2C (0x27), le nombre de colonnes (16) et le nombre de lignes (2).'
      },
      {
        question: 'Quelle instruction place le curseur au début de la deuxième ligne ?',
        options: ['lcd.setCursor(1, 0);', 'lcd.setCursor(0, 1);', 'lcd.clear();'],
        answer: 1,
        explanation: 'setCursor(colonne, ligne). La première colonne est 0 et la deuxième ligne est 1.'
      }
    ]
  }
];

const modules = [
  {
    id: 'premiers-pas',
    number: 1,
    title: 'Premiers pas',
    description: 'Découvre la carte, allume ta première LED et fais parler ton programme.',
    accent: 'orange',
    lessonSlugs: ['decouvrir-la-carte', 'faire-clignoter-la-led', 'moniteur-serie']
  },
  {
    id: 'entrees-sorties',
    number: 2,
    title: 'Entrées & sorties',
    description: 'Une LED, un bouton, puis trois feux : apprends à réagir au monde réel.',
    accent: 'teal',
    lessonSlugs: ['allumer-une-led-externe', 'lire-un-bouton', 'feu-de-circulation']
  },
  {
    id: 'signaux-analogiques',
    number: 3,
    title: 'Signaux analogiques',
    description: 'Dosage de lumière, lecture de capteurs : passe du tout-ou-rien à la nuance.',
    accent: 'blue',
    lessonSlugs: ['dosage-de-lumiere', 'lire-un-potentiometre', 'veilleuse-automatique']
  },
  {
    id: 'son-mouvement-ecrans',
    number: 4,
    title: 'Son, mouvement & écrans',
    description: 'Donne vie à tes montages avec un buzzer, un servo et un écran LCD.',
    accent: 'plum',
    lessonSlugs: ['jouer-une-melodie', 'commander-un-servomoteur', 'afficher-sur-un-ecran-lcd']
  }
];

const presets = [
  {
    id: 'discover',
    label: 'Découvrir la carte',
    description: 'La carte seule et sa LED intégrée sur la broche 13.',
    components: []
  },
  {
    id: 'blink',
    label: 'LED intégrée',
    description: 'La LED intégrée sur la broche 13.',
    components: []
  },
  {
    id: 'serial',
    label: 'Moniteur série',
    description: 'La carte seule, avec son moniteur série.',
    components: []
  },
  {
    id: 'led',
    label: 'LED externe',
    description: 'Une LED rouge reliée à la broche 8.',
    components: [
      { id: 'led1', type: 'led', label: 'LED rouge', pin: 8, color: 'red' }
    ]
  },
  {
    id: 'button',
    label: 'Bouton poussoir',
    description: 'Un bouton sur la broche 2 et une LED rouge sur la broche 8.',
    components: [
      { id: 'led1', type: 'led', label: 'LED rouge', pin: 8, color: 'red' },
      { id: 'button1', type: 'button', label: 'Bouton', pin: 2, mode: 'pullup' }
    ]
  },
  {
    id: 'traffic',
    label: 'Feu de circulation',
    description: 'Trois LEDs : rouge sur 9, orange sur 10, verte sur 11.',
    components: [
      { id: 'ledR', type: 'led', label: 'Rouge', pin: 9, color: 'red' },
      { id: 'ledY', type: 'led', label: 'Orange', pin: 10, color: 'yellow' },
      { id: 'ledG', type: 'led', label: 'Vert', pin: 11, color: 'green' }
    ]
  },
  {
    id: 'pwm',
    label: 'LED PWM',
    description: 'Une LED orange sur la broche PWM 9.',
    components: [
      { id: 'led1', type: 'led', label: 'LED (PWM)', pin: 9, color: 'amber' }
    ]
  },
  {
    id: 'potentiometer',
    label: 'Potentiomètre',
    description: 'Un potentiomètre sur A0 et une LED PWM sur 9.',
    components: [
      { id: 'led1', type: 'led', label: 'LED (PWM)', pin: 9, color: 'amber' },
      { id: 'pot1', type: 'potentiometer', label: 'Potentiomètre', pin: 'A0' }
    ]
  },
  {
    id: 'nightlight',
    label: 'Veilleuse',
    description: 'Une photorésistance sur A1 et une LED jaune sur 8.',
    components: [
      { id: 'led1', type: 'led', label: 'Veilleuse', pin: 8, color: 'yellow' },
      { id: 'light1', type: 'light', label: 'Photorésistance', pin: 'A1' }
    ]
  },
  {
    id: 'melody',
    label: 'Buzzer',
    description: 'Un buzzer piézoélectrique sur la broche 8.',
    components: [
      { id: 'buzzer1', type: 'buzzer', label: 'Buzzer', pin: 8 }
    ]
  },
  {
    id: 'servo',
    label: 'Servomoteur',
    description: 'Un servomoteur sur la broche 9.',
    components: [
      { id: 'servo1', type: 'servo', label: 'Servomoteur', pin: 9 }
    ]
  },
  {
    id: 'lcd',
    label: 'Écran LCD',
    description: 'Un écran LCD 16 × 2 relié en I2C à l’adresse 0x27.',
    components: [
      { id: 'lcd1', type: 'lcd', label: 'Écran LCD 16×2', pin: 'I2C', cols: 16, rows: 2 }
    ]
  }
];

const curriculum = {
  title: 'Les bases de l’Arduino',
  modules,
  lessons,
  presets
};

export default curriculum;
