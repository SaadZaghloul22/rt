// The new parts of the app on real recordings: alerts on slips (false and true), finding the verse, and repeating one verse.
// node alert.mjs <phone s/s> <part> <parts>
import { mkdirSync, existsSync, writeFileSync, readFileSync } from 'node:fs'; import { spawnSync } from 'node:child_process'; import ort from 'onnxruntime-node';
import { Listener } from './hear.mjs'; import { spellings, judge, doubts, settle } from './match.mjs'; import { index, find, sure } from './find.mjs';
const J = f => JSON.parse(readFileSync(f, 'utf8').replace(/^\uFEFF/, '')), k = +process.argv[2], part = +process.argv[3], parts = +process.argv[4];
const vocab = J('vocab.json'), q = J('quran.json'), IDX = index(q), L = s => s.split(/\s+/).filter(w => /[\u0621-\u064a\u0671]/.test(w));
const s = await ort.InferenceSession.create(process.env.MODEL || '/home/claude/tasmee/model/m.onnx'); let now = 0, free = false;
const run = async p => { if (!free) now += .03 + k * p.length / 16000; const r = await s.run({ audio_signal: new ort.Tensor('float32', p, [1, p.length]), length: new ort.Tensor('int64', BigInt64Array.from([BigInt(p.length)]), [1]) }), o = Object.values(r)[0]; return { data: o.data, frames: o.dims[1], classes: o.dims[2] }; };
const pcm = f => { const b = spawnSync('ffmpeg', ['-v', 'error', '-i', f, '-ac', '1', '-ar', '16000', '-f', 'f32le', '-'], { maxBuffer: 1 << 30 }).stdout; return new Float32Array(b.buffer, b.byteOffset, b.byteLength / 4).slice(); };
const p3 = n => String(n).padStart(3, '0'), vs = (a, y) => { const w = L(q.find(v => v.surah === a && v.ayah === y).text_uthmani); return y === 1 && a !== 1 && a !== 9 ? w.slice(4) : w; };
async function clip(r, a, y) { mkdirSync('/tmp/au', { recursive: true }); const f = `/tmp/au/${r}_${p3(a)}${p3(y)}.mp3`; if (!existsSync(f)) { const g = await fetch(`https://everyayah.com/data/${r}/${p3(a)}${p3(y)}.mp3`); if (!g.ok) throw new Error('clip'); writeFileSync(f, Buffer.from(await g.arrayBuffer())); } return pcm(f); }
const join = ps => { const all = new Float32Array(ps.reduce((a, x) => a + x.length, 0)); let z = 0; for (const x of ps) { all.set(x, z); z += x.length; } return all; }, sil = t => new Float32Array(Math.round(t * 16000)), sec = (p, a, b) => p.subarray(Math.max(0, Math.round(a * 16000)), Math.max(0, Math.round(b * 16000)));
const good = m => m === 'ok' || m === 'soft', off = m => m === 'near' || m === 'bad' || m === 'miss';
/** The app's listening loop; each(l, have, whole) after every listen; it ends early when each returns true. */
async function live(all, each) { const l = new Listener(run, vocab), D = all.length / 16000; now = 0; let seen = 0, cost = 0;
  while (now < D) { const have = Math.min(D, Math.floor(now / .1 + 1e-6) * .1); if (have - seen >= Math.max(.35, cost * 1.15) - 1e-6) { seen = have; const a = now, x = all.subarray(0, Math.floor(have * 16000)), w = l.due(x); w ? await l.step(x) : await l.glance(x, 4); cost = now - a; if (await each(l, x, w)) return l; } else now = (Math.floor(now / .1 + 1e-6) + 1) * .1; } return l; }
