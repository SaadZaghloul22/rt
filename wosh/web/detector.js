// Runs the face reader off the main thread, so the picture stays smooth. Nothing here touches the network.
import { FaceLandmarker } from './vision_bundle.mjs';
let L = null, ts = 0;
// The library tries to send usage numbers to Google. This game sends nothing, so anything that is not our own file is refused.
const own = self.fetch.bind(self), mine = u => new URL(typeof u === 'string' ? u : u.url || u.href || String(u), location.href).origin === location.origin;
self.fetch = (u, o) => mine(u) ? own(u, o) : Promise.resolve(new Response('', { status: 204 }));
if (self.navigator.sendBeacon) self.navigator.sendBeacon = () => true;
const Send = XMLHttpRequest.prototype.open; XMLHttpRequest.prototype.open = function (m, u, ...r) { if (!mine(u)) throw new Error('blocked'); return Send.call(this, m, u, ...r); };
// A module worker has no importScripts: hand the library a loader that runs the plain script in the global scope.
self.import = async u => { const code = await (await fetch(u)).text(); (0, eval)(code + '\n;self.ModuleFactory = ModuleFactory;'); };
onmessage = async e => {
  const m = e.data;
  if (m.init) {
    try {
      L = await FaceLandmarker.createFromOptions(m.fileset, { baseOptions: { modelAssetPath: m.model, delegate: 'CPU' }, runningMode: 'VIDEO', numFaces: 2, outputFaceBlendshapes: true, minFaceDetectionConfidence: 0.5, minFacePresenceConfidence: 0.5, minTrackingConfidence: 0.5 });
      postMessage({ ready: 1 });
    } catch (err) { postMessage({ fail: String(err && err.message || err) }); }
    return;
  }
  const t = performance.now(); let faces = [];
  try {
    ts = Math.max(ts + 1, Math.round(m.t)); const r = L.detectForVideo(m.img, ts);
    faces = r.faceLandmarks.map((f, i) => { const s = {}; for (const c of r.faceBlendshapes[i]?.categories || []) s[c.categoryName] = c.score;
      return { p: m.pts.map(k => [f[k].x, f[k].y]), smile: ((s.mouthSmileLeft || 0) + (s.mouthSmileRight || 0)) / 2, jaw: s.jawOpen || 0 }; });
  } catch (err) { postMessage({ err: String(err && err.message || err) }); }
  m.img.close?.(); postMessage({ faces, ms: performance.now() - t, t: m.t });
};
