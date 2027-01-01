// تسميع: compares what the phone heard with the fixed Quran text, word by word.
// The Quran text is only read here, never changed. Works in the page, in a worker and in node (tests).

const MARKS = /[\u0610-\u061A\u064B-\u0652\u0653-\u065F\u06D6-\u06E4\u06E7-\u06ED\u0640\uFEFF]/g;

/** Spelling key: letters only, with the differences that are spelling and not sound folded together. */
function key(s) {
  return s.replace(MARKS, '').replace(/\u0670/g, '').replace(/[أإآٱ]/g, 'ا').replace(/[ؤئء]/g, '').replace(/ى/g, 'ي').replace(/ة/g, 'ه')
    .replace(/[^\u0621-\u064A]/g, '').replace(/(.)\1+/g, '$1').replace(/وا$/, 'و');
}
export const heardKey = (w) => key(w);
const join = (a, b) => (a + b).replace(/(.)\1+/g, '$1'); // يا + أيها = يأيها
export const heardWords = (text) => text.split(/\s+/).filter((w) => /[\u0621-\u064A]/.test(w));

/** Every ordinary spelling of one word of the Uthmani text (small alef written or not, and so on). */
export function spellings(u) {
  let forms = [''];
  const add = (...opts) => { const next = []; for (const f of forms) for (const o of opts) next.push(f + o); forms = next.length > 64 ? next.slice(0, 64) : next; };
  const c = [...u.replace(/ا\u06DF/g, '\u0001').replace(/[\u064B-\u064D\u064F-\u0652\u0653\u0655-\u065F\u06D6-\u06E4\u06E7-\u06ED\u0640\uFEFF]/g, (m) => (m === '\u064F' ? m : ''))].filter((x) => x !== '\u064F');
  for (let i = 0; i < c.length; i++) {
    const n = c[i + 1];
    if (c[i] === '\u0001') { add('ا', ''); continue; } // written but not said: مِا۟ئَة
    if (c[i] === '\u0654') { add('', 'ا', 'ي'); continue; } // hamza above the line
    if (c[i] === '\u064E') continue; // fatha: only used to tell وَٰ from وٰ
    if (c[i] === 'و' && n === '\u0670') { add('ا', 'و'); i++; continue; } // الصلوٰة
    if (c[i] === 'ى' && n === '\u0670') { add('ي', 'ا'); i++; continue; } // هدىٰ, هدىٰهم
    if (c[i] === '\u0670') { add('', 'ا'); continue; }
    if (c[i] === '\u06E5') { add('', 'و'); continue; }
    if (c[i] === '\u06E6') { add('', 'ي'); continue; }
    add(c[i]);
  }
  const out = new Set();
  for (const f of forms) { const k = key(f); out.add(k); if (/ت$/.test(k)) out.add(join(k.slice(0, -1), 'ه')); if (/ا$/.test(k) && k.length > 2) out.add(join(k.slice(0, -1), 'ي')); }
  return [...out];
}

function lev(a, b) {
  const n = b.length; let p = Array.from({ length: n + 1 }, (_, i) => i);
  for (let i = 1; i <= a.length; i++) { const q = [i]; for (let j = 1; j <= n; j++) q[j] = Math.min(p[j] + 1, q[j - 1] + 1, p[j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1)); p = q; }
  return p[n];
}
/** 1 = same word, 0 = nothing alike. */
export function alike(forms, h) {
  let best = 0;
  for (const f of forms) { if (f === h) return 1; const m = Math.max(f.length, h.length); if (!m) continue; const r = 1 - lev(f, h) / m; if (r > best) best = r; }
  return best;
}

const SKIP = 1.1, SKIP_MAX = 7, EXTRA = 0.9, BACK = 2.2;
const worth = (r) => (r === 1 ? 2 : r >= 0.6 ? 2 * r - 0.5 : r >= 0.45 ? 0 : -1.3);

/**
 * Follows the reciter through the text. He may repeat a phrase, go back and correct himself, skip or add words.
 * expected: array of spellings() lists. heard: array of raw words. Returns, for each expected word,
 * {best, tries, skipped} and the list of added words.
 */
