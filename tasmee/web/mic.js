// Takes the microphone's sound and hands it over in quarter seconds, at 16000 samples a second.
class Mic extends AudioWorkletProcessor {
  constructor() { super(); this.step = sampleRate / 16000; this.pos = 0; this.sum = 0; this.n = 0; this.buf = new Float32Array(4000); this.k = 0; }
  put(v) { this.buf[this.k++] = v; if (this.k === 4000) { this.port.postMessage(this.buf, [this.buf.buffer]); this.buf = new Float32Array(4000); this.k = 0; } }
  process(inputs) {
    const c = inputs[0][0]; if (!c) return true;
    if (this.step === 1) { for (let i = 0; i < c.length; i++) this.put(c[i]); return true; }
    for (let i = 0; i < c.length; i++) { this.sum += c[i]; this.n++; this.pos++; if (this.pos >= this.step) { this.pos -= this.step; this.put(this.sum / this.n); this.sum = 0; this.n = 0; } }
    return true;
  }
}
registerProcessor('mic', Mic);
