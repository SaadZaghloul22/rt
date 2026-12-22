// Ornament sheet: node tool/preview.mjs out.svg   (uses the type stripper of henna/tool/preview.mjs)
import { execFileSync } from 'node:child_process';
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
execFileSync('node', [join(here, '../../henna/tool/preview.mjs'), '/dev/null'], { env: { ...process.env, EXTRA: join(here, '../lib/art/ornaments.dart'), CODE: '/tmp/ornaments.js' } });
const shim = readFileSync(join(here, '../../henna/tool/preview.mjs'), 'utf8').split('// --- shims ---')[1].split('// --- end shims ---')[0];
(0, eval)(shim);
(0, eval)(readFileSync('/tmp/ornaments.js', 'utf8') + '\nglobalThis.Pen = Pen;');
const kinds = ['corners', 'roses', 'bands', 'tiles', 'arch', 'paisley', 'garden', 'lotus'];
const inks = ['#1E6B52', '#B4506A', '#7A2E1D', '#27406F', '#8A6A1E', '#6B3F77', '#3E7A5E', '#B0692E'];
let s = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${620 * 4} ${860 * 2}"><rect width="100%" height="100%" fill="#ddd"/>`;
kinds.forEach((k, i) => {
  s += `<svg x="${620 * (i % 4) + 12}" y="${860 * Math.floor(i / 4) + 9}" width="595" height="842"><rect width="595" height="842" fill="#FFFDF8"/>`;
  for (const st of ornament(k, 3).stages) for (const m of st.marks) { const c = m.gap ? '#FFFDF8' : inks[i]; s += m.width ? `<path d="${m.path.d}" fill="none" stroke="${c}" stroke-width="${m.width.toFixed(2)}" stroke-linecap="round" stroke-linejoin="round"/>` : `<path d="${m.path.d}" fill="${c}"/>`; }
  s += `<text x="297" y="420" font-size="40" text-anchor="middle" font-family="Cairo" fill="#999">${k}</text></svg>`;
});
writeFileSync(process.argv[2], s + '</svg>');
