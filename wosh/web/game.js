import { Mirror, EFFECTS, SOUND_OF, PTS, faceFrom, blend } from './warp.js';
import { audio } from './sound.js';
import { W, LANGS, NAMES } from './words.js';
import { woodFace, WOOD_POINTS } from './wood.js';

const $ = i => document.getElementById(i), APP = window.StoneApp || null, native = o => APP.postMessage(JSON.stringify(o));
const STORE = 'https://play.google.com/store/apps/details?id=com.stoneface.duel', SITE = 'https://stoneface.acc-zaghloulsaad.workers.dev';
const mem = { get(k) { try { return localStorage.getItem(k); } catch (e) { return null; } }, set(k, v) { try { localStorage.setItem(k, v); } catch (e) {} } };
const sleep = ms => new Promise(r => setTimeout(r, ms)), clamp = (x, a, b) => Math.max(a, Math.min(b, x));
const mmss = s => Math.floor(s / 60) + ':' + String(Math.floor(s % 60)).padStart(2, '0');
let lang = LANGS.indexOf(mem.get('sf.l') || (navigator.language || 'ar').slice(0, 2)); if (lang < 0) lang = 1;
const t = k => W[k][lang], rtl = () => lang === 0;

/* ---------- tuning ---------- */
const LIMIT = .36, HOLD = .28, STEP = 4.2, MAXT = 90, GONE = 4;       // smile level that loses, for how long, seconds per effect, longest round
const FPS = 12, KEEP = 5.2;                                             // the replay keeps the last seconds of the round

/* ---------- stage ---------- */
const gl = $('gl'), ov = $('ov'), x = ov.getContext('2d'); let mirror = null, SW = 3, SH = 4, cssW = 300, cssH = 400;
function layout() {
  const s = $('stage').getBoundingClientRect(), land = innerWidth > innerHeight * 1.05;[SW, SH] = land ? [4, 3] : [3, 4];
  cssW = Math.floor(Math.min(s.width, s.height * SW / SH)); cssH = Math.floor(cssW * SH / SW); const b = $('box').style; b.width = cssW + 'px'; b.height = cssH + 'px';
  const w = Math.min(720, Math.round(cssW * Math.min(devicePixelRatio || 1, 2))), h = Math.round(w * SH / SW);
  if (gl.width !== w || gl.height !== h) { gl.width = ov.width = w; gl.height = ov.height = h; }
}
addEventListener('resize', layout);

/* ---------- state ---------- */
const G = { mode: 'home', n: 2, t: 0, slots: [null, null], score: [0, 0], ops: [], loser: -1 };
const newSlot = f => ({ f, seen: performance.now(), raw: 0, v: 0, base: 0, over: 0, calm: 0, fx: null, k: 0 });

