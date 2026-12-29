// Every sound is made here, so there are no audio files. Sounds go to the speaker and to the recorded clip.
let A = null, bus = null, tap = null, muted = false; const log = [];
export const audio = {
  get ctx() { return A; }, get stream() { return tap && tap.stream; }, log,
  start() { if (!A) try { A = new (window.AudioContext || window.webkitAudioContext)(); const c = A.createDynamicsCompressor(); bus = A.createGain(); spk = A.createGain(); tap = A.createMediaStreamDestination(); bus.connect(c); c.connect(spk); c.connect(tap); spk.connect(A.destination); spk.gain.value = muted ? 0 : 1; } catch (e) { A = null; } A?.resume?.(); },
  mute(v) { muted = v; if (A) spk.gain.value = v ? 0 : 1; }, pause() { A?.suspend?.(); }, resume() { A?.resume?.(); },
  play(n, quiet) { if (!A || !S[n]) return; if (!quiet) { log.push([performance.now(), n]); if (log.length > 40) log.shift(); } try { S[n](A.currentTime + .01); } catch (e) {} }
};
let spk = null;
const env = (g, t, a, d, v) => { g.gain.setValueAtTime(.0001, t); g.gain.exponentialRampToValueAtTime(v, t + a); g.gain.exponentialRampToValueAtTime(.0001, t + a + d); };
function osc(type, t, d, v, pts, vib) { const o = A.createOscillator(), g = A.createGain(); o.type = type; pts.forEach(([x, f], i) => i ? o.frequency.exponentialRampToValueAtTime(f, t + x) : o.frequency.setValueAtTime(f, t)); if (vib) { const l = A.createOscillator(), m = A.createGain(); l.frequency.value = vib[0]; m.gain.value = vib[1]; l.connect(m).connect(o.frequency); l.start(t); l.stop(t + d + .1); } env(g, t, .012, d, v); o.connect(g).connect(bus); o.start(t); o.stop(t + d + .1); return o; }
let nz; function noise(t, d, v, f, q = 1, type = 'bandpass', am) { if (!nz) { nz = A.createBuffer(1, A.sampleRate, A.sampleRate); const b = nz.getChannelData(0); for (let i = 0; i < b.length; i++) b[i] = Math.random() * 2 - 1; } const s = A.createBufferSource(), b = A.createBiquadFilter(), g = A.createGain(); s.buffer = nz; s.loop = true; b.type = type; b.frequency.value = f; b.Q.value = q; env(g, t, .01, d, v); s.connect(b).connect(g); let out = g; if (am) { const h = A.createGain(), l = A.createOscillator(); h.gain.value = .5; l.type = 'square'; l.frequency.value = am; const m = A.createGain(); m.gain.value = .5; l.connect(m).connect(h.gain); l.start(t); l.stop(t + d + .1); g.connect(h); out = h; } out.connect(bus); s.start(t); s.stop(t + d + .1); }
const S = {
  tick: t => osc('square', t, .07, .12, [[0, 880]]), go: t => { osc('square', t, .3, .16, [[0, 1320]]); osc('triangle', t, .35, .2, [[0, 660]]); },
  pop: t => { osc('sine', t, .16, .6, [[0, 260], [.09, 1200]]); osc('sine', t + .2, .16, .6, [[0, 300], [.09, 1500]]); },
  boing: t => osc('triangle', t, .85, .5, [[0, 190], [.12, 420], [.8, 150]], [16, 70]),
  honk: t => { for (const x of [0, .3]) { osc('sawtooth', t + x, .2, .26, [[0, 233], [.18, 210]]); osc('square', t + x, .2, .12, [[0, 311], [.18, 290]]); } },
  horn: t => { osc('sawtooth', t, .7, .24, [[0, 110], [.6, 98]]); osc('sawtooth', t, .7, .2, [[0, 139], [.6, 122]]); },
  up: t => osc('sine', t, .7, .42, [[0, 240], [.68, 1500]], [7, 14]), down: t => osc('sine', t, .7, .42, [[0, 1500], [.68, 220]], [7, 14]),
  squeak: t => { for (const x of [0, .2, .4]) osc('sine', t + x, .13, .32, [[0, 1500], [.06, 2300], [.12, 1700]]); },
  quack: t => { for (const x of [0, .26, .46]) { osc('sawtooth', t + x, .16, .3, [[0, 420], [.05, 520], [.15, 330]], [70, 90]); noise(t + x, .12, .1, 1200, 3); } },
  squash: t => { noise(t, .5, .7, 260, 1.2, 'lowpass', 34); osc('sawtooth', t, .5, .3, [[0, 120], [.48, 62]], [31, 26]); },
  jelly: t => osc('triangle', t, 1, .45, [[0, 200], [.5, 330], [1, 180]], [9, 80]), swirl: t => { osc('sine', t, .5, .36, [[0, 300], [.45, 1100]], [12, 60]); osc('sine', t + .5, .5, .36, [[0, 1100], [.45, 280]], [12, 60]); },
  bubble: t => { for (let i = 0; i < 6; i++) osc('sine', t + i * .1, .08, .4, [[0, 320 + (i * 137 % 260)], [.07, 780 + (i * 91 % 420)]]); },
  alien: t => osc('sine', t, 1, .34, [[0, 620], [.5, 900], [1, 560]], [6, 190]), flip: t => { osc('triangle', t, .22, .4, [[0, 900], [.2, 300]]); osc('triangle', t + .24, .26, .4, [[0, 300], [.24, 950]]); },
  swap: t => { osc('sine', t, .5, .4, [[0, 220], [.48, 1400]]); osc('sine', t, .5, .4, [[0, 1400], [.48, 220]]); noise(t + .46, .2, .3, 900); },
  lose: t => [[0, 392], [.28, 370], [.56, 349], [.84, 311]].forEach(([x, f], i) => osc('sawtooth', t + x, i === 3 ? .9 : .24, .22, [[0, f], [.2, f * .985]], i === 3 ? [6, 12] : null)),
  win: t => [523, 659, 784, 1047].forEach((f, i) => osc('square', t + i * .11, i === 3 ? .4 : .1, .14, [[0, f]])), stamp: t => { noise(t, .12, 1, 180, .7, 'lowpass'); osc('sine', t, .16, .8, [[0, 160], [.14, 50]]); }
};
