# Bricode

Apprendre les bases de l'Arduino avec un IDE et un simulateur, hors ligne.

Le dépôt contient deux applications qui partagent le même programme :

- une application web (PWA), construite avec Vite et publiée sur GitHub Pages ;
- une application mobile Flutter (Android et iOS).

## Structure du dépôt

```
.
├── index.html            page d'entrée de l'application web
├── public/               favicon et icônes
├── shared/curriculum.mjs  programme commun (source de vérité)
├── scripts/              scripts de génération (icônes, curriculum)
├── src/                  application web (React + TypeScript + Vite)
│   ├── components/       composants d'interface
│   ├── data/             données de l'application
│   ├── engine/           moteur de simulation
│   ├── pages/            pages
│   └── state/            état de l'application
├── mobile/               application Flutter
└── .github/workflows/    déploiement automatique sur GitHub Pages
```

## Application web

Prérequis : Node.js 20.19 ou plus récent (ou 22.12 et plus).

```bash
npm install
npm run dev    # serveur de développement
npm run build  # version de production
```

Les scripts exacts sont dans `package.json` (`dev`, `build`, `preview`, `test`, `typecheck`).

## Application mobile

Prérequis : Flutter.

```bash
cd mobile
flutter pub get
flutter run
```

## Déploiement

Le site web est déployé sur GitHub Pages par `.github/workflows/deploy-pages.yml` à chaque envoi sur `main`.

## License

MIT — voir [LICENSE](LICENSE).
