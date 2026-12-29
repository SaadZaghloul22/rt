// The funny mirror: one fragment shader that bends the picture around the points of each face.
// Units: x runs 0..1 across the stage, y runs 0..H (H = height / width).
export const MAX = 22;
const VS = 'attribute vec2 a;varying vec2 v;void main(){v=a*.5+.5;gl_Position=vec4(a,0.,1.);}';
const FS = `precision highp float;varying vec2 v;uniform sampler2D tex;uniform float H;uniform vec4 crop;uniform float mirror;uniform int n;
uniform vec4 A[${MAX}];uniform vec4 B[${MAX}];uniform float tm;uniform vec4 tint;
vec4 pick(vec2 p){vec2 u=vec2(mix(p.x,1.-p.x,mirror),p.y/H);u=clamp(u,.001,.999);return texture2D(tex,crop.xy+u*crop.zw);}
void main(){vec2 o=vec2(v.x,(1.-v.y)*H),p=o;vec4 over=vec4(0.);
 for(int i=0;i<${MAX};i++){if(i>=n)break;vec4 a=A[i],b=B[i];vec2 q=p-a.yz;float r=a.w;
  if(a.x<.5){float d=length(q)/r;if(d<1.){float f=1.-d*d;f*=f;p=a.yz+q*(1.-b.x*f);}}
  else if(a.x<1.5){float d=length(q)/r;if(d<1.){float f=(1.-d)*(1.-d)*b.x,s=sin(f),c=cos(f);p=a.yz+vec2(q.x*c-q.y*s,q.x*s+q.y*c);}}
  else if(a.x<2.5){float d=length(q)/r;if(d<1.){float f=1.-d*d;f=f*f;vec2 e=vec2(cos(b.x),sin(b.x)),g=vec2(-e.y,e.x);float s=dot(q,e),t=dot(q,g);p=a.yz+e*s*mix(1.,b.y,f)+g*t*mix(1.,b.z,f);}}
  else if(a.x<3.5){float d=length(q)/r;if(d<1.){float f=1.-d*d;p-=b.xy*f*f;}}
  else if(a.x<4.5){float d=length(q)/r;if(d<1.){float f=1.-d;p+=vec2(sin(q.y/r*b.y+tm*b.z),cos(q.x/r*b.y*.8+tm*b.z*1.3))*b.x*f;}}
  else{vec2 w=o-a.yz;float asp=b.w-floor(b.w/10.)*10.;float d=length(vec2(w.x,w.y/asp))/r;
   if(d<1.){float ang=floor(b.w/10.)*.1,s=sin(ang),c=cos(ang);vec2 k=vec2(w.x*c-w.y*s,w.x*s+w.y*c)/b.z;vec4 t=pick(b.xy+k);float m=1.-smoothstep(.68,1.,d);over=mix(over,vec4(t.rgb,1.),m);}}
 }
 vec4 col=pick(p);col.rgb=col.rgb*(1.-over.a)+over.rgb;col.rgb=mix(col.rgb,tint.rgb,tint.a);gl_FragColor=vec4(col.rgb,1.);}`;

