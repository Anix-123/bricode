import sharp from 'sharp';
import { mkdir } from 'node:fs/promises';
import { resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const out = resolve(root, 'public/icons');
await mkdir(out, { recursive: true });

const regular = (size) => `
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512" width="${size}" height="${size}">
  <rect width="512" height="512" rx="112" fill="#ff6b35"/>
  <rect x="146" y="146" width="220" height="220" rx="54" fill="#18231f"/>
  <path d="M199 256h114M256 199v114" stroke="#fff8ec" stroke-width="30" stroke-linecap="round"/>
  <g stroke="#18231f" stroke-width="26" stroke-linecap="round" fill="none">
    <path d="M200 106v40M256 106v40M312 106v40M200 366v40M256 366v40M312 366v40"/>
    <path d="M106 200h40M106 256h40M106 312h40M366 200h40M366 256h40M366 312h40"/>
  </g>
</svg>`;

for (const [name, size] of [['icon-192.png', 192], ['icon-512.png', 512], ['apple-touch-icon.png', 180]]) {
  await sharp(Buffer.from(regular(size))).png().toFile(resolve(out, name));
}

const maskable = `
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512" width="512" height="512">
  <rect width="512" height="512" fill="#ff6b35"/>
  <g transform="translate(76 76) scale(0.7)">
    <rect x="146" y="146" width="220" height="220" rx="54" fill="#18231f"/>
    <path d="M199 256h114M256 199v114" stroke="#fff8ec" stroke-width="30" stroke-linecap="round"/>
    <g stroke="#18231f" stroke-width="26" stroke-linecap="round" fill="none">
      <path d="M200 106v40M256 106v40M312 106v40M200 366v40M256 366v40M312 366v40"/>
      <path d="M106 200h40M106 256h40M106 312h40M366 200h40M366 256h40M366 312h40"/>
    </g>
  </g>
</svg>`;

await sharp(Buffer.from(maskable)).png().toFile(resolve(out, 'icon-maskable-512.png'));
console.log('icônes générées dans public/icons');
