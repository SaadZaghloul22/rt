import { spellings, judge, heardKey, alike, doubts, settle } from '/match.js';
const $ = (id) => document.getElementById(id), ar = (n) => String(n).replace(/\d/g, (d) => '٠١٢٣٤٥٦٧٨٩'[d]);
const LETTER = /[\u0621-\u064A\u0671]/, words = (t) => t.split(/\s+/).filter(Boolean);
let Q = null, eng = null, ready = false, mic = null, cur = null, wake = null;
const show = (id) => { for (const s of ['home', 'read', 'result']) $(s).hidden = s !== id; $('dockread').hidden = id !== 'read'; $('dockdone').hidden = id !== 'result'; $('sheet').hidden = true; scrollTo(0, 0); };
const fail = (text) => { $('msg').textContent = text; $('msg').hidden = !text; };
const save = (k, v) => { try { localStorage.setItem(k, v); } catch (_) {} }, saved = (k) => { try { return localStorage.getItem(k); } catch (_) { return null; } };

// ---- choosing the verses
function fill(sel, from, to, pick) { sel.replaceChildren(...Array.from({ length: to - from + 1 }, (_, i) => new Option(from + i, from + i))); sel.value = pick; }
const plain = (s) => s.normalize('NFC').replace(/[\u064B-\u065F\u0670\u06D6-\u06ED\u0640]/g, '').replace(/ٱ/g, 'ا').replace(/بإ$/, 'بأ');
function range(keep) { const n = Q[$('sura').value - 1].v.length, a = keep ? Math.min(+$('from').value || 1, n) : 1; fill($('from'), 1, n, a); const b = keep ? Math.max(a, Math.min(+$('to').value || n, n)) : Math.min(n, 10); fill($('to'), a, n, b); }
async function init() {
  try { const r = await fetch('/quran.json'); if (!r.ok) throw 0; Q = await r.json(); } catch (_) { fail('النص منزّلش. اتأكد من النت وافتح الصفحة تاني.'); $('go').disabled = true; return; }
  $('sura').replaceChildren(...Q.map((s, i) => new Option(`${i + 1}. ${plain(s.n)}`, i + 1)));
  const was = (saved('tasmee') || '1,1,7').split(',').map(Number); $('sura').value = was[0] || 1; range(false); $('from').value = was[1]; range(true); $('to').value = Math.min(was[2], Q[was[0] - 1].v.length); if (!$('to').value) range(true);
  $('sura').onchange = () => range(false); $('from').onchange = () => range(true);
}
function passage(s, from, to) {
  const list = [], out = []; const V = Q[s - 1].v; let top = false;
  for (let y = from; y <= to; y++) {
    let w = words(V[y - 1]);
    if (y === 1 && s !== 1 && s !== 9) { w = w.slice(4); top = true; } // the basmala that opens the surah is shown apart and not judged
    for (const t of w) { if (LETTER.test(t)) { out.push({ text: t, stop: '' }); list.push(spellings(t)); } else if (out.length && out[out.length - 1].num === undefined) out[out.length - 1].stop += ' ' + t; else out.push({ sign: t }); }
    out.push({ num: y });
  }
  return { s, from, to, out, list, top };
}
function draw(box, p, hidden) {
  box.replaceChildren(); p.el = [];
  if (p.top) { const b = document.createElement('span'); b.className = 'basmala'; b.textContent = words(Q[p.s - 1].v[0]).slice(0, 4).join(' '); box.append(b); }
  for (const o of p.out) {
    const e = document.createElement('span');
    if (o.num) { e.className = 'num'; e.textContent = '\u06DD' + ar(o.num); } else if (o.sign) { e.className = 'num'; e.textContent = o.sign; }
    else { e.className = 'w' + (hidden ? ' hide' : ''); e.textContent = o.text; if (o.stop) { const t = document.createElement('span'); t.className = 'stop'; t.textContent = o.stop; e.append(t); } e.dataset.i = p.el.length; p.el.push(e); }
    box.append(e, ' ');
  }
}
// the opening (أعوذ بالله، والبسملة) is not part of the verses
const OPEN = ['أعوذ بالله من الشيطان الرجيم', 'بسم الله الرحمن الرحيم'].map((t) => t.split(' ').map((w) => [heardKey(w)]));
function opening(heard, p) {
  let h = heard; const same = (o) => h.length >= o.length && o.reduce((n, f, i) => n + alike(f, heardKey(h[i])), 0) / o.length > 0.75;
  if (same(OPEN[0])) h = h.slice(5);
  if (p.s !== 1 || p.from !== 1) if (same(OPEN[1])) h = h.slice(4);
  return h;
}