/* ---------- camera and face reader ---------- */
const video = document.createElement('video'); video.muted = true; video.playsInline = true; video.setAttribute('playsinline', '');
let stream = null, worker = null, ready = false, busy = false, lastT = 0, readMs = 60, dim = 0;
function startReader() {
  if (worker) return; const base = new URL('.', location.href).href;
  worker = new Worker('detector.js', { type: 'module' });
  worker.onmessage = e => { const m = e.data; if (m.ready) ready = true; else if (m.fail) { G.bad = m.fail; } else if (m.faces) { busy = false; readMs = m.ms > readMs ? (readMs + m.ms) / 2 : readMs * .8 + m.ms * .2; onFaces(m.faces); } };
  worker.onerror = e => { G.bad = e.message || 'worker'; };
  worker.postMessage({ init: 1, model: base + 'face_landmarker.task', fileset: { wasmLoaderPath: base + 'wasm/vision_wasm_internal.js', wasmBinaryPath: base + 'wasm/vision_wasm_internal.wasm' } });
}
async function openCamera() {
  if (stream && stream.getVideoTracks()[0]?.readyState === 'live') return;
  stream = await navigator.mediaDevices.getUserMedia({ audio: false, video: { facingMode: 'user', width: { ideal: 1280 }, height: { ideal: 960 }, frameRate: { ideal: 30 } } });
  video.srcObject = stream; await video.play();
}
function closeCamera() { stream?.getTracks().forEach(k => k.stop()); stream = null; video.srcObject = null; }
function crop() {                                                      // part of the camera picture that fills the stage, 0..1
  const vw = video.videoWidth || 4, vh = video.videoHeight || 3, want = SW / SH, have = vw / vh;
  return have > want ? [(1 - want / have) / 2, 0, want / have, 1] : [0, (1 - have / want) / 2, 1, have / want];
}
async function read(now) {
  if (!ready || busy || !video.videoWidth || now - lastT < Math.max(45, readMs * .6)) return; busy = true; lastT = now;
  try { const [cx, cy, cw, ch] = crop(), vw = video.videoWidth, vh = video.videoHeight; const img = await createImageBitmap(video, cx * vw, cy * vh, cw * vw, ch * vh, { resizeWidth: 384, resizeHeight: Math.round(384 * SH / SW) }); worker.postMessage({ img, t: now, pts: PTS }, [img]); } catch (e) { busy = false; }
}
function onFaces(list) {
  const H = SH / SW, now = performance.now(), found = list.map(o => ({ f: faceFrom(o.p, H, true), raw: o.smile + Math.max(0, o.jaw - .35) * .35 })).sort((a, b) => b.f.w - a.f.w).slice(0, G.n);
  const S = G.slots, d = (a, b) => Math.hypot(a.f.c[0] - b.f.c[0], a.f.c[1] - b.f.c[1]);
  if (G.n === 1) { if (found[0]) put(0, found[0]); }
  else if (!S[0] || !S[1] || G.mode === 'align') { found.sort((a, b) => a.f.c[0] - b.f.c[0]); if (found.length === 2) { put(0, found[0]); put(1, found[1]); } else if (found[0]) { const i = found[0].f.c[0] < .5 ? 0 : 1; put(i, found[0]); } }
  else if (found.length === 2) { const same = d(S[0], found[0]) + d(S[1], found[1]), cross = d(S[0], found[1]) + d(S[1], found[0]); put(0, found[same <= cross ? 0 : 1]); put(1, found[same <= cross ? 1 : 0]); }
  else if (found[0]) put(d(S[0], found[0]) <= d(S[1], found[0]) ? 0 : 1, found[0]);
  function put(i, o) { const s = S[i]; if (!s) { S[i] = newSlot(o.f); S[i].raw = o.raw; } else { const gap = (now - s.seen) / 1000; s.f = gap > .6 ? o.f : blend(s.f, o.f, .62); s.raw = o.raw; s.dt = Math.min(.3, gap); s.seen = now; s.fresh = true; } }
  judge(now);
}