/** mode: raw = alert as soon as the word turns red; check = hear the place again first. tone: a beep goes into the microphone at every alert. */
async function alerts(all, F, mode, tone) { const M = { w3: [3, 0], g3: [3, 1], g2: [2, 1], g1: [1, 1] }[mode], told = [], asked = new Map(), cleared = new Set(); let waits = 0; if (tone) all = all.slice();
  await live(all, async (l, x, whole) => { const said = [...l.kept, ...l.pending], j = judge(F, said.map(w => w.text)), total = x.length / 16000; if (!M[1] && !whole) return;
    const at = said, fresh = []; j.state.forEach((m, i) => { if ((m === 'bad' || m === 'miss') && i < j.last - M[0] && !cleared.has(i) && !told.some(t => t.i === i)) fresh.push(i); }); if (!fresh.length) return;
    for (const d of doubts(j, at, total)) { if (!fresh.some(i => i >= d.first && i <= d.last)) continue; waits++; settle(j, F, d, await l.again(x, d.from, d.to)); for (let i = d.first; i <= d.last; i++) if (good(j.state[i])) cleared.add(i); }
    for (const i of fresh) if (j.state[i] === 'bad' || j.state[i] === 'miss') told.push({ i, m: j.state[i], t: now });
    if (tone && told.length) { const a = Math.round(now * 16000); for (let z = 0; z < 2400 && a + z < all.length; z++) all[a + z] += tone * Math.sin(2 * Math.PI * 660 * z / 16000) * Math.sin(Math.PI * z / 2400); } });
  free = true; const l = new Listener(run, vocab), d = await l.step(all, true), j = judge(F, d.words); for (const z of doubts(j, d.at, all.length / 16000).slice(0, 20)) settle(j, F, z, await l.again(all, z.from, z.to)); free = false; return { told, final: j, at: d.at, waits }; }
const T = {}, add = (a, n = 1) => T[a] = (T[a] || 0) + n, lists = {}, put = (a, v) => (lists[a] ??= []).push(v); let sd = 11; const rnd = () => (sd = sd * 16807 % 2147483647) / 2147483647;
const P = J('passages-in.json').filter((_, i) => i % parts === part), stop = Date.now() + 75 * 60000;
for (const p of P) { if (Date.now() > stop) { add('time'); break; } try {
  const clips = [], E = []; for (let y = p.from; y <= p.to; y++) { clips.push(await clip(p.r, p.s, y)); E.push(...vs(p.s, y)); } const all = join(clips), F = E.map(spellings); add('passages'); add('words', E.length);
  let ref; for (const mode of ['w3', 'g3', 'g2', 'g1']) { const a = await alerts(all, F, mode, 0); ref = a; for (const t of a.told) { add(`${mode}:false`); add(`${mode}:false:${t.m}`); if (off(a.final.state[t.i])) add(`${mode}:false-also-at-end`); } if (a.told.length) add(`${mode}:passages-with-false`); add(`${mode}:again`, a.waits); }
  // real slips: one or two words cut out of the sound, every ~14 words
  const cuts = []; for (let i = 3 + Math.floor(rnd() * 6); i < E.length - 7; i += 11 + Math.floor(rnd() * 7)) { const n = rnd() < .5 ? 1 : 2, w = ref.final.words.slice(i - 1, i + n + 1); if (w.every(x => x.tries.length === 1 && x.best === 1) && new Set(w.map(x => x.tries[0].h)).size === n + 2) cuts.push({ i, n, a: ref.at[w[1].tries[0].h].from, b: ref.at[w[n].tries[0].h].to }); }
  if (cuts.length) { const ps = []; let z = 0, gone = 0; for (const c of cuts) { ps.push(sec(all, z, c.a)); c.t = c.a - gone; gone += c.b - c.a; z = c.b; } ps.push(sec(all, z, 1e6)); const bad = join(ps);
    for (const mode of ['w3', 'g3', 'g2', 'g1']) { const a = await alerts(bad, F, mode, .1), n = `${mode}:slip`; for (const c of cuts) { add(`${n}:made`); const t = a.told.find(t => t.i >= c.i && t.i < c.i + c.n); if (t) { add(`${n}:told`); put(`${n}:after`, t.t - c.t); } else if (off(a.final.state[c.i])) add(`${n}:only-at-end`); else add(`${n}:lost`); } for (const t of a.told) if (!cuts.some(c => t.i >= c.i - 1 && t.i <= c.i + c.n)) add(`${n}:false`); } }
} catch (e) { console.log(p.r, p.s, String(e.stack).slice(0, 300)); } }
const Q = {}; for (const [a, v] of Object.entries(lists)) { v.sort((x, y) => x - y); Q[a] = { n: v.length, mean: +(v.reduce((x, y) => x + y, 0) / v.length).toFixed(2), half: +v[v.length >> 1].toFixed(2), p90: +v[Math.floor(v.length * .9)].toFixed(2) }; }
console.log(JSON.stringify({ part, T, Q }));
