import { mkdir, writeFile } from 'node:fs/promises';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import curriculum from '../shared/curriculum.mjs';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const payload = JSON.stringify(curriculum, null, 2) + '\n';

const targets = [
  resolve(root, 'src/data/curriculum.json'),
  resolve(root, 'mobile/assets/curriculum.json')
];

for (const target of targets) {
  await mkdir(dirname(target), { recursive: true });
  await writeFile(target, payload, 'utf8');
  console.log('curriculum →', target.replace(root + '/', ''));
}

console.log(`${curriculum.lessons.length} leçons, ${curriculum.presets.length} montages.`);