/* ---------- rules ---------- */
// Some faces look like a small smile at rest: after a few seconds the start rule gets easier, and that level becomes their zero.
const easy = () => .26 + clamp((G.wait || 0) - 4, 0, 5) * .05;
function judge(now) {
  for (let i = 0; i < G.n; i++) {
    const s = G.slots[i]; if (!s || !s.fresh) continue; s.fresh = false; s.v = clamp(s.raw - s.base, 0, 1);
    if (G.mode === 'align') s.calm = s.raw < easy() ? s.calm + s.dt : 0;
    else if (G.mode === 'count') s.base = Math.min(easy() - .04, s.base === 0 ? s.raw : s.base * .7 + s.raw * .3);
    else if (G.mode === 'play' && G.t > .8) { s.hits = s.v > LIMIT ? (s.hits || 0) + 1 : 0; s.over = s.hits ? s.over + s.dt * (s.v > .6 ? 1.6 : 1) : Math.max(0, s.over - s.dt * 1.5); if (s.over > HOLD && s.hits > 1) { lose(i, 'laughed'); return; } }
  }
}
async function begin(n) {
  audio.start(); G.n = n; G.score = [0, 0];
  if (!stream) {
    if (!mem.get('sf.cam')) { const ok = await askCard('camH', 'camP', 'camY'); if (!ok) return; }
    show('load'); startReader();
    try { if (APP) { native({ camera: 1 }); await cameraAnswer(); } await openCamera(); mem.set('sf.cam', '1'); }
    catch (e) { closeCamera(); show('home'); const again = await askCard('camH', 'camN', APP ? 'camS' : 'retry'); if (again) { if (APP) native({ settings: 1 }); else begin(n); } return; }
  }
  align();
}
let camWait = null; const cameraAnswer = () => new Promise((ok, no) => { camWait = v => { camWait = null; v ? ok() : no(new Error('denied')); }; });
window.stoneCamera = v => camWait && camWait(v);
function align() { G.slots = [null, null]; G.loser = -1; G.t = 0; G.since = performance.now(); G.wait = 0; show('align'); }
async function countdown() {
  show('count'); G.slots.forEach(s => { if (s) { s.base = 0; s.over = 0; s.hits = 0; s.k = 0; s.fx = null; } });
  for (const k of [3, 2, 1]) { if (G.mode !== 'count') return; G.num = k; $('num').hidden = false; $('num').textContent = k; audio.play('tick', 1); await sleep(800); }
  $('num').hidden = true; if (G.mode !== 'count') return; if (!present()) return align();
  G.t = 0; G.step = -1; G.bag = []; frames.reset(); audio.log.length = 0; audio.play('go'); show('play');
}
// A slow phone reads faces less often: wait longer before saying that someone left.
const slack = () => Math.max(700, readMs * 2.2 + 300);
const present = () => { const now = performance.now(); for (let i = 0; i < G.n; i++) if (!G.slots[i] || now - G.slots[i].seen > slack()) return false; return true; };
function nextFx() {
  const names = Object.keys(EFFECTS).filter(k => G.n === 2 || k !== 'swap');
  const draw = not => { if (!G.bag.length) G.bag = names.slice().sort(() => Math.random() - .5); let i = G.bag.findIndex(k => k !== not && k !== 'swap'); if (i < 0) i = 0; return G.bag.splice(i, 1)[0]; };
  const s = G.slots.slice(0, G.n), both = G.n === 2 && (G.step === 3 || G.step > 4 && Math.random() < .18);
  let first = null; for (const q of s) { if (!q) continue; const f = both ? 'swap' : draw(q.fx && q.fx[0]); q.fx = [f]; if (G.step >= 5 && !both) { const g = ['bigMouth', 'bigEyes', 'jelly', 'swirl', 'tall', 'flat'].filter(k => k !== f); q.fx.push(g[Math.floor(Math.random() * g.length)]); } q.k = 0; first ??= f; }
  if (first) audio.play(SOUND_OF[first]); const o = s[1]?.fx?.[0]; if (o && !both) setTimeout(() => G.mode === 'play' && audio.play(SOUND_OF[o]), 700);
}
function lose(i, why) {
  if (G.mode !== 'play') return; G.loser = i; G.why = why; G.at = performance.now(); if (G.n === 2) G.score[1 - i]++; finish();
}
function finish() {
  G.mode = 'freeze'; audio.play('stamp'); try { navigator.vibrate?.(200); } catch (e) {}
  const best = +mem.get('sf.best') || 0; G.rec = G.n === 1 && G.t > best; if (G.rec) mem.set('sf.best', G.t.toFixed(1)); G.best = Math.max(best, G.t);
  setTimeout(() => { if (G.mode === 'freeze') { audio.play(G.n === 1 || G.loser >= 0 ? 'lose' : 'win'); } }, 350);
  setTimeout(() => { if (G.mode === 'freeze') { show('over'); replay.start(); } }, 1700);
}

