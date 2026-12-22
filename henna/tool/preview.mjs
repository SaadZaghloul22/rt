// Runs lib/art/*.dart in Node by stripping its types, and draws sheets as SVG:
//   node tool/preview.mjs out.svg style:body:seed[:name] ...
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const art = join(dirname(fileURLToPath(import.meta.url)), '../lib/art');
const T = '(?:double|int|String|bool|void|Path|Pen|Rand|Body|Limb|Stage|Mark|List<List<double>>|List<String>|List<double>)';
function js(src) {
  return src
    .replace(/^import .*$/gm, '')
    .replace(/^\s*\/\/.*$/gm, '')
    .replace(/^const (\w+) = /gm, 'globalThis.$1 = ')
    // fields and constructors
    .replace(/^  final [\w<>, ]+? (\w+(?:, \w+)*);$/gm, '')
    .replace(/^  (?:final )?[\w<>]+ (\w+) = (.*);$/gm, '  $1 = $2;')
    .replace(/^  int s;$/gm, '')
    .replace(/^  (?:const )?([A-Z]\w+)\(((?:this\.\w+(?:, )?)+)\);$/gm, (_, n, a) => {
      const names = a.split(', ').map((x) => x.slice(5));
      return `  constructor(${names.join(', ')}) { ${names.map((x) => `this.${x} = ${x};`).join(' ')} }`;
    })
    // methods and functions
    .replace(new RegExp(`^  ${T} (\\w+)\\(([^)]*(?:\\(\\)[^)]*)?)\\) => (.*);$`, 'gm'), (_, n, a, b) => `  ${n}(${args(a)}) { return ${b}; }`)
    .replace(new RegExp(`^  ${T} (\\w+)\\(([^)]*(?:\\(\\)[^)]*)?)\\) \\{$`, 'gm'), (_, n, a) => (inClass(n) ? `  ${n}(${args(a)}) {` : `  const ${n} = (${args(a)}) => {`))
    .replace(new RegExp(`^${T} (\\w+)\\((.*)\\) \\{$`, 'gm'), (_, n, a) => `globalThis.${n} = function (${args(a)}) {`)
    .replace(/, \(\) \{/g, ', () => {')
    .replace(/for \(final (\w+) in/g, 'for (const $1 of')
    .replace(/\bfinal (\w+) = /g, 'const $1 = ')
    .replace(/\bvar (\w+) = /g, 'let $1 = ')
    .replace(/(\w+(?:\.\w+)*) ~\/ (\d+)/g, 'Math.floor($1 / $2)')
    .replace(/\]!/g, ']');
}
const args = (a) => a.replace(/void Function\(\) /g, '').replace(new RegExp(`${T} (?=\\w)`, 'g'), '');
const LOCAL = new Set(['cap', 'shape', 'bloom', 'spray', 'tile', 'corners', 'star', 'wide']);
const inClass = (n) => !LOCAL.has(n);

// --- shims ---
globalThis.Path = function () {
  const d = [];
  const f = (v) => v.toFixed(1);
  const p = {
    moveTo: (x, y) => d.push(`M${f(x)} ${f(y)}`), lineTo: (x, y) => d.push(`L${f(x)} ${f(y)}`),
    quadraticBezierTo: (a, b, x, y) => d.push(`Q${f(a)} ${f(b)} ${f(x)} ${f(y)}`),
    cubicTo: (a, b, c, e, x, y) => d.push(`C${f(a)} ${f(b)} ${f(c)} ${f(e)} ${f(x)} ${f(y)}`), close: () => d.push('Z'), get d() { return d.join(''); },
  };
  return p;
};
for (const k of ['sin', 'cos', 'max', 'min', 'sqrt', 'atan2', 'pow']) globalThis[k] = Math[k];
globalThis.pi = Math.PI;
for (const [k, f] of Object.entries({ floor: Math.floor, round: Math.round, abs: Math.abs, toDouble: (x) => x })) Number.prototype[k] = function () { return f(Number(this)); };
Array.prototype.add = Array.prototype.push;
Array.prototype.addAll = function (l) { this.push(...l); };
Array.prototype.removeLast = Array.prototype.pop;
Array.prototype.clear = function () { this.length = 0; };
Array.prototype.removeWhere = function (f) { for (let i = this.length; i--;) if (f(this[i])) this.splice(i, 1); };
Object.defineProperty(Array.prototype, 'last', { get() { return this[this.length - 1]; } });
Object.defineProperty(Array.prototype, 'isEmpty', { get() { return this.length === 0; } });
// --- end shims ---

let code = '';
for (const f of [...['bodies.dart', 'pen.dart', 'henna.dart'].map((f) => join(art, f)), ...(process.env.EXTRA ? [process.env.EXTRA] : [])]) code += js(readFileSync(f, 'utf8')) + '\n';
// Dart needs no "new"; map literals are already objects.
code = code.replace(/(?<![\w.])(Limb|Body|Stage|Mark|Pen|Rand)\(/g, 'new $1(').replace(/class new /g, 'class ').replace(/  const wide = \((.*?)\) => (?!\{)/g, '  const wide = ($1) => ');
code = code.replace(/^  double wide\(double t\) => (.*);$/gm, '  const wide = (t) => $1;').replace(/^  wide\(t\) \{ return (.*); \}$/gm, '  const wide = (t) => $1;');
if (process.env.CODE) writeFileSync(process.env.CODE, code);
(0, eval)(code + '\nglobalThis.Pen = Pen;');

const [out, ...items] = process.argv.slice(2);
const cols = Math.min(items.length, 5) || 1, rows = Math.ceil(items.length / cols);
const INK = process.env.INK || '#5A1E10', SKIN = process.env.SKIN || '#C98C62';
let svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${780 * cols} ${1290 * rows}"><rect width="100%" height="100%" fill="#F7EFE2"/>`;
items.forEach((it, i) => {
  const [style, body, seed, name] = it.split(':');
  const p = compose(style, body, +seed, !!name), o = bodies[body];
  const pts = o.outline, d = pts.length ? 'M' + pts.map((v, k) => (k && k % 2 === 0 ? 'L' : ' ') + v).join('') + 'Z' : 'M0 0H780V1290H0Z';
  svg += `<g transform="translate(${780 * (i % cols)} ${1290 * Math.floor(i / cols)})"><clipPath id="c${i}"><path d="${d}"/></clipPath>${pts.length ? `<path d="${d}" fill="${SKIN}"/>` : `<rect x="20" y="20" width="740" height="1250" rx="40" fill="${SKIN}"/>`}<g clip-path="url(#c${i})">`;
  let marks = 0;
  for (const s of p.stages) for (const m of s.marks) { marks++; const c = m.gap ? SKIN : INK; svg += m.width ? `<path d="${m.path.d}" fill="none" stroke="${c}" stroke-width="${m.width.toFixed(2)}" stroke-linecap="round" stroke-linejoin="round"/>` : `<path d="${m.path.d}" fill="${c}"/>`; }
  if (name) { const [x, y, w, h] = p.nameBox; svg += `<text x="${x}" y="${y + h * .24}" text-anchor="middle" font-family="Aref Ruqaa" font-weight="700" font-size="${Math.min(h * .9, (w / name.length) * 2.1)}" fill="${INK}">${name}</text>`; }
  svg += `</g><text x="24" y="60" font-size="34" font-family="Cairo" fill="#333">${it} ${marks}</text></g>`;
});
writeFileSync(out, svg + '</svg>');
if (process.env.LESSONS) {
  let s = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${780 * 5} ${1290 * 2}"><rect width="100%" height="100%" fill="#F7EFE2"/>`;
  lessons.forEach((id, i) => {
    s += `<g transform="translate(${780 * (i % 5)} ${1290 * Math.floor(i / 5)})">`;
    for (const st of lesson(id).stages) for (const m of st.marks) { const c = m.gap ? '#F7EFE2' : INK; s += m.width ? `<path d="${m.path.d}" fill="none" stroke="${c}" stroke-width="${m.width.toFixed(2)}" stroke-linecap="round" stroke-linejoin="round"/>` : `<path d="${m.path.d}" fill="${c}"/>`; }
    s += '</g>';
  });
  writeFileSync(process.env.LESSONS, s + '</svg>');
}
if (process.env.ICON) {
  // The launcher icon: a hand rising from the bottom edge with a bold flower on it.
  const o = bodies.hand, p = new Pen(randFor(1));
  p.stage('x');
  for (const l of o.limbs) {
    const len = Math.hypot(l.tx - l.x, l.ty - l.y), deg = (Math.atan2(l.tx - l.x, l.y - l.ty) * 180) / Math.PI, w = l.tip + 12;
    p.at(l.x, l.y, deg, 1, () => { p.m(-w, -len * 0.74); p.q(0, -len * 0.66, w, -len * 0.74); p.l(w, -len - l.tip - 12); p.l(-w, -len - l.tip - 12); p.z(); p.fill(); p.m(-w, -len * 0.6); p.q(0, -len * 0.52, w, -len * 0.6); p.line(13); });
  }
  p.at(388, 742, 0, 1, () => {
    p.ring(8, 58, 0, () => { p.petalPath(112, 44); p.fill(); });
    p.circle(38, 15);
    p.ring(8, 158, 22.5, () => p.dot(0, 0, 15));
  });
  p.m(230, 1085); p.l(550, 1085); p.line(16);
  p.ring(1, 0, 0, () => { for (let i = 0; i < 6; i++) { p.at(272 + i * 47, 1170, 0, 1, () => { p.petalPath(66, 24); p.fill(); }); } });
  const pts = o.outline, d = 'M' + pts.map((v, k) => (k && k % 2 === 0 ? 'L' : ' ') + v).join('') + 'Z';
  let s = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 108 108"><g transform="translate(23.4 15.6) scale(.0745)"><clipPath id="h"><path d="${d}"/></clipPath><path d="${d}" fill="#F6DDBF"/><g clip-path="url(#h)">`;
  for (const m of p.stages[0].marks) s += m.width ? `<path d="${m.path.d}" fill="none" stroke="#6E2418" stroke-width="${m.width}"/>` : `<path d="${m.path.d}" fill="#6E2418"/>`;
  writeFileSync(process.env.ICON, s + '</g></g></svg>');
}
