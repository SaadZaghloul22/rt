// The four model parts live on the tasmee-assets branch, at one fixed commit, so what the phone loads can never change under it.
const FROM = 'https://raw.githubusercontent.com/SaadZaghloul22/rt/d336fca2685e8fbf951910d09c1c3e6506e06caf/model.part';
export default {
  async fetch(req, env) {
    const part = new URL(req.url).pathname.match(/^\/model\/(0[0-3])$/);
    if (!part || req.method !== 'GET') return env.ASSETS.fetch(req);
    const r = await fetch(FROM + part[1], { cf: { cacheEverything: true, cacheTtl: 31536000 } });
    if (!r.ok) return new Response('model part not available', { status: 502 });
    return new Response(r.body, { headers: { 'content-type': 'application/octet-stream', 'cache-control': 'public, max-age=31536000, immutable', 'cross-origin-resource-policy': 'same-origin', 'x-size': r.headers.get('content-length') || '' } });
  },
};