/* ---------- last seconds, kept as small pictures ---------- */
const frames = {
  pool: [], list: [], last: 0,
  reset() { this.pool.push(...this.list.map(f => f.c)); this.list = []; this.last = 0; },
  add(now) { if (now - this.last < 1000 / FPS) return; this.last = now; const c = this.pool.pop() || document.createElement('canvas'), w = 420, h = Math.round(420 * SH / SW); if (c.width !== w || c.height !== h) { c.width = w; c.height = h; } const k = c.getContext('2d', { alpha: false }); k.drawImage(gl, 0, 0, w, h); k.drawImage(ov, 0, 0, w, h); this.list.push({ c, t: now }); while (this.list.length > FPS * KEEP) this.pool.push(this.list.shift().c); }
};
const replay = {
  clip: null, on: false, busy: false,
  start() {
    this.on = true; this.t0 = performance.now(); this.clip = null; this.len = Math.max(.6, frames.list.length / FPS) + 1.9; this.cues = audio.log.slice().map(([at, n]) => [(at - (frames.list[0]?.t || at)) / 1000, n]).filter(q => q[0] >= 0 && q[0] < this.len); this.first = true; this.record();
  },
  stop() { this.on = false; try { this.rec?.state === 'recording' && this.rec.stop(); } catch (e) {} },
  frame(now) { const p = ((now - this.t0) / 1000) % this.len, L = frames.list, i = Math.min(L.length - 1, Math.floor(p * FPS)), end = p * FPS >= L.length; return { p, f: L[i], end, k: end ? clamp((p - L.length / FPS) * 5, 0, 1) : 0 }; },
  record() {
    const type = ['video/mp4;codecs=avc1.42E01E,mp4a.40.2', 'video/mp4;codecs=avc1.42E01F,opus', 'video/mp4', 'video/webm;codecs=vp8,opus', 'video/webm'].find(k => window.MediaRecorder && MediaRecorder.isTypeSupported(k)); if (!type || !frames.list.length) { this.clip = 'none'; return label(); }
    const c = this.c ??= document.createElement('canvas'); c.width = 540; c.height = 960; const st = c.captureStream(24); audio.stream?.getAudioTracks().forEach(k => st.addTrack(k.clone()));
    const parts = []; let r; try { r = this.rec = new MediaRecorder(st, { mimeType: type, videoBitsPerSecond: 2600000 }); } catch (e) { this.clip = 'none'; return label(); }
    r.ondataavailable = e => e.data.size && parts.push(e.data); r.onstop = () => { this.busy = false; st.getTracks().forEach(k => k.stop()); if (!this.cut && parts.length) this.clip = new Blob(parts, { type: type.split(';')[0] }); label(); };
    this.cut = false; this.busy = true; label(); for (const [at, n] of this.cues) setTimeout(() => this.on && this.busy && audio.play(n, 1), at * 1000); r.start(500); setTimeout(() => { if (r.state === 'recording') r.stop(); }, this.len * 1000 + 120);
  },
  paint(f) {                                                           // the clip people share: title, picture, result
    const c = this.c, k = c.getContext('2d'); k.fillStyle = '#ffcb2e'; k.fillRect(0, 0, 540, 960); k.fillStyle = '#241436'; k.textAlign = 'center'; k.direction = rtl() ? 'rtl' : 'ltr'; fit(k, t('who'), 270, 84, 62, 500);
    const h = 500 * SH / SW, y = 112 + (640 - Math.min(666, h)) / 2, dh = Math.min(666, h); k.save(); k.beginPath(); k.roundRect(20, y, 500, dh, 26); k.clip(); if (f.f) k.drawImage(f.f.c, 20, y, 500, dh); stamp(k, 20, y, 500, f.k); k.restore(); k.lineWidth = 8; k.strokeStyle = '#241436'; k.beginPath(); k.roundRect(20, y, 500, dh, 26); k.stroke();
    k.fillStyle = '#241436'; fit(k, f.end ? verdict() : t('title'), 270, 856, 50, 500); k.globalAlpha = .75; fit(k, t('title') + ' · Stone Face', 270, 918, 30, 500); k.globalAlpha = 1;
  }
};
function fit(k, s, X, Y, z, w) { do { k.font = z + 'px Lalezar,"Readex Pro",system-ui'; z -= 2; } while (k.measureText(s).width > w && z > 12); k.fillText(s, X, Y); }
function verdict() { if (G.n === 1) return G.why === 'draw' || G.loser < 0 ? t('ranks')[3] : t('held') + ' ' + mmss(G.t); return G.loser < 0 ? t('draw') : t(G.loser === 0 ? 'winR' : 'winL'); }
function stamp(k, X, Y, w, a) {                                        // red stamp over whoever smiled
  const s = G.loser >= 0 && G.slots[G.loser]; if (!s || a <= 0) return; const f = s.f, z = 1 + (1 - a) * 1.6; k.save(); k.globalAlpha *= a; k.translate(X + clamp(f.c[0], .24, .76) * w, Y + Math.min(f.chin[1] + f.h * .12, SH / SW - .1) * w); k.rotate(-.13); k.scale(z, z); k.direction = rtl() ? 'rtl' : 'ltr';
  const T = t(G.why === 'ran' ? 'ran' : 'laughed'); let p = w * .13; do { k.font = p + 'px Lalezar,"Readex Pro",system-ui'; p -= 2; } while (k.measureText(T).width > w * .5); const tw = k.measureText(T).width + w * .06; k.fillStyle = '#ff4b5c'; k.strokeStyle = '#fff8e6'; k.lineWidth = w * .012; k.beginPath(); k.roundRect(-tw / 2, -p * .72, tw, p * 1.45, p * .25); k.fill(); k.stroke(); k.fillStyle = '#fff8e6'; k.textAlign = 'center'; k.textBaseline = 'middle'; k.fillText(T, 0, p * .06); k.restore();
}