export function follow(expected, heard) {
  const H = heard.map(heardKey), n = H.length, m = expected.length;
  const sim1 = H.map((h) => expected.map((f) => alike(f, h)));
  const pair = H.map((h, i) => (i && (H[i - 1].length <= 3 || h.length <= 3) ? expected.map((f) => alike(f, join(H[i - 1], h))) : null)); // يا + قوم
  const both = (h, e) => { let b = 0; for (const x of expected[e - 1]) for (const y of expected[e]) { const z = join(x, y); if (z === h) return 1; const r = 1 - lev(z, h) / Math.max(z.length, h.length); if (r > b) b = r; } return b; };
  // S[i][e]: best score after i heard words, standing on expected word e (1-based; 0 = not started)
  const S = Array.from({ length: n + 1 }, () => new Float64Array(m + 1).fill(-1e9)), B = Array.from({ length: n + 1 }, () => new Array(m + 1));
  S[0][0] = 0;
  for (let i = 1; i <= n; i++) {
    const p = S[i - 1];
    const ways = (row) => { // best way to arrive at word e from row: next word, skipping ahead, or going back
      const from = new Int32Array(m + 1), val = new Float64Array(m + 1);
      let run = -1e9, runAt = 0, far = -1e9, farAt = 0;
      for (let e = 1; e <= m; e++) { run -= SKIP; if (row[e - 1] > run) { run = row[e - 1]; runAt = e - 1; } if (row[e - 1] - SKIP_MAX > far) { far = row[e - 1] - SKIP_MAX; farAt = e - 1; } if (run >= far) { val[e] = run; from[e] = runAt; } else { val[e] = far; from[e] = farAt; } }
      let back = -1e9, backAt = 0;
      for (let e = m; e >= 1; e--) { if (row[e] - BACK > back) { back = row[e] - BACK; backAt = e; } if (back > val[e]) { val[e] = back; from[e] = backAt; } }
      return { val, from };
    };
    const W = ways(p), W2 = i > 1 && pair[i - 1] ? ways(S[i - 2]) : null;
    for (let e = 0; e <= m; e++) {
      let s = p[e] - EXTRA, b = { t: 'extra', e };
      if (e) {
        const a = W.val[e] + worth(sim1[i - 1][e - 1]); if (a > s) { s = a; b = { t: 'word', e: W.from[e], n: 1 }; }
        if (W2 && pair[i - 1][e - 1] >= 0.75) { const a2 = W2.val[e] + worth(pair[i - 1][e - 1]) + 0.2; if (a2 > s) { s = a2; b = { t: 'pair', e: W2.from[e], n: 2 }; } }
        if (e > 1 && H[i - 1].length >= 5) { const g = W.val[e - 1]; if (g + 4 > s) { const r = both(H[i - 1], e - 1); if (r >= 0.8) { const a3 = g + 2 * worth(r); if (a3 > s) { s = a3; b = { t: 'two', e: W.from[e - 1], n: 1 }; } } } }
      }
      S[i][e] = s; B[i][e] = b;
    }
  }
  let e = 0; for (let k = 0; k <= m; k++) if (S[n][k] >= S[n][e]) e = k;
  const words = Array.from({ length: m }, () => ({ best: 0, tries: [], skipped: false })), extra = [], path = [];
  for (let i = n; i > 0;) { const b = B[i][e]; path.push({ i, e, ...b, to: e }); i -= b.n || 1; e = b.e; }
  path.reverse();
  let reached = 0;
  for (const s of path) {
    if (s.t === 'extra') { extra.push({ h: s.i - 1, after: s.to }); continue; }
    const hit = (idx, r, txt) => { const w = words[idx - 1]; w.tries.push({ h: s.i - 1, r, txt }); if (r > w.best) w.best = r; };
    if (s.t === 'word') hit(s.to, sim1[s.i - 1][s.to - 1], heard[s.i - 1]);
    if (s.t === 'pair') hit(s.to, pair[s.i - 1][s.to - 1], heard[s.i - 2] + ' ' + heard[s.i - 1]);
    if (s.t === 'two') { const r = both(H[s.i - 1], s.to - 1); hit(s.to - 1, r, heard[s.i - 1]); hit(s.to, r, heard[s.i - 1]); }
    if (s.to > reached) { for (let k = reached + 1; k < s.to - (s.t === 'two' ? 1 : 0); k++) words[k - 1].skipped = true; reached = s.to; }
  }
  return { words, extra, reached, last: path.length ? path[path.length - 1].to : 0 };
}

/** The nearest spelling differs by a changed letter, or by و / ف at the front: worth a look, unlike a letter the machine dropped. */
function changed(forms, h) {
  let best = null;
  for (const f of forms) { const d = lev(f, h); if (!best || d < best.d || (d === best.d && f.length === h.length)) best = { d, f }; }
  const f = best.f;
  if (f.length === h.length) return true;
  return best.d === 1 && (/^[وف]/.test(f) && f.slice(1) === h || /^[وف]/.test(h) && h.slice(1) === f);
}
/**
 * ok = said it, soft = said it and the machine lost or doubled a letter, near = close but a letter is different (look again),
 * bad = another word, miss = left out, none = not reached yet.
 */
export function judge(expected, heard) {
  const f = follow(expected, heard);
  const state = f.words.map((w, i) => {
    if (!w.tries.length) return w.skipped ? 'miss' : 'none';
    if (w.best === 1) return 'ok';
    const t = w.tries.find((x) => x.r === w.best), h = heardKey(t.txt);
    if (h && expected[i].some((f) => f.length > h.length && f.startsWith(h))) return 'soft'; // only its beginning was heard: no reason to blame
    if (w.best < 0.5) return 'bad';
    return changed(expected[i], h) ? 'near' : 'soft';
  });
  return { ...f, state };
}

/**
 * The stretches worth a second listen after the reciter stops: around every word that would be marked. at[h] = {from, to} of heard word h.
 * Each: first..last expected words marked, and the seconds to hear again (from the words before to the words after).
 */
export function doubts(j, at, total, side = 4) {
  const time = (i, dir) => { for (let n = 0; i >= 0 && i < j.state.length; i += dir) { const t = j.words[i].tries; if ((j.state[i] === 'ok' || j.state[i] === 'soft') && t.length && ++n >= side) return at[t[dir < 0 ? 0 : t.length - 1].h]; } return null; };
  const out = [];
  j.state.forEach((s, i) => {
    if (s !== 'near' && s !== 'bad' && s !== 'miss') return;
    const l = out[out.length - 1]; if (l && i - l.last <= side) { l.last = i; return; }
    out.push({ first: i, last: i });
  });
  return out.map((d) => { const a = time(d.first - 1, -1), b = time(d.last + 1, 1); return { ...d, from: a ? a.from : 0, to: b ? b.to : total }; }).filter((d) => d.to - d.from > 0.5 && d.to - d.from < 24);
}
/** A word that is heard right the second time was right. The second listen can only clear a word, never blame one. */
export function settle(j, expected, d, heard) {
  const a = Math.max(0, d.first - 8), b = Math.min(expected.length, d.last + 9), k = judge(expected.slice(a, b), heard); let n = 0;
  for (let i = d.first; i <= d.last; i++) if (['near', 'bad', 'miss'].includes(j.state[i]) && ['ok', 'soft'].includes(k.state[i - a])) { j.state[i] = 'soft'; n++; }
  return n;
}
