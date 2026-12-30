// Runs the speech model on the device. The sound stays in this worker's memory and is never sent anywhere.
importScripts('/ort/ort.wasm.min.js');
const SIZES = [24000000, 24000000, 24000000, 16307366], TOTAL = SIZES.reduce((a, b) => a + b), STORE = 'tasmee-model-1';
let hear = null, listener = null, session = null, sound = new Float32Array(16000 * 60), used = 0, seen = 0, busy = false, ending = false, open = false, spent = 0, worked = 0, round = 0;

async function part(i, tell) {
  const url = '/model/0' + i; let store = null, r = null;
  try { store = await caches.open(STORE); r = await store.match(url); } catch (_) {}
  if (r) { const b = new Uint8Array(await r.arrayBuffer()); if (b.length === SIZES[i]) { tell(b.length); return b; } }
  for (let turn = 0; ; turn++) {
    let got = 0;
    try {
      r = await fetch(url); if (!r.ok) throw new Error('http ' + r.status);
      const out = new Uint8Array(SIZES[i]), rd = r.body.getReader();
      for (;;) { const { done, value } = await rd.read(); if (done) break; if (got + value.length > out.length) throw new Error('size'); out.set(value, got); got += value.length; tell(value.length); }
      if (got !== out.length) throw new Error('cut');
      try { if (store) await store.put(url, new Response(out.slice().buffer)); } catch (_) {}
      return out;
    } catch (e) { tell(-got); if (turn === 2) throw e; await new Promise((f) => setTimeout(f, 1500 * (turn + 1))); }
  }
}
async function load() {
  if (session) return postMessage({ t: 'ready' });
  let got = 0, last = 0;
  const tell = (n) => { got += n; const now = Date.now(); if (now - last > 150 || got === TOTAL) { last = now; postMessage({ t: 'load', part: got / TOTAL }); } };
  const model = new Uint8Array(TOTAL); let at = 0;
  for (let i = 0; i < 4; i++) { model.set(await part(i, tell), at); at += SIZES[i]; }
  postMessage({ t: 'open' });
  hear = await import('/hear.js');
  const vocab = await (await fetch('/vocab.json')).json();
  ort.env.wasm.wasmPaths = '/ort/'; ort.env.logLevel = 'error';
  ort.env.wasm.numThreads = self.crossOriginIsolated ? Math.max(1, Math.min(4, navigator.hardwareConcurrency || 2)) : 1;
  session = await ort.InferenceSession.create(model, { executionProviders: ['wasm'], graphOptimizationLevel: 'all' });
  const run = async (pcm) => {
    const t = performance.now();
    const r = await session.run({ audio_signal: new ort.Tensor('float32', pcm.slice(), [1, pcm.length]), length: new ort.Tensor('int64', BigInt64Array.from([BigInt(pcm.length)]), [1]) });
    spent += performance.now() - t; worked += pcm.length / 16;
    const o = r.log_probs, res = { data: o.data, frames: o.dims[1], classes: o.dims[2] }; return res;
  };
  await run(new Float32Array(16000)); spent = worked = 0; // the first run is slow, get it out of the way
  listener = new hear.Listener(run, vocab, {});
  postMessage({ t: 'ready', threads: ort.env.wasm.numThreads });
}
let soon = 0;
const plan = () => { clearTimeout(soon); soon = setTimeout(pump, 40); }; // the model blocks this thread: first take in all the sound that queued up meanwhile
async function pump() {
  if (busy || !open) return; const mine = round;
  if (!ending && used - seen < 16000 * 1.2) return;
  busy = true; const end = ending; seen = used;
  try { const r = await listener.step(sound.subarray(0, used), end); if (mine === round) postMessage({ t: end ? 'done' : 'words', words: r.words, pending: r.pending, at: r.at, seconds: used / 16000, speed: worked ? spent / worked : 0 }); if (end && mine === round) open = false; }
  catch (e) { postMessage({ t: 'error', where: 'listen', text: String(e && e.message || e) }); }
  busy = false; if (open) plan();
}
onmessage = async ({ data }) => {
  try {
    if (data.t === 'load') await load();
    if (data.t === 'start') { round++; while (busy) await new Promise((f) => setTimeout(f, 50)); listener.reset(); used = seen = 0; spent = worked = 0; ending = false; open = true; }
    if (data.t === 'sound' && open && !ending) {
      if (used + data.pcm.length > sound.length) { const more = new Float32Array(sound.length * 2); more.set(sound.subarray(0, used)); sound = more; }
      sound.set(data.pcm, used); used += data.pcm.length; plan();
    }
    if (data.t === 'stop') { ending = true; plan(); }
    if (data.t === 'again') { const mine = round; for (const d of data.list) { const words = await listener.again(sound.subarray(0, used), d.from, d.to); if (mine !== round) return; postMessage({ t: 'again', id: d.id, words }); } postMessage({ t: 'settled' }); }
    if (data.t === 'drop') { round++; open = false; }
  } catch (e) { postMessage({ t: 'error', where: data.t, text: String(e && e.message || e) }); }
};