/* ---------- drawing ---------- */
const spring = k => k <= 0 ? 0 : k >= 1 ? 1 : 1 - Math.pow(2, -9 * k) * Math.cos(k * 14);
function opsFor(i, now) {
  const s = G.slots[i]; if (!s?.fx) return []; const o = G.n === 2 ? G.slots[1 - i] : null, k = spring(s.k / .9), out = [];
  for (const n of s.fx) out.push(...EFFECTS[n](s.f, o && o.f, k, now)); return out;
}
let home = { i: 0, at: 0, k: 0 }; const wood = woodFace(), homeNames = ['bigEyes', 'bigMouth', 'tiny', 'swirl', 'fish', 'jelly', 'alien', 'mouthEyes', 'flat', 'cyclops', 'bigNose', 'flip'];
function drawHome(now) {
  const H = SH / SW, T = now / 1000; if (T - home.at > 2.6) { home.at = T; home.i = (home.i + 1) % homeNames.length; home.k = 0; } const rest = T - home.at > 1.9; home.k = clamp(home.k + (rest ? -.09 : .022), 0, 1);
  const c = SW < SH ? [0, 0, 1, 1] : [-.3889, 0, 1.7778, 1], P = WOOD_POINTS.map(([a, b]) => [(a - c[0]) / c[2], (b - c[1]) / c[3]]), f = faceFrom(P, H, false); mirror.draw(wood, c, false, EFFECTS[homeNames[home.i]](f, null, rest ? home.k : spring(home.k), T), T); x.clearRect(0, 0, ov.width, ov.height);
}
function heads(now) {                                                  // smile meter above every head
  const w = ov.width; for (let i = 0; i < G.n; i++) {
    const s = G.slots[i]; if (!s || now - s.seen > slack() + 200) continue; const f = s.f, bw = clamp(f.w * .95, .2, .36) * w, bx = clamp(f.c[0] * w - bw / 2, 8, w - bw - 8), by = clamp((f.top[1] - f.h * .42) * w, 8, ov.height - 40), h = w * .034;
    if (G.mode === 'align') { x.strokeStyle = s.calm > .4 ? '#12b886' : '#ffcb2e'; x.lineWidth = w * .012; x.beginPath(); x.ellipse(f.c[0] * w, f.c[1] * w, f.w * .68 * w, f.h * .72 * w, f.a, 0, 7); x.stroke(); continue; }
    const v = clamp(s.v / LIMIT, 0, 1); x.fillStyle = '#241436'; x.beginPath(); x.roundRect(bx - 5, by - 5, bw + 10, h + 10, h); x.fill(); x.fillStyle = v > .7 ? '#ff4b5c' : v > .35 ? '#ffcb2e' : '#12b886'; x.beginPath(); x.roundRect(bx, by, Math.max(h, bw * v), h, h / 2); x.fill();
  }
}
function loop(now) {
  requestAnimationFrame(loop); const dt = Math.min(.1, (now - (G.last || now)) / 1000); G.last = now;
  if (G.mode === 'home' || G.mode === 'load') return drawHome(now);
  if (G.mode === 'over') { const f = replay.frame(now); if (f.f) { x.clearRect(0, 0, ov.width, ov.height); x.drawImage(f.f.c, 0, 0, ov.width, ov.height); stamp(x, 0, 0, ov.width, f.k); } if (replay.busy) replay.paint(f); return; }
  if (G.mode === 'freeze') { x.clearRect(0, 0, ov.width, ov.height); heads(now); stamp(x, 0, 0, ov.width, clamp((now - G.at) / 220, 0, 1)); return; }
  read(now); const T = now / 1000, H = SH / SW; let ops = [];
  if (G.mode === 'align') {
    const have = present(); if (have) G.wait += dt; const calm = have && G.slots.slice(0, G.n).every(s => s.calm > .9); if (G.bad) return broken(); say(!ready ? 'load' : !have ? (G.n === 2 ? 'align2' : now - G.since > 9000 && dim < 42 ? 'dark' : 'align1') : !calm ? 'serious' : '', have && !calm && G.slots.some(s => s && s.raw >= easy())); if (calm) { countdown(); }
  } else if (G.mode === 'play') {
    const miss = G.slots.slice(0, G.n).findIndex(s => !s || now - s.seen > slack() + 200);
    if (miss >= 0) { say('back', 1); G.away = (G.away || 0) + dt; if (G.away > GONE) { G.away = 0; return lose(miss, 'ran'); } } else { G.away = 0; say(''); G.t += dt; }
    const st = Math.floor(G.t / STEP); if (st !== G.step) { G.step = st; nextFx(); } for (const s of G.slots) if (s) s.k = Math.min(1, s.k + dt); for (let i = 0; i < G.n; i++) ops.push(...opsFor(i, T)); $('clock').textContent = mmss(G.t);
    if (G.t >= MAXT) { G.loser = -1; G.why = 'draw'; mirror.draw(video, crop(), true, ops, T); return finish(); }
  }
  if (video.readyState >= 2) mirror.draw(video, crop(), true, ops, T);
  x.clearRect(0, 0, ov.width, ov.height); heads(now); if (G.mode === 'play') frames.add(now);
}
setInterval(() => { if (G.mode !== 'align' || !video.videoWidth) return; const c = document.createElement('canvas'); c.width = c.height = 8; const k = c.getContext('2d'); k.drawImage(video, 0, 0, 8, 8); const d = k.getImageData(0, 0, 8, 8).data; let s = 0; for (let i = 0; i < d.length; i += 4) s += (d[i] + d[i + 1] + d[i + 2]) / 3; dim = s / 64; }, 2000);