export class Mirror {
  constructor(canvas) {
    this.c = canvas; const g = this.g = canvas.getContext('webgl', { alpha: false, antialias: false, preserveDrawingBuffer: true, powerPreference: 'high-performance' });
    if (!g) throw new Error('webgl');
    const sh = (t, s) => { const o = g.createShader(t); g.shaderSource(o, s); g.compileShader(o); if (!g.getShaderParameter(o, g.COMPILE_STATUS)) throw new Error(g.getShaderInfoLog(o)); return o; };
    const p = g.createProgram(); g.attachShader(p, sh(g.VERTEX_SHADER, VS)); g.attachShader(p, sh(g.FRAGMENT_SHADER, FS)); g.linkProgram(p);
    if (!g.getProgramParameter(p, g.LINK_STATUS)) throw new Error(g.getProgramInfoLog(p)); g.useProgram(p);
    const b = g.createBuffer(); g.bindBuffer(g.ARRAY_BUFFER, b); g.bufferData(g.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), g.STATIC_DRAW);
    const l = g.getAttribLocation(p, 'a'); g.enableVertexAttribArray(l); g.vertexAttribPointer(l, 2, g.FLOAT, false, 0, 0);
    this.t = g.createTexture(); g.bindTexture(g.TEXTURE_2D, this.t);
    for (const [k, v] of [[g.TEXTURE_WRAP_S, g.CLAMP_TO_EDGE], [g.TEXTURE_WRAP_T, g.CLAMP_TO_EDGE], [g.TEXTURE_MIN_FILTER, g.LINEAR], [g.TEXTURE_MAG_FILTER, g.LINEAR]]) g.texParameteri(g.TEXTURE_2D, k, v);
    this.u = n => g.getUniformLocation(p, n); this.loc = Object.fromEntries(['H', 'crop', 'mirror', 'n', 'A', 'B', 'tm', 'tint'].map(n => [n, this.u(n)]));
    this.a = new Float32Array(MAX * 4); this.b = new Float32Array(MAX * 4);
  }
  draw(src, crop, mirror, ops, time, tint = [0, 0, 0, 0]) {
    const g = this.g, L = this.loc, n = Math.min(MAX, ops.length);
    g.viewport(0, 0, this.c.width, this.c.height); g.bindTexture(g.TEXTURE_2D, this.t);
    try { g.texImage2D(g.TEXTURE_2D, 0, g.RGB, g.RGB, g.UNSIGNED_BYTE, src); } catch (e) { return; }
    for (let i = 0; i < n; i++) { this.a.set(ops[i].a, i * 4); this.b.set(ops[i].b, i * 4); }
    g.uniform1f(L.H, this.c.height / this.c.width); g.uniform4fv(L.crop, crop); g.uniform1f(L.mirror, mirror ? 1 : 0); g.uniform1i(L.n, n);
    g.uniform4fv(L.A, this.a); g.uniform4fv(L.B, this.b); g.uniform1f(L.tm, time); g.uniform4fv(L.tint, tint); g.drawArrays(g.TRIANGLES, 0, 3);
  }
}

/* ---------- building blocks ---------- */
const op = (type, c, r, b0 = 0, b1 = 0, b2 = 0, b3 = 0) => ({ a: [type, c[0], c[1], Math.max(r, .001)], b: [b0, b1, b2, b3] });
export const bulge = (c, r, s) => op(0, c, r, s);                       // s > 0 grows, s < 0 shrinks
export const swirl = (c, r, ang) => op(1, c, r, ang);
export const stretch = (c, r, dir, along, across) => op(2, c, r, dir, 1 / along, 1 / across);
export const shift = (c, r, x, y) => op(3, c, r, x, y);
export const wave = (c, r, amp, freq, speed) => op(4, c, r, amp, freq, speed);
export const patch = (c, r, asp, from, scale, turn = 0) => op(5, c, r, from[0], from[1], scale, Math.round(((turn % 6.283) + 6.283) % 6.283 * 10) * 10 + Math.min(9.9, Math.max(.1, asp)));

