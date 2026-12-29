// ماتسيبش العلم: one Durable Object ("world") holds every flag and every open connection.
// Built for the free Cloudflare plan: when the free limit is hit it stops answering, it never bills.
import { DurableObject } from "cloudflare:workers";

const CODES = new Set("af al dz ad ao ag ar am au at az bs bh bd bb by be bz bj bt bo ba bw br bn bg bf bi cv kh cm ca cf td cl cn co km cg cd cr ci hr cu cy cz dk dj dm do ec eg sv gq er ee sz et fj fi fr ga gm ge de gh gr gd gt gn gw gy ht hn hk hu is in id ir iq ie it jm jp jo kz ke ki xk kw kg la lv lb ls lr ly li lt lu mg mw my mv ml mt mh mr mu mx fm md mc mn me ma mz mm na nr np nl nz ni ne ng kp mk no om pk pw ps pa pg py pe ph pl pt pr qa ro ru rw kn lc vc ws sm st sa sn rs sc sl sg sk si sb so za kr ss es lk sd sr se ch sy tw tj tz th tl tg to tt tn tr tm tv ug ua ae gb us uy uz vu va ve vn ye zm zw".split(" "));
// [from second, hands needed]
const NEED = [[0,1],[60,2],[180,3],[360,5],[600,7],[900,10],[1200,14],[1800,20],[2700,30],[3600,45],[5400,70],[7200,110],[10800,180],[14400,300],[21600,500],[28800,900],[43200,1800],[86400,4000]];
const levelAt = t => { let i = 0; while (i + 1 < NEED.length && t >= NEED[i + 1][0]) i++; return i; };
const MAX_CONN = 3000, MAX_IP = 25, STALE = 16000, START_H = 0.15;
// Gifts: the first after 30 s on the rope, then one every minute. Seconds each one works, and how long a team waits before the same shared one.
const GIFT = { grip: 25, bear: 40, knot: 18, calm: 30, pull: 0, rest: 15 }, SHARED = { knot: 90, calm: 90 };
const FIRST = 30, EVERY = 60, BAG = 3, KEEP = 600000;
const day = () => new Date().toISOString().slice(0, 10);

export default {
  async fetch(req, env) {
    const u = new URL(req.url);
    if (u.pathname === "/ws") {
      if (req.headers.get("Upgrade") !== "websocket") return new Response("websocket only", { status: 426 });
      const o = req.headers.get("Origin");
      if (o && new URL(o).host !== u.host) return new Response("no", { status: 403 });
      return env.WORLD.get(env.WORLD.idFromName("world")).fetch(req);
    }
    if (u.pathname === "/stats") return env.WORLD.get(env.WORLD.idFromName("world")).fetch(req);
    return env.ASSETS.fetch(req);
  }
};