/* ---------- screens ---------- */
let said = null; function say(k, bad) { const key = k + !!bad; if (said === key) return; said = key; const m = $('msg'); m.hidden = !k; if (k) m.firstElementChild.textContent = t(k); m.className = bad ? 'bad' : ''; }
function label() { const b = $('send'); b.disabled = replay.busy; b.textContent = replay.busy ? t('wait') : t('send'); b.hidden = replay.clip === 'none' && !APP && !navigator.share; }
function show(mode) {
  G.mode = mode; said = null; if (mode !== 'over') replay.stop(); const cam = !['home', 'load'].includes(mode), over = mode === 'over'; document.body.className = cam ? 'play' : ''; document.documentElement.lang = LANGS[lang]; document.documentElement.dir = rtl() ? 'rtl' : 'ltr'; document.title = t('title');
  for (const e of document.querySelectorAll('[data-t]')) e.textContent = t(e.dataset.t);
  $('title').hidden = cam; $('score').hidden = !cam || over; $('menu').hidden = $('opts').hidden = mode !== 'home'; $('note').hidden = cam; $('quit').hidden = !cam || over; $('after').hidden = !over; $('num').hidden = true;
  $('lang').textContent = NAMES[lang]; $('snd').textContent = mute ? t('sndOff') : t('sndOn'); $('sL').textContent = G.n === 2 ? G.score[0] : ''; $('sR').textContent = G.n === 2 ? G.score[1] : (+mem.get('sf.best') ? t('best') + ' ' + mmss(+mem.get('sf.best')) : ''); $('sR').style.fontSize = G.n === 1 ? '20px' : ''; $('clock').textContent = mmss(G.t); $('score').dir = 'ltr';
  $('verdict').hidden = !over; if (over) { const s = G.n === 2 ? verdict() + '  ' + (rtl() ? G.score[1] + ' - ' + G.score[0] : G.score[0] + ' - ' + G.score[1]) : verdict() + ' · ' + (G.rec ? t('rec') : rank()); $('verdict').textContent = s; $('verdict').style.fontSize = 'clamp(24px,7.4vw,40px)'; label(); if (APP) native({ win: 1 }); }
  say(mode === 'load' ? 'load' : ''); layout();
}
const rank = () => t('ranks')[G.t < 10 ? 0 : G.t < 22 ? 1 : G.t < 45 ? 2 : 3];
function askCard(h, p, y) { $('ah').textContent = t(h); $('ap').textContent = t(p); $('ay').textContent = t(y); $('ask').hidden = false; return new Promise(r => { G.ask = v => { $('ask').hidden = true; G.ask = null; r(v); }; $('ay').onclick = () => G.ask(true); $('an').onclick = () => G.ask(false); }); }
async function broken() { closeCamera(); worker?.terminate(); worker = null; ready = busy = false; const why = G.bad; G.bad = null; console.error('reader: ' + why); show('home'); await askCard('badH', 'badP', 'retry') && begin(G.n); }
let mute = mem.get('sf.m') === '1'; audio.mute(mute);
$('duo').onclick = () => begin(2); $('solo').onclick = () => begin(1); $('again').onclick = () => { audio.start(); align(); }; const goHome = () => { closeCamera(); G.slots = [null, null]; G.t = 0; show('home'); }; $('home').onclick = goHome; $('stop').onclick = goHome;
$('snd').onclick = () => { mute = !mute; mem.set('sf.m', mute ? '1' : '0'); audio.start(); audio.mute(mute); if (!mute) audio.play('boing', 1); show('home'); };
$('lang').onclick = () => { $('langlist').replaceChildren(...NAMES.map((n, i) => { const b = document.createElement('button'); b.textContent = n; b.onclick = () => { lang = i; mem.set('sf.l', LANGS[i]); $('langs').hidden = true; show('home'); }; return b; })); $('langs').hidden = false; }; $('langs').onclick = e => { if (e.target === $('langs')) $('langs').hidden = true; };
const invite = () => t('tell') + '\n' + STORE;
$('invite').onclick = async () => { if (APP) return native({ share: invite() }); try { if (navigator.share) return await navigator.share({ text: t('tell') + '\n' + SITE }); } catch (e) { if (e.name === 'AbortError') return; } try { await navigator.clipboard.writeText(t('tell') + '\n' + SITE); $('invite').textContent = '✓'; setTimeout(() => show('home'), 1200); } catch (e) {} };
$('send').onclick = async () => {
  const b = replay.clip, text = verdict() + '\n' + (APP ? invite() : t('tell') + '\n' + SITE); if (!b || b === 'none') { if (APP) native({ share: text }); else navigator.share?.({ text }).catch(() => {}); return; } const ext = b.type.includes('mp4') ? 'mp4' : 'webm';
  if (APP) { const s = await new Promise(r => { const f = new FileReader(); f.onload = () => r(f.result.split(',')[1]); f.readAsDataURL(b); }); return native({ share: text, file: s, name: 'stone-face.' + ext, mime: b.type }); }
  const file = new File([b], 'stone-face.' + ext, { type: b.type }); try { if (navigator.canShare?.({ files: [file] })) return await navigator.share({ files: [file], text }); } catch (e) { if (e.name === 'AbortError') return; }
  const a = document.createElement('a'); a.href = URL.createObjectURL(b); a.download = file.name; a.click(); setTimeout(() => URL.revokeObjectURL(a.href), 9000);
};
window.stoneBack = () => { if (G.ask) { G.ask(false); return true; } if (!$('langs').hidden) { $('langs').hidden = true; return true; } if (G.mode !== 'home') { goHome(); return true; } return false; };
window.stonePause = () => { audio.pause(); if (!['home', 'load'].includes(G.mode)) { if (G.mode === 'over') replay.stop(); G.paused = G.mode; closeCamera(); } };
window.stoneResume = async () => { audio.resume(); if (!G.paused) return; const m = G.paused; G.paused = null; if (m === 'over') { frames.list.length ? (replay.on = true) : goHome(); return; } show('load'); try { await openCamera(); align(); } catch (e) { goHome(); } };
document.addEventListener('visibilitychange', () => document.hidden ? window.stonePause() : window.stoneResume());
addEventListener('contextmenu', e => e.preventDefault());

