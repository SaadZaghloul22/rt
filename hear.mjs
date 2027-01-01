// Turns sound into words with times. One window at a time; words that are safely in the past are kept, the rest is heard again
// with more sound after them. Nothing is stored and nothing leaves the device.
export const RATE = 16000;
const FRAME_BLANK = 1024;

/** Greedy CTC decode with the time of every word (seconds from the start of the window). */
export function decodeWords(data, frames, classes, vocab, seconds) {
  const words = []; let prev = -1, cur = null; const step = seconds / frames;
  for (let t = 0; t < frames; t++) {
    let b = 0, m = -Infinity; const o = t * classes;
    for (let c = 0; c < classes; c++) if (data[o + c] > m) { m = data[o + c]; b = c; }
    if (b !== prev && b !== FRAME_BLANK) {
      const piece = vocab[b] || '';
      if (piece !== '<unk>' && piece !== '<blank>') {
        if (piece.startsWith('▁') || !cur) { cur = { text: '', from: t * step, to: t * step }; words.push(cur); }
        cur.text += piece.replace(/▁/g, ''); cur.to = (t + 1) * step;
      }
    } else if (b !== FRAME_BLANK && cur) cur.to = (t + 1) * step;
    prev = b;
  }
  return words.filter((w) => /[\u0621-\u064A]/.test(w.text));
}

export const loudness = (pcm, a = 0, b = pcm.length) => { let s = 0; for (let i = a; i < b; i++) s += pcm[i] * pcm[i]; return Math.sqrt(s / Math.max(1, b - a)); };

const HOP = 0.05; // seconds per loudness step

/**
 * run(pcm) -> {data, frames, classes}. The model hears best when a piece starts and ends in a pause, so the sound is cut where
 * the reciter breathes: words before the last pause are kept for good, and only what comes after it is heard again.
 */