/* ---------- the effects: f = this face, g = the other one or null, k = 0..1, t = seconds ---------- */
const at = (f, x, y) => [f.c[0] + f.ex[0] * x * f.w + f.ey[0] * y * f.h, f.c[1] + f.ex[1] * x * f.w + f.ey[1] * y * f.h];
export const EFFECTS = {
  bigEyes: (f, g, k) => [bulge(f.e1, f.w * .36, .62 * k), bulge(f.e2, f.w * .36, .62 * k), bulge(f.m, f.w * .3, -.9 * k)],
  bigMouth: (f, g, k) => [bulge(f.m, f.w * .74, .74 * k), bulge(f.e1, f.w * .25, -.7 * k), bulge(f.e2, f.w * .25, -.7 * k)],
  bigNose: (f, g, k, t) => [bulge(f.n, f.w * .52, (.72 + Math.sin(t * 5) * .06) * k), stretch(f.c, f.w * .9, f.a, 1, 1 - .1 * k)],
  tiny: (f, g, k) => [bulge(f.n, f.w * .98, -1.3 * k)],
  alien: (f, g, k) => [bulge(at(f, 0, -.42), f.w * .95, .5 * k), bulge(at(f, 0, .36), f.w * .72, -1.1 * k), bulge(f.e1, f.w * .3, .42 * k), bulge(f.e2, f.w * .3, .42 * k)],
  swirl: (f, g, k, t) => [swirl(f.n, f.w * .86, Math.sin(t * 1.7) * 3.4 * k)],
  jelly: (f, g, k) => [wave(f.c, f.w * 1.05, f.w * .1 * k, 7, 9)],
  flat: (f, g, k) => [stretch(f.c, f.w * 1.15, f.a, 1 + .75 * k, 1 - .42 * k)],
  tall: (f, g, k) => [stretch(f.c, f.w * 1.2, f.a, 1 - .4 * k, 1 + .8 * k)],
  fish: (f, g, k, t) => [stretch(at(f, 0, .22), f.w * .8, f.a, 1 - .45 * k, 1.12), bulge(f.m, f.w * .34, (.55 + Math.sin(t * 9) * .15) * k), shift(f.e1, f.w * .34, -f.w * .11 * k, 0), shift(f.e2, f.w * .34, f.w * .11 * k, 0), bulge(f.e1, f.w * .26, .45 * k), bulge(f.e2, f.w * .26, .45 * k)],
  mouthEyes: (f, g, k, t) => k < .3 ? [] : [patch(f.e1, f.mw * .82, .62, f.m, .92), patch(f.e2, f.mw * .82, .62, f.m, .92), bulge(f.m, f.w * .3, .2 * k)],
  eyeMouth: (f, g, k) => k < .3 ? [] : [patch(f.m, f.ew * 1.9, .72, f.e1, 1.75), bulge(f.e1, f.w * .2, .2 * k), bulge(f.e2, f.w * .2, .2 * k)],
  cyclops: (f, g, k) => k < .3 ? [] : [patch(f.e1, f.ew * 1.15, .8, at(f, -.24, .16), 1), patch(f.e2, f.ew * 1.15, .8, at(f, .24, .16), 1), patch([(f.e1[0] + f.e2[0]) / 2, (f.e1[1] + f.e2[1]) / 2 - f.h * .03], f.ew * 1.75, .74, f.e2, 1.75)],
  flip: (f, g, k) => k < .3 ? [] : [patch(f.e1, f.ew * 1.05, .72, f.e1, 1.12, Math.PI), patch(f.e2, f.ew * 1.05, .72, f.e2, 1.12, Math.PI), patch(f.m, f.mw * .95, .6, f.m, 1.15, Math.PI)],
  swap: (f, g, k) => !g ? EFFECTS.cyclops(f, g, k) : k < .3 ? [] : [patch([f.n[0], (f.n[1] * .55 + f.c[1] * .45)], f.w * .45, 1.28, [g.n[0], (g.n[1] * .55 + g.c[1] * .45)], f.w / g.w)],
  baby: (f, g, k) => [bulge(f.n, f.w * .5, -1.3 * k), bulge(f.e1, f.w * .3, .5 * k), bulge(f.e2, f.w * .3, .5 * k), bulge(at(f, 0, -.5), f.w * .9, .34 * k)]
};
export const SOUND_OF = { bigEyes: 'pop', bigMouth: 'horn', bigNose: 'honk', tiny: 'down', alien: 'alien', swirl: 'swirl', jelly: 'jelly', flat: 'squash', tall: 'up', fish: 'bubble', mouthEyes: 'quack', eyeMouth: 'squeak', cyclops: 'boing', flip: 'flip', swap: 'swap', baby: 'squeak' };

/* ---------- face points -> the handful of numbers the effects need ---------- */
export const PTS = [33, 133, 362, 263, 1, 61, 291, 13, 14, 152, 10, 234, 454, 159, 386];
export function faceFrom(p, H, mirror) {                                // p: PTS as [x,y] in 0..1 of the cropped picture
  const q = p.map(([x, y]) => [mirror ? 1 - x : x, y * H]), mid = (a, b) => [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2], len = (a, b) => Math.hypot(a[0] - b[0], a[1] - b[1]);
  let e1 = mid(q[0], q[1]), e2 = mid(q[2], q[3]), s1 = q[11], s2 = q[12]; if (e1[0] > e2[0]) { [e1, e2] = [e2, e1];[s1, s2] = [s2, s1]; }
  const a = Math.atan2(e2[1] - e1[1], e2[0] - e1[0]), ex = [Math.cos(a), Math.sin(a)];
  return { e1, e2, n: q[4], m: mid(mid(q[5], q[6]), mid(q[7], q[8])), c: mid(mid(s1, s2), mid(q[9], q[10])), top: q[10], chin: q[9], w: Math.max(len(s1, s2), len(q[9], q[10]) * .62), h: len(q[9], q[10]), ew: (len(q[0], q[1]) + len(q[2], q[3])) / 2 * .62, mw: len(q[5], q[6]) * .74, a, ex, ey: [-ex[1], ex[0]] };
}
export function blend(a, b, k) {                                        // smooth the points between two readings
  const m = (x, y) => x + (y - x) * k, v = (x, y) => [m(x[0], y[0]), m(x[1], y[1])], o = {};
  for (const key in b) o[key] = Array.isArray(b[key]) ? v(a[key], b[key]) : m(a[key], b[key]); return o;
}
