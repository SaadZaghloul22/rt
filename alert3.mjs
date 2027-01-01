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
async function alerts(all, F, mode, tone) { const told = [], asked = new Map(), cleared = new Set(); let waits = 0; if (tone) all = all.slice();
  await live(all, async (l, x, whole) => { const said = [...l.kept, ...l.pending], j = judge(F, said.map(w => w.text)), total = x.length / 16000; if (mode === 'check' && !whole) return;
    const at = said, fresh = []; j.state.forEach((m, i) => { if (off(m) && i < j.last - 3 && !cleared.has(i) && !told.some(t => t.i === i)) fresh.push(i); }); if (!fresh.length) return;
    if (mode === 'check') for (const d of doubts(j, at, total)) { if (!fresh.some(i => i >= d.first && i <= d.last)) continue; waits++; settle(j, F, d, await l.again(x, d.from, d.to)); for (let i = d.first; i <= d.last; i++) if (good(j.state[i])) cleared.add(i); }
    for (const i of fresh) if (off(j.state[i])) told.push({ i, m: j.state[i], t: now });
    if (tone && told.length) { const a = Math.round(now * 16000); for (let z = 0; z < 2400 && a + z < all.length; z++) all[a + z] += tone * Math.sin(2 * Math.PI * 660 * z / 16000) * Math.sin(Math.PI * z / 2400); } });
  free = true; const l = new Listener(run, vocab), d = await l.step(all, true), j = judge(F, d.words); for (const z of doubts(j, d.at, all.length / 16000).slice(0, 20)) settle(j, F, z, await l.again(all, z.from, z.to)); free = false; return { told, final: j, at: d.at, waits }; }
const T = {}, add = (a, n = 1) => T[a] = (T[a] || 0) + n, lists = {}, put = (a, v) => (lists[a] ??= []).push(v); let sd = 11; const rnd = () => (sd = sd * 16807 % 2147483647) / 2147483647;
const P = J('passages-in.json').filter((_, i) => i % parts === part), stop = Date.now() + 75 * 60000;
for (const p of P) { if (Date.now() > stop) { add('time'); break; } try {
  const clips = [], E = []; for (let y = p.from; y <= p.to; y++) { clips.push(await clip(p.r, p.s, y)); E.push(...vs(p.s, y)); } const all = join(clips), F = E.map(spellings); add('passages'); add('words', E.length);
  // which verse is it: from the start of each verse
  for (let y = 0; y < clips.length && y < 5; y++) { let got = null, n = 0; const x = join([sil(.4), ...clips.slice(y, y + 4), sil(1.5)]); await live(x, async l => { const h = [...l.kept, ...l.pending.slice(0, -1)].map(w => w.text).slice(-14); n = h.length; if (n < 4) return false; const r = find(IDX, h); if (!sure(r, n)) return false; got = { ...r[0], h: h.join(' ') }; return true; }); add('find:asked'); const t = now;
    if (!got) add('find:none'); else if (Math.floor(got.v / 1000) === p.s && Math.abs(got.v % 1000 - (p.from + y)) <= 3) { add('find:right'); put('find:seconds', t); put('find:words', n); } else { add('find:wrong'); console.log('wrong', p.s, p.from + y, got.v, n, got.h); } }
} catch (e) { console.log(p.r, p.s, String(e.stack).slice(0, 300)); } }
const Q = {}; for (const [a, v] of Object.entries(lists)) { v.sort((x, y) => x - y); Q[a] = { n: v.length, mean: +(v.reduce((x, y) => x + y, 0) / v.length).toFixed(2), half: +v[v.length >> 1].toFixed(2), p90: +v[Math.floor(v.length * .9)].toFixed(2) }; }
console.log(JSON.stringify({ part, T, Q }));