// ---- the engine
function engine() {
  if (eng) return; eng = new Worker('/engine.js');
  eng.onerror = () => stopped('البرنامج مقدرش يشتغل على المتصفح ده. جرّب آخر نسخة من كروم.');
  eng.onmessage = ({ data }) => {
    if (data.t === 'load') { $('bar').style.width = (100 * data.part).toFixed(1) + '%'; $('loadtext').textContent = `بينزّل ملف السمع: ${Math.round(100 * data.part)}%`; }
    if (data.t === 'open') $('loadtext').textContent = 'بيجهّز نفسه، ثواني.';
    if (data.t === 'ready') { ready = true; if (data.threads) save('tasmee-threads', data.threads); if (cur && cur.waiting) begin(); }
    if (data.t === 'words') heardWords(data, false);
    if (data.t === 'done') heardWords(data, true);
    if (data.t === 'again' && cur && cur.doubts) cur.cleared += settle(cur.j, cur.list, cur.doubts[data.id], data.words);
    if (data.t === 'settled' && cur && cur.ending) result(cur);
    if (data.t === 'error') stopped(data.where === 'load' ? 'ملف السمع منزّلش. اتأكد من النت ودوس ابدأ تاني، وهيكمّل من مكانه.' : 'حصل خطأ وقفل التسميع (' + data.text.slice(0, 80) + '). دوس ابدأ تاني.', data.where);
  };
}
function stopped(text, where) { closeMic(); eng && eng.postMessage({ t: 'drop' }); if (where === 'load' || !where) { eng && eng.terminate(); eng = null; ready = false; } cur = null; $('loading').hidden = true; $('go').disabled = false; show('home'); fail(text); }

// ---- the microphone
async function openMic() {
  if (!navigator.mediaDevices || !window.AudioWorkletNode) throw new Error('old');
  const stream = await navigator.mediaDevices.getUserMedia({ audio: { channelCount: 1, echoCancellation: false, noiseSuppression: false, autoGainControl: true } });
  const make = async (opt) => { const ctx = new AudioContext(opt); await ctx.resume(); await ctx.audioWorklet.addModule('/mic.js'); const src = ctx.createMediaStreamSource(stream), node = new AudioWorkletNode(ctx, 'mic', { numberOfOutputs: 0, channelCount: 1, channelCountMode: 'explicit' }); src.connect(node); return { ctx, node }; };
  let m; try { m = await make({ sampleRate: 16000 }); } catch (_) { m = await make({}); }
  stream.getAudioTracks()[0].onended = () => { if (cur && cur.on) finish(); };
  return { ...m, stream };
}
function closeMic() { if (!mic) return; try { mic.node.port.onmessage = null; mic.stream.getTracks().forEach((t) => { t.onended = null; t.stop(); }); mic.ctx.close(); } catch (_) {} mic = null; if (wake) { wake.release().catch(() => {}); wake = null; } }