layout(); document.fonts?.load?.('40px Lalezar', 'وش Stone 0123').catch(() => {});
try { mirror = new Mirror(gl); gl.addEventListener('webglcontextlost', e => { e.preventDefault(); location.reload(); }); show('home'); requestAnimationFrame(loop); } catch (e) { show('home'); askCard('badH', 'badP', 'retry').then(() => location.reload()); }
// ?demo plays the game with two drawn friends in place of the camera (used by the tests).
const demo = new URLSearchParams(location.search).get('demo');
if (demo !== null) {
  const { FRIENDS, friend, room } = await import('./puppets.js'), c = document.createElement('canvas'); c.width = 960; c.height = 1280; const k = c.getContext('2d'), P = window.P = [{}, {}]; window.show2 = [1, 1];
  const d = () => { const T = performance.now() / 1000; k.save(); k.scale(4 / 3, 4 / 3); room(k, 720, 960); if (show2[0]) friend(k, FRIENDS[0], 205 + Math.sin(T * .9) * 6, 470 + Math.sin(T * 1.3) * 4, 1.32, { tilt: Math.sin(T * .7) * .04, blink: T % 3.1 < .12 ? 1 : 0, ...P[0] }); if (show2[1]) friend(k, FRIENDS[1], show2[0] ? 520 + Math.sin(T * .8) * 6 : 360, 485 + Math.sin(T * 1.1) * 4, 1.3, { tilt: Math.sin(T * .8 + 1) * .04, blink: T % 3.7 < .12 ? 1 : 0, ...P[1] }); k.restore(); };
  setInterval(d, 33); d(); navigator.mediaDevices.getUserMedia = async () => c.captureStream(30);
  if (demo === 'auto') { mem.set('sf.cam', '1'); begin(2); const w = setInterval(() => { if (G.mode === 'play' && G.t > 6) { P[1] = { smile: 1, open: .5 }; } if (G.mode === 'over') { clearInterval(w); console.log('DEMO loser=' + G.loser + ' t=' + G.t.toFixed(1) + ' read=' + Math.round(readMs) + 'ms'); setTimeout(() => console.log('DEMO clip=' + (replay.clip && replay.clip.type ? replay.clip.type + ' ' + replay.clip.size : replay.clip)), 9500); } }, 300); }
}
window.__stone = { G, frames, replay, get ready() { return ready; }, get ms() { return readMs; }, begin, setStream(s) { stream = s; video.srcObject = s; return video.play(); }, video, startReader, align };