export class World extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    this.teams = new Map();   // id -> {id,name,up,start,h,last,cool,best,bestDay,day}
    this.people = new Map();  // socket -> {team,hold,seen,ip,n}
    this.kept = new Map();    // number of a dropped connection -> its gifts, for ten minutes
    this.timer = null; this.tick = 0;
    ctx.blockConcurrencyWhile(async () => {
      ctx.storage.sql.exec("CREATE TABLE IF NOT EXISTS team(id TEXT PRIMARY KEY,best REAL DEFAULT 0,dbest REAL DEFAULT 0,day TEXT,used INTEGER)");
      ctx.storage.sql.exec("CREATE TABLE IF NOT EXISTS stat(day TEXT,k TEXT,n INTEGER,PRIMARY KEY(day,k))");
      for (const r of ctx.storage.sql.exec("SELECT * FROM team WHERE id NOT LIKE 'g:%'")) this.teams.set(r.id, this.fresh(r));
      const live = await ctx.storage.get("live");
      if (live && Date.now() - live.at < 60000) for (const [id, start, h] of live.up) { const t = this.team(id); if (t) { t.up = true; t.start = start; t.h = h; } }
      for (const ws of ctx.getWebSockets()) { const a = ws.deserializeAttachment() || {}; this.people.set(ws, { team: a.team || null, hold: false, seen: Date.now(), ip: a.ip || "", n: 0, ...this.extra() }); }
      if ([...this.teams.values()].some(t => t.up)) this.run();
    });
  }
  fresh(r) { return { id: r.id, up: false, start: 0, h: 0, cool: 0, best: r.best || 0, dbest: r.dbest || 0, day: r.day || "", ...this.still() }; }
  still() { return { knot: 0, calm: 0, bears: [], lock: {} }; }     // no gift working
  extra() { return { bag: [], got: 0, due: FIRST, deck: [], grip: 0 }; }
  stat(k, n = 1) { this.ctx.storage.sql.exec("INSERT INTO stat VALUES(?,?,?) ON CONFLICT(day,k) DO UPDATE SET n=n+?", day(), k, n, n); }

  team(id) {
    if (this.teams.has(id)) return this.teams.get(id);
    if (!id.startsWith("g:")) { if (!CODES.has(id)) return null; const t = this.fresh({ id }); this.teams.set(id, t); return t; }
    const row = [...this.ctx.storage.sql.exec("SELECT * FROM team WHERE id=?", id)][0];
    const t = this.fresh(row || { id });
    this.teams.set(id, t); return t;
  }
  save(t) { this.ctx.storage.sql.exec("INSERT INTO team(id,best,dbest,day,used) VALUES(?,?,?,?,?) ON CONFLICT(id) DO UPDATE SET best=excluded.best,dbest=excluded.dbest,day=excluded.day,used=excluded.used", t.id, t.best, t.dbest, t.day, Date.now()); }

  async fetch(req) {
    if (new URL(req.url).pathname === "/stats") {              // totals only, nothing about any person
      const o = {}; for (const r of this.ctx.storage.sql.exec("SELECT * FROM stat ORDER BY day DESC LIMIT 100")) (o[r.day] ??= {})[r.k] = r.n;
      return Response.json({ online: this.people.size, days: o });
    }
    const ip = req.headers.get("CF-Connecting-IP") || "local";
    let same = 0; for (const p of this.people.values()) if (p.ip === ip) same++;
    if (this.people.size >= MAX_CONN || same >= MAX_IP) return new Response("full", { status: 503 });
    const [client, server] = Object.values(new WebSocketPair());
    this.ctx.acceptWebSocket(server);
    server.serializeAttachment({ ip });
    this.people.set(server, { team: null, hold: false, seen: Date.now(), ip, n: 0, ...this.extra() });
    this.stat("opens");
    const c = (req.headers.get("CF-IPCountry") || "").toLowerCase(); const r = crypto.randomUUID(); this.people.get(server).r = r;
    this.send(server, { k: "hi", c: CODES.has(c) ? c : "", r });
    return new Response(null, { status: 101, webSocket: client });
  }

  webSocketMessage(ws, raw) {
    const p = this.people.get(ws); if (!p) return;
    if (typeof raw !== "string" || raw.length > 300) return;
    const now = Date.now();
    if (now - (p.win || 0) > 10000) { p.win = now; p.n = 0; }
    if (++p.n > 40) return;                                   // more than 40 messages in 10 s: ignored
    let m; try { m = JSON.parse(raw); } catch { return; }
    if (!m || typeof m !== "object") return;
    if (m.a === "join") {
      const id = String(m.t || "");
      if (!/^([a-z]{2}|g:[a-h]{2}[a-z0-9]{4})$/.test(id)) return;
      const t = this.team(id); if (!t) return;
      this.release(ws, p); p.team = id; if (m.via) this.stat("viaShare"); ws.serializeAttachment({ ip: p.ip, team: id });
      const old = m.r && this.kept.get(String(m.r)); if (old && !p.got) { this.kept.delete(String(m.r)); Object.assign(p, old.x); }
      this.send(ws, this.view(t)); this.send(ws, this.world()); this.purse(ws, p);
    } else if (m.a === "hold") {
      const t = p.team && this.teams.get(p.team); if (!t || p.hold || now < t.cool) return;
      p.hold = true; p.seen = now; if (!p.counted) { p.counted = 1; this.stat("players"); if (m.fresh) this.stat("newPlayers"); }
      if (!t.up) { t.up = true; t.start = now; t.h = START_H; t.last = 0; Object.assign(t, this.still()); this.stat(t.id.startsWith("g:") ? "groupRounds" : "rounds"); }
      this.run(); this.tell(t); this.purse(ws, p);
    } else if (m.a === "beat") { p.seen = now; }
    else if (m.a === "drop") { const t = this.teams.get(p.team); this.release(ws, p); if (t) this.tell(t); }
    else if (m.a === "use") this.use(ws, p, String(m.g || ""), now);
    else if (m.a === "call") {                                // wakes teammates who are watching but not holding
      const t = this.teams.get(p.team); if (!t || !t.up || now - (t.called || 0) < 8000) return;
      t.called = now; let n = 0;
      for (const [w, q] of this.people) if (q.team === t.id && !q.hold && w !== ws) { this.send(w, { k: "help", need: Math.max(1, this.need(t) - this.hands(t)) }); n++; }
      this.send(ws, { k: "called", n });
    }
  }
  // ---- gifts ----
  purse(ws, p, g, full) { this.send(ws, { k: "bag", bag: p.bag, due: Math.max(0, Math.ceil(p.due - p.got)), every: p.due > FIRST ? EVERY : FIRST, ...(g ? { g } : {}), ...(full ? { full } : {}) }); }
  earn(ws, p, dt) {
    p.got += dt; if (p.got < p.due) return;
    p.due += EVERY; if (p.bag.length >= BAG) { this.purse(ws, p, 0, 1); return; }
    if (!p.deck.length) {
      p.deck = ["grip", "bear", "knot", "calm", "pull"]; if (p.got > 150) p.deck.push("rest");
      for (let i = p.deck.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [p.deck[i], p.deck[j]] = [p.deck[j], p.deck[i]]; }
      if (p.due === FIRST + EVERY) { p.deck = p.deck.filter(g => g !== "grip"); p.deck.push("grip"); }   // the first one is always the iron grip
    }
    const g = p.deck.pop(); p.bag.push(g); this.stat("gifts"); this.purse(ws, p, g);
  }
  use(ws, p, g, now) {
    const t = p.team && this.teams.get(p.team), i = p.bag.indexOf(g); if (!t || i < 0) return;
    if (!t.up || !p.hold) { this.purse(ws, p); return; }
    if (SHARED[g] && now < (t.lock[g] || 0)) { this.send(ws, { k: "wait", g, s: Math.ceil((t.lock[g] - now) / 1000) }); return; }
    p.bag.splice(i, 1); const ms = GIFT[g] * 1000;
    if (g === "grip") p.grip = Math.max(now, p.grip) + ms;
    else if (g === "bear") t.bears.push(now + ms);
    else if (g === "pull") t.h = Math.min(1, t.h + 0.6 * Math.min(1, 4 / this.need(t)));
    else if (SHARED[g]) { t[g] = now + ms; t.lock[g] = now + SHARED[g] * 1000; }
    this.stat("use_" + g); this.purse(ws, p); this.send(ws, { k: "fx", g, s: GIFT[g], me: 1 });
    if (now - (t.told || 0) > 1500) { t.told = now; for (const [w, q] of this.people) if (q.team === t.id && w !== ws) this.send(w, { k: "fx", g, s: GIFT[g] }); }
    this.tell(t);
  }
  // Extra hands from iron grips and bears: at most double the crowd, so a big crowd still has to grow.
  bonus(t, real, grips, now) { return Math.min(Math.max(6, real), 3 * grips + 3 * t.bears.filter(b => b > now).length); }
  power(t, real, grips, now) { return real ? real + this.bonus(t, real, grips, now) : 0; }
  fx(t, now) { const o = {}; for (const g of ["knot", "calm"]) if (t[g] > now) o[g] = Math.ceil((t[g] - now) / 1000); t.bears = t.bears.filter(b => b > now); if (t.bears.length) o.bear = [t.bears.length, Math.ceil((Math.max(...t.bears) - now) / 1000)]; return o; }

  webSocketClose(ws) { this.gone(ws); }
  webSocketError(ws) { this.gone(ws); }
  gone(ws) { const p = this.people.get(ws); this.people.delete(ws);
    if (p?.r && p.got > 1) { if (this.kept.size > 5000) this.kept.clear(); this.kept.set(p.r, { at: Date.now(), x: { bag: p.bag, got: p.got, due: p.due, deck: p.deck, grip: p.grip } }); }
    if (p?.hold) { const t = this.teams.get(p.team); if (t) this.tell(t); } }
  release(ws, p) { p.hold = false; }

  hands(t) { let n = 0; for (const p of this.people.values()) if (p.hold && p.team === t.id) n++; return n; }
  watch(t) { let n = 0; for (const p of this.people.values()) if (p.team === t.id) n++; return n; }
  grips(t) { const now = Date.now(); let n = 0; for (const p of this.people.values()) if (p.hold && p.team === t.id && p.grip > now) n++; return n; }
  need(t) { const n = NEED[levelAt(t.up ? (Date.now() - t.start) / 1000 : 0)][1]; return t.calm > Date.now() ? Math.ceil(n / 2) : n; }
  view(t) {
    const s = t.up ? (Date.now() - t.start) / 1000 : 0, L = levelAt(s), today = t.day === day() ? t.dbest : 0, now = Date.now(), hh = this.hands(t);
    return { k: "s", t: t.id, up: t.up, s: +s.toFixed(1), h: +t.h.toFixed(3), n: this.power(t, hh, this.grips(t), now), hh, w: this.watch(t), need: this.need(t), fx: this.fx(t, now), L, next: NEED[L + 1] ? Math.round(NEED[L + 1][0] - s) : 0, today: +today.toFixed(1), best: +t.best.toFixed(1) };
  }
  world() {
    const d = day(), up = [], top = [];
    for (const t of this.teams.values()) { if (t.id.startsWith("g:")) continue;
      if (t.up) up.push([t.id, +t.h.toFixed(2), Math.round((Date.now() - t.start) / 1000)]);
      const b = Math.max(t.day === d ? t.dbest : 0, t.up ? (Date.now() - t.start) / 1000 : 0); if (b > 0) top.push([t.id, Math.round(b), t.up ? 1 : 0]); }
    top.sort((a, b) => b[1] - a[1]); up.sort((a, b) => b[2] - a[2]);
    return { k: "w", on: this.people.size, up: up.slice(0, 12), top: top.slice(0, 20) };
  }
  send(ws, o) { try { ws.send(typeof o === "string" ? o : JSON.stringify(o)); } catch { this.people.delete(ws); } }
  tell(t) { const s = JSON.stringify(this.view(t)); for (const [w, p] of this.people) if (p.team === t.id) this.send(w, s); }

  run() { if (!this.timer) { this.was = Date.now(); this.timer = setInterval(() => this.step(), 1000); } }
  step() {
    const now = Date.now(), dt = Math.min(3, (now - this.was) / 1000); this.was = now; this.tick++;
    const n = new Map(), w = new Map(), gr = new Map();
    for (const [ws, p] of this.people) {
      if (p.hold && now - p.seen > STALE) { p.hold = false; this.send(ws, { k: "lost" }); }
      if (p.team) { w.set(p.team, (w.get(p.team) || 0) + 1); if (p.hold) { n.set(p.team, (n.get(p.team) || 0) + 1); if (p.grip > now) gr.set(p.team, (gr.get(p.team) || 0) + 1); if (this.teams.get(p.team)?.up) this.earn(ws, p, dt); } }
    }
    let alive = 0; const fell = [], says = new Map();
    for (const t of this.teams.values()) {
      if (!t.up) { if (this.tick % 60 === 0 && t.id.startsWith("g:") && !w.get(t.id)) this.teams.delete(t.id); continue; }
      const hh = n.get(t.id) || 0, c = this.power(t, hh, gr.get(t.id) || 0, now), s = (now - t.start) / 1000, need = this.need(t), r = (c - need) / need;
      const v = r >= 0 ? 0.04 + Math.min(r, 0.5) * 0.12 : c === 0 ? -0.1 : Math.max(-0.05, r * 0.1);
      t.h = Math.min(1, t.h + dt * (t.knot > now ? Math.max(0, v) : v));
      if (t.h <= 0) {
        t.up = false; t.h = 0; t.last = s; t.cool = now + 2500;
        const rec = s > t.best && t.best > 0; if (t.day !== day()) { t.day = day(); t.dbest = 0; }
        t.dbest = Math.max(t.dbest, s); t.best = Math.max(t.best, s); this.save(t);
        says.set(t.id, JSON.stringify({ k: "fell", s: +s.toFixed(1), n: hh, rec, today: +t.dbest.toFixed(1), best: +t.best.toFixed(1) })); fell.push(t);
      } else { alive++; const L = levelAt(s);
        says.set(t.id, JSON.stringify({ k: "s", t: t.id, up: true, s: +s.toFixed(1), h: +t.h.toFixed(3), n: c, hh, w: w.get(t.id) || 0, need, fx: this.fx(t, now), L, next: NEED[L + 1] ? Math.round(NEED[L + 1][0] - s) : 0, today: +(t.day === day() ? t.dbest : 0).toFixed(1), best: +t.best.toFixed(1) })); }
    }
    const world = this.tick % 3 === 0 || fell.length ? JSON.stringify(this.world()) : null;
    const falls = fell.filter(t => !t.id.startsWith("g:")).map(t => [t.id, JSON.stringify({ k: "down", t: t.id, s: Math.round(t.last) })]);
    for (const [ws, p] of this.people) {
      const m = p.team && says.get(p.team); if (m) this.send(ws, m);
      if (fell.length && fell.some(t => t.id === p.team)) p.hold = false;
      if (world) this.send(ws, world);
      for (const [id, msg] of falls) if (id !== p.team) this.send(ws, msg);
    }
    if (this.tick % 15 === 0 || fell.length) this.ctx.storage.put("live", { at: now, up: [...this.teams.values()].filter(t => t.up).map(t => [t.id, t.start, t.h]) });
    if (this.tick % 60 === 0) for (const [k, v] of this.kept) if (now - v.at > KEEP) this.kept.delete(k);
    if (!alive) { clearInterval(this.timer); this.timer = null; }   // nobody holding: the object may sleep
  }
}