$('go').onclick = async () => {
  fail(''); $('go').disabled = true; const s = +$('sura').value, a = +$('from').value, b = +$('to').value; save('tasmee', [s, a, b].join());
  cur = passage(s, a, b); if (cur.list.length > 400) { fail('الجزء ده طويل على التجربة. اختار لحد 400 كلمة، يعني حوالي 3 صفحات.'); $('go').disabled = false; cur = null; return; }
  try { mic = await openMic(); } catch (e) { $('go').disabled = false; cur = null; fail(e && e.name === 'NotAllowedError' ? 'محتاج إذن الميكروفون. دوس على القفل جنب عنوان الصفحة واسمح بالميكروفون، وبعدها دوس ابدأ.' : e && e.name === 'NotFoundError' ? 'مفيش ميكروفون ظاهر على الجهاز ده.' : 'المتصفح ده مش بيدعم التسجيل. جرّب آخر نسخة من كروم.'); return; }
  engine(); if (ready) return begin();
  cur.waiting = true; $('loading').hidden = false; $('first').hidden = true; $('loadtext').textContent = 'بيبدأ التحميل.'; eng.postMessage({ t: 'load' });
};
async function begin() {
  const p = cur; p.waiting = false; p.on = true; p.hidden = $('hide').checked; p.state = []; p.reached = 0; p.hints = 0; p.started = Date.now(); p.shown = new Set(); p.votes = {};
  $('loading').hidden = true; $('go').disabled = false; draw($('page'), p, p.hidden); show('read');
  $('what').textContent = `${plain(Q[p.s - 1].n)} ${p.from}–${p.to}`; $('status').textContent = 'اتفضل، سامعك.'; $('stop').disabled = $('hint').disabled = false; $('stop').textContent = 'خلصت';
  eng.postMessage({ t: 'start' });
  if (mic) { mic.ctx.resume(); mic.node.port.onmessage = ({ data }) => { let m = 0; for (let i = 0; i < data.length; i += 8) m += data[i] * data[i]; const v = Math.sqrt(m / (data.length / 8)); $('level').style.width = Math.min(100, v * 700) + '%'; p.loud = Math.max(p.loud || 0, v); if (p.on) eng.postMessage({ t: 'sound', pcm: data }, [data.buffer]); }; }
  try { wake = await navigator.wakeLock.request('screen'); } catch (_) {}
  clock(p);
}
function clock(p) { if (cur !== p || !p.on) return; const s = Math.floor((Date.now() - p.started) / 1000); $('time').textContent = `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`; if (s === 7 && (p.loud || 0) < 0.004) $('status').textContent = 'الصوت واطي أوي. قرّب من الميكروفون.'; if (s >= 600) return finish(); setTimeout(clock, 500, p); }

function heardWords(d, end) {
  const p = cur; if (!p || (!p.on && !p.ending)) return;
  p.heard = opening([...d.words, ...d.pending], p); p.speed = d.speed; p.seconds = d.seconds;
  const j = judge(p.list, p.heard); p.j = j;
  if (end) { // before marking anything, hear the doubtful places once more
    const gone = d.words.length - p.heard.length; p.cleared = 0; p.doubts = doubts(j, d.at.slice(gone), d.seconds).slice(0, 15);
    if (!p.doubts.length) return result(p); $('status').textContent = 'بيسمع الكلمات اللي شك فيها مرة تانية.';
    return eng.postMessage({ t: 'again', list: p.doubts.map((x, id) => ({ id, from: x.from, to: x.to })) });
  }
  const firm = Math.max(0, j.last - 3); let far = 0; // a mistake is shown only once the reciter has moved on
  j.state.forEach((s, i) => { const e = p.el[i], good = s === 'ok' || s === 'soft', off = s === 'bad' || s === 'miss' || s === 'near'; if (good || off) far = i; if (good) e.className = 'w'; else if (off && i < firm) e.className = 'w ' + s; else if (!p.shown.has(i)) e.className = 'w' + (p.hidden ? ' hide' : ''); });
  if (far > p.reached) { p.reached = far; const r = p.el[far].getBoundingClientRect(); if (r.bottom > innerHeight - 170) scrollBy({ top: r.bottom - innerHeight / 2, behavior: 'smooth' }); }
  if (p.heard.length) $('status').textContent = far >= p.list.length - 1 ? 'وصلت لآخر الآيات. دوس خلصت.' : 'سامعك.';
}
$('hint').onclick = () => { const p = cur; if (!p || !p.on) return; const i = p.el.findIndex((e, k) => k >= (p.j ? p.j.last : 0) && e.classList.contains('hide')); if (i < 0) return; p.shown.add(i); p.hints++; p.el[i].className = 'w'; };
function finish() { const p = cur; if (!p || !p.on) return; p.on = false; p.ending = true; $('stop').disabled = $('hint').disabled = true; $('stop').textContent = 'بيراجع…'; $('status').textContent = 'بيراجع آخر الكلام.'; closeMic(); eng.postMessage({ t: 'stop' }); }
$('stop').onclick = finish;

