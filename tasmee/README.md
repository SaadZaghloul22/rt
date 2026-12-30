# تسميع (trial)

A page that listens to someone reciting from memory and marks forgotten or changed words. Everything runs on the phone; no sound leaves it.

- `web/hear.js` sound → words (cuts at the reciter's pauses, second listen for doubtful words)
- `web/match.js` words → the Quran text (repeats, going back, skipped, changed letters)
- `web/engine.js` the model in a worker (onnxruntime-web), `web/app.js` the page
- `server/` Cloudflare Worker "tasmee": static files plus the model parts from branch `tasmee-model`
- measuring: branch `tasmee-eval`, results on `tasmee-assets`

Quran text: Tanzil (verbatim, see `web/TANZIL-NOTICE.txt`). Model: Tilawi FastConformer by Muhammed Durakovic, from NVIDIA stt_ar_fastconformer_hybrid_large_pcd_v1.0, CC BY 4.0. Font: Amiri Quran, OFL.
