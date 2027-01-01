// How long after a word is said does it appear on the screen? The app's own listening code, fed in real time, with the time a phone needs added.
// node speed.mjs <policy> <phone speed s/s> [local]
import { mkdirSync, existsSync, writeFileSync, readFileSync } from 'node:fs';
import { spawnSync } from 'node:child_process';
import ort from 'onnxruntime-node';
import { Listener } from './hear.mjs';
import { spellings, judge, doubts, settle } from './match.mjs';
const J = f => JSON.parse(readFileSync(f, 'utf8').replace(/^\uFEFF/, ''));
const POL = { now: { chunk: .25, gap: () => 1.2 }, half: { chunk: .25, gap: () => .5 }, tenth: { chunk: .1, gap: c => Math.max(.3, c) }, free: { chunk: .1, gap: () => .1 }, q3: { chunk: .1, gap: c => Math.max(.25, c * 1.5), tail: 3 }, q4: { chunk: .1, gap: c => Math.max(.25, c * 1.5), tail: 4 }, q5: { chunk: .1, gap: c => Math.max(.25, c * 1.5), tail: 5 }, f4: { chunk: .1, gap: c => Math.max(.2, c * 1.15), tail: 4 }, app: { chunk: .1, gap: c => Math.max(.35, c * 1.15), tail: 4 }, calm: { chunk: .1, gap: c => Math.max(.4, 1.5 * c) } };
const [, , name, ks, local] = process.argv, pol = POL[name], k = +ks;
const vocab = J('vocab.json'), q = J('quran.json'), L = s => s.split(/\s+/).filter(w => /[\u0621-\u064a\u0671]/.test(w));
const s = await ort.InferenceSession.create(process.env.MODEL || '/home/claude/tasmee/model/m.onnx');
let now = 0, work = 0, real = 0, heard = 0, free = false;
const run = async p => { const c = .03 + k * p.length / 16000, t = performance.now(); if (!free) { now += c; work += c; }
  const r = await s.run({ audio_signal: new ort.Tensor('float32', p, [1, p.length]), length: new ort.Tensor('int64', BigInt64Array.from([BigInt(p.length)]), [1]) }), o = Object.values(r)[0];
  real += performance.now() - t; heard += p.length / 16; return { data: o.data, frames: o.dims[1], classes: o.dims[2] }; };
const pcm = f => { const b = spawnSync('ffmpeg', ['-v', 'error', '-i', f, '-ac', '1', '-ar', '16000', '-f', 'f32le', '-'], { maxBuffer: 1 << 30 }).stdout; return new Float32Array(b.buffer, b.byteOffset, b.byteLength / 4).slice(); };
const p3 = n => String(n).padStart(3, '0'), vs = (a, y) => { const w = L(q.find(v => v.surah === a && v.ayah === y).text_uthmani); return y === 1 && a !== 1 && a !== 9 ? w.slice(4) : w; };
async function clip(r, a, y) { mkdirSync('/tmp/au', { recursive: true }); const f = `/tmp/au/${r}_${p3(a)}${p3(y)}.mp3`; if (!existsSync(f)) { const g = await fetch(`https://everyayah.com/data/${r}/${p3(a)}${p3(y)}.mp3`); if (!g.ok) throw new Error('clip'); writeFileSync(f, Buffer.from(await g.arrayBuffer())); } return pcm(f); }
const P = local ? [{ r: 'x', s: 1, from: 1, to: 7, file: local }] : J('passages-in.json'), late = [], st = {}; let full = 0, quick = 0, T = 0, busy = 0, green = 0, n = 0, never = 0; const stop = Date.now() + 50 * 60000;
for (const p of P) { if (Date.now() > stop) { console.log('time'); break; } try {
  let all; if (p.file) all = pcm(p.file); else { const parts = []; for (let y = p.from; y <= p.to; y++) parts.push(await clip(p.r, p.s, y)); all = new Float32Array(parts.reduce((a, x) => a + x.length, 0)); let z = 0; for (const x of parts) { all.set(x, z); z += x.length; } }
  const E = []; for (let y = p.from; y <= p.to; y++) E.push(...vs(p.s, y)); const F = E.map(spellings), D = all.length / 16000, l = new Listener(run, vocab), shown = new Array(E.length);
  now = 0; work = 0; let seen = 0, cost = 0;
  while (now < D) { const have = Math.min(D, Math.floor(now / pol.chunk + 1e-6) * pol.chunk); if (have - seen >= pol.gap(cost) - 1e-6) { seen = have; const a = now; const part = all.subarray(0, Math.floor(have * 16000)); if (!pol.tail || l.due(part)) { await l.step(part); full++; } else { await l.glance(part, pol.tail); quick++; } cost = now - a;
      const j = judge(F, [...l.kept, ...l.pending].map(x => x.text)); const sure = (i) => j.words[i].best === 1 || j.words[i].tries.some(t => t.h < l.kept.length || t.h < l.kept.length + l.pending.length - 1);
      j.state.forEach((m, i) => { if ((m === 'ok' || m === 'soft') && sure(i)) shown[i] ??= now; }); } else now = (Math.floor(now / pol.chunk + 1e-6) + 1) * pol.chunk; }
  T += D; busy += work; free = true; const d = await l.step(all, true), j = judge(F, d.words); for (const x of doubts(j, d.at, D).slice(0, 20)) settle(j, F, x, await l.again(all, x.from, x.to)); free = false;
  j.state.forEach((m, i) => { st[m || 'none'] = (st[m || 'none'] || 0) + 1; const w = j.words[i]?.tries?.[0]; if (w && d.at[w.h]) { if (shown[i] != null) late.push(shown[i] - d.at[w.h].to); else never++; } });
  if (j.state.every(m => m === 'ok' || m === 'soft')) green++; n++;
} catch (e) { console.log(p.r, p.s, String(e.stack).slice(0, 300)); } }
late.sort((a, b) => a - b); const at = f => late[Math.min(late.length - 1, Math.floor(f * late.length))]?.toFixed(2), N = Object.values(st).reduce((a, b) => a + b, 0);
console.log(JSON.stringify({ policy: name, phone: k, words: late.length, mean: +(late.reduce((a, b) => a + b, 0) / late.length).toFixed(2), half: at(.5), p90: at(.9), p97: at(.97), worst: at(1), shownOnlyAtEnd: never, full, quick, load: +(busy / T).toFixed(2), passages: n, green, states: Object.fromEntries(Object.entries(st).map(([a, b]) => [a, +(100 * b / N).toFixed(2)])), realSpeed: +(real / heard).toFixed(3) }));