export class Listener {
  constructor(run, vocab, { most = 18, enough = 11, pause = 0.3 } = {}) { this.run = run; this.vocab = vocab; this.most = most; this.enough = enough; this.pause = pause; this.reset(); }
  reset() { this.kept = []; this.cut = 0; this.pending = []; this.loud = []; this.full = 0; this.past = 0; }
  measure(all) { const n = Math.floor(HOP * RATE); while ((this.loud.length + 1) * n <= all.length) { const a = this.loud.length * n; this.loud.push(loudness(all, a, a + n)); } }
  /** The quietest place between two times, and how long the quiet lasts there. */
  quiet(from, to, limit) {
    let a = Math.max(0, Math.floor(from / HOP)), b = Math.min(this.loud.length - 1, Math.ceil(to / HOP)), low = Infinity, at = a, run = 0, best = 0, mid = a;
    for (let i = a; i <= b; i++) { if (this.loud[i] < low) { low = this.loud[i]; at = i; } if (this.loud[i] < limit) { run++; if (run > best) { best = run; mid = i - run / 2; } } else run = 0; }
    return { low, long: best * HOP, at: ((best ? mid : at) + 0.5) * HOP };
  }
  /** Hears one stretch again, from a quiet place to a quiet place. */
  async again(all, from, to) {
    const total = all.length / RATE, a = from <= 0 ? 0 : this.quiet(Math.max(0, from - 1.2), from, 0).at, b = to >= total ? total : this.quiet(to, Math.min(total, to + 1.2), 0).at;
    const pcm = all.subarray(Math.floor(a * RATE), Math.floor(b * RATE)); if (pcm.length < RATE * 0.4) return [];
    const r = await this.run(pcm); return decodeWords(r.data, r.frames, r.classes, this.vocab, pcm.length / RATE).map((x) => x.text);
  }
  limit() { const r = this.loud.slice(-600).sort((x, y) => x - y); return Math.max(0.0012, (r[Math.floor(r.length * 0.85)] || 0) * 0.1); }
  /** Is a full listen worth it now? After a breath, or when a lot has been said without one. */
  due(all) {
    const total = all.length / RATE; this.measure(all); if (total - this.full < 0.3) return false;
    if (total - this.cut >= this.enough) return total - this.full >= 1.2;
    const limit = this.limit(), n = this.loud.length, need = this.pause / HOP; let run = 0;
    for (let i = Math.floor(this.past / HOP); i < n; i++) {
      if (this.loud[i] < limit) { run++; continue; }
      if (run >= need && n - i >= 0.5 / HOP) { this.past = i * HOP; return true; } // he breathed and went on
      run = run >= need ? run : 0; if (run && n - i < 0.5 / HOP) return false; // just starting again
    }
    if (run * HOP >= 0.75) { this.past = total; return true; } // he stopped
    return false;
  }
  /** Between two full listens: hears only the last few seconds, to show the newest words early. What is kept does not change. */
  async glance(all, tail = 4) {
    const total = all.length / RATE, limit = this.limit(); this.measure(all);
    let i = Math.floor(this.cut / HOP); while (i < this.loud.length && this.loud[i] < limit) i++;
    let start = Math.max(this.cut, i * HOP - 0.25); if (i >= this.loud.length) return;
    if (total - start > tail + 1) start = this.quiet(total - tail - 0.6, total - tail + 0.6, 0).at;
    const pcm = all.subarray(Math.floor(start * RATE)); if (pcm.length < RATE * 0.5) return;
    const r = await this.run(pcm), w = decodeWords(r.data, r.frames, r.classes, this.vocab, pcm.length / RATE).map((x) => ({ text: x.text, from: x.from + start, to: x.to + start }));
    const old = this.pending.filter((x) => (x.from + x.to) / 2 < start + 0.25), edge = old.length ? old[old.length - 1].to : 0;
    this.pending = [...old, ...w.filter((x) => (x.from + x.to) / 2 > edge)];
  }
  /** all: every sample since the start. last = the reciter has stopped. Returns the words kept and those still open. */
  async step(all, last = false) {
    const total = all.length / RATE; this.measure(all); this.full = total;
    for (;;) {
      let sorted = this.loud.slice(-600).sort((x, y) => x - y); const high = sorted[Math.floor(sorted.length * 0.85)] || 0, limit = Math.max(0.0012, high * 0.1);
      let i = Math.floor(this.cut / HOP); while (i < this.loud.length && this.loud[i] < limit) i++; // skip the silence in front
      if (i >= this.loud.length) { if (!last) this.cut = Math.max(this.cut, total - 0.4); this.pending = []; break; }
      this.cut = Math.max(this.cut, i * HOP - 0.25);
      const start = this.cut, end = Math.min(total, start + this.most), more = end < total - 0.05, pcm = all.subarray(Math.floor(start * RATE), Math.floor(end * RATE));
      if (pcm.length < RATE * (last ? 0.25 : 0.8)) { this.pending = []; break; }
      const r = await this.run(pcm), w = decodeWords(r.data, r.frames, r.classes, this.vocab, pcm.length / RATE).map((x) => ({ text: x.text, from: x.from + start, to: x.to + start }));
      if (last && !more) { this.kept.push(...w); this.pending = []; this.cut = total; break; }
      let k = 0, at = 0;
      const ends = this.quiet(w.length ? w[w.length - 1].to + 0.1 : start, end, limit);
      if (w.length && ends.long >= 0.7) { k = w.length; at = ends.at; } // he has paused after the last word
      if (!k) for (let j = w.length - 1; j > 0; j--) { const q = this.quiet(w[j - 1].to, w[j].from, limit); if (q.long >= this.pause) { k = j; at = q.at; break; } }
      if (!k && end - start >= this.enough) { let low = Infinity; for (let j = 1; j < w.length; j++) { if (w[j].from > end - 1.2 || w[j].from < start + 3) continue; const q = this.quiet(w[j - 1].to, w[j].from, limit); if (q.low < low) { low = q.low; k = j; at = q.at; } } }
      if (k) { this.kept.push(...w.slice(0, k)); this.cut = at; this.pending = w.slice(k); if (!more && k < w.length) break; if (!more) break; continue; }
      this.pending = w;
      if (!more) break;
      this.kept.push(...w); this.pending = []; this.cut = end; // no place to cut in a very long stretch
    }
    return { words: this.kept.map((x) => x.text), pending: this.pending.map((x) => x.text), at: last ? this.kept.map((x) => ({ from: x.from, to: x.to })) : null };
  }
}