// ---- the result
const SAY = { ok: 'صح', soft: 'صح', near: 'راجعها', bad: 'كلمة تانية', miss: 'نسيتها', none: 'لسه موصلتلهاش' };
function result(p) {
  p.ending = false; const c = { ok: 0, soft: 0, near: 0, bad: 0, miss: 0, none: 0 }; p.j.state.forEach((s) => c[s]++); p.c = c;
  const said = p.list.length - c.none, good = c.ok + c.soft;
  $('nok').textContent = good; $('nmiss').textContent = c.miss; $('nbad').textContent = c.bad; $('nnear').textContent = c.near;
  $('title').textContent = !said ? 'مسمعتش آيات' : good === p.list.length ? 'ما شاء الله، كله صح' : 'نتيجة التسميع';
  $('line').textContent = !said ? 'قرّب من الميكروفون وجرّب تاني، أو اتأكد إن الآيات المختارة هي اللي بتقولها.' : `${plain(Q[p.s - 1].n)} ${p.from}–${p.to}: ${good} كلمة صح من ${said}` + (c.none ? `، ولسه ${c.none} كلمة موصلتلهاش` : '') + (p.hints ? `، ولمّحتلك ${p.hints} مرة` : '') + '.';
  draw($('done'), p, false); p.el.forEach((e, i) => { const s = p.j.state[i]; e.className = 'w' + (s === 'ok' || s === 'soft' ? '' : s === 'none' ? ' hide' : ' ' + s); e.tabIndex = 0; e.setAttribute('role', 'button'); });
  show('result');
}
$('done').onclick = (ev) => { const e = ev.target.closest('.w'); if (e) sheet(+e.dataset.i); };
$('done').onkeydown = (ev) => { if (ev.key === 'Enter' || ev.key === ' ') { const e = ev.target.closest('.w'); if (e) { ev.preventDefault(); sheet(+e.dataset.i); } } };
function sheet(i) {
  const p = cur, s = p.j.state[i], good = s === 'ok' || s === 'soft', heard = p.j.words[i].tries.map((t) => t.txt).join('، ');
  if (s === 'none') return; const word = p.out.filter((o) => o.text)[i].text;
  $('sw').textContent = word; $('ss').textContent = good ? 'البرنامج اعتبرها صح.' : s === 'miss' ? 'البرنامج مسمعهاش.' : `البرنامج سمع: ${heard}`;
  $('s1').textContent = good ? 'لا، أنا غلطت هنا وهو مخدش باله' : 'لا، أنا قلتها صح'; $('s2').textContent = good ? 'أيوه صح' : 'أيوه، غلطت فيها';
  const vote = (v) => () => { p.votes[i] = { v, word, heard, s }; p.el[i].classList.add('mine'); $('sheet').hidden = true; };
  $('s1').onclick = vote(good ? 'missed' : 'blamed'); $('s2').onclick = vote('right'); $('s0').onclick = () => { $('sheet').hidden = true; }; $('sheet').hidden = false; $('s1').focus();
}
$('again').onclick = () => { cur = null; show('home'); };
$('copy').onclick = async () => {
  const p = cur, v = Object.values(p.votes), of = (k) => v.filter((x) => x.v === k), list = (a) => a.map((x) => x.word + (x.heard ? ` (سمع: ${x.heard})` : '')).join(' | ') || 'مفيش';
  const wrong = p.j.state.map((s, i) => (['near', 'bad', 'miss'].includes(s) ? `${p.out.filter((o) => o.text)[i].text} = ${SAY[s]}` : null)).filter(Boolean);
  const text = [`تجربة التسميع: ${plain(Q[p.s - 1].n)} ${p.from}–${p.to}`, `صح ${p.c.ok + p.c.soft} (منهم ${p.c.soft} سمعهم مش واضح)، نسيتها ${p.c.miss}، كلمة تانية ${p.c.bad}، راجعها ${p.c.near}، موصلتش ${p.c.none}`, `علّم على: ${wrong.join(' | ') || 'مفيش'}`, `ظلمني في: ${list(of('blamed'))}`, `غلطة مامسكهاش: ${list(of('missed'))}`, `سمع: ${p.heard.join(' ')}`, `المدة ${Math.round(p.seconds)} ث، السرعة ${p.speed.toFixed(2)}، خيوط ${saved('tasmee-threads') || '?'}، اتراجع عن ${p.cleared || 0}`].join('\n');
  try { await navigator.clipboard.writeText(text); $('copy').textContent = 'اتنسخت'; } catch (_) { const t = document.createElement('textarea'); t.value = text; document.body.append(t); t.select(); const ok = document.execCommand('copy'); t.remove(); $('copy').textContent = ok ? 'اتنسخت' : 'متنسختش'; }
  setTimeout(() => { $('copy').textContent = 'انسخ النتيجة'; }, 2000);
};
document.addEventListener('visibilitychange', () => { if (document.hidden && cur && cur.on && Date.now() - cur.started > 1500) finish(); });
init();
