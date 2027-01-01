import ort from 'onnxruntime-node'; import os from 'node:os';
for (const th of [1, 2, 4]) { const s = await ort.InferenceSession.create(process.env.MODEL, { intraOpNumThreads: th }), out = {};
  for (const sec of [2, 4, 8, 16]) { const p = new Float32Array(sec * 16000).map((_, i) => .1 * Math.sin(i / 9) * Math.sin(i / 3000)), go = () => s.run({ audio_signal: new ort.Tensor('float32', p, [1, p.length]), length: new ort.Tensor('int64', BigInt64Array.from([BigInt(p.length)]), [1]) }); await go(); const t = performance.now(); for (let i = 0; i < 5; i++) await go(); out[sec + 's'] = Math.round((performance.now() - t) / 5); }
  console.log(os.arch(), os.cpus()[0]?.model, 'threads', th, JSON.stringify(out)); }
