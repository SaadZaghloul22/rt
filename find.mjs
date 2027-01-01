// Which verse is this? Heard words against the whole Quran (mirrors lib/ear/finder.dart)
import { spellings, judge, heardKey } from './match.mjs';
const L = s => s.split(/\s+/).filter(w => /[\u0621-\u064a\u0671]/.test(w));
export function index(q) { const W = [], V = [], sp = new Map(), where = new Map(); for (const v of q) { let w = L(v.text_uthmani); if (v.ayah === 1 && v.surah !== 1 && v.surah !== 9) w = w.slice(4); for (const x of w) { W.push(x); V.push(v.surah * 1000 + v.ayah); } }
  W.forEach((w, i) => { let f = sp.get(w); if (!f) sp.set(w, f = spellings(w)); for (const k of f) { let a = where.get(k); if (!a) where.set(k, a = []); a.push(i); } }); return { W, V, sp, where }; }
export function find({ W, V, sp, where }, heard) {
  const h = heard.map(heardKey), n = h.length, vote = new Map();
  h.forEach((k, i) => { const a = where.get(k); if (!a) return; const w = Math.log(W.length / a.length); for (const p of a) { const d = p - i; vote.set(d, (vote.get(d) || 0) + w); } });
  const sum = []; for (const [d, v] of vote) sum.push([d, v + .8 * ((vote.get(d - 1) || 0) + (vote.get(d + 1) || 0))]);
  sum.sort((a, b) => b[1] - a[1]); const out = [];
  for (const [d] of sum.slice(0, 40)) { if (out.some(o => Math.abs(o.d - d) <= 3)) continue; if (out.length >= 10) break; const a = Math.max(0, d - 2), b = Math.min(W.length, d + n + 3), j = judge(W.slice(a, b).map(w => sp.get(w)), heard); let g = 0, first = -1, off = 0; j.state.forEach((m, i) => { const s = m === 'ok' ? 1 : m === 'soft' ? .8 : 0; if (s) { g += s; if (first < 0) first = a + i; } else if (first >= 0 && m !== 'none') off++; }); if (first >= 0) { for (let i = first - a; i + 1 < j.state.length; i++) { const ok = m => m === 'ok' || m === 'soft'; if (ok(j.state[i]) && ok(j.state[i + 1])) { first = a + i; break; } } out.push({ d, good: g - off * .5, first }); } }
  const keep = []; for (const o of out.sort((a, b) => b.good - a.good)) if (!keep.some(k => Math.abs(k.first - o.first) <= n + 3)) keep.push({ ...o, v: V[o.first] });
  return keep.slice(0, 5); }
export const sure = (r, n) => r.length && r[0].good >= Math.max(3.6, .7 * n) && (!r[1] || r[1].good <= r[0].good - 1.5);
