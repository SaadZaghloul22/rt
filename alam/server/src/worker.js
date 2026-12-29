// ماتسيبش العلم: one Durable Object ("world") holds every flag and every open connection.
// Built for the free Cloudflare plan: when the free limit is hit it stops answering, it never bills.
import { DurableObject } from "cloudflare:workers";

const CODES = new Set("af al dz ad ao ag ar am au at az bs bh bd bb by be bz bj bt bo ba bw br bn bg bf bi cv kh cm ca cf td cl cn co km cg cd cr ci hr cu cy cz dk dj dm do ec eg sv gq er ee sz et fj fi fr ga gm ge de gh gr gd gt gn gw gy ht hn hk hu is in id ir iq ie it jm jp jo kz ke ki xk kw kg la lv lb ls lr ly li lt lu mg mw my mv ml mt mh mr mu mx fm md mc mn me ma mz mm na nr np nl nz ni ne ng kp mk no om pk pw ps pa pg py pe ph pl pt pr qa ro ru rw kn lc vc ws sm st sa sn rs sc sl sg sk si sb so za kr ss es lk sd sr se ch sy tw tj tz th tl tg to tt tn tr tm tv ug ua ae gb us uy uz vu va ve vn ye zm zw".split(" "));
// [from second, pulling power needed]. One hand pulls 1, and up to 5 as it warms up.
const NEED = [[0,1],[70,2],[180,3],[330,4],[500,5],[700,7],[930,9],[1260,12],[1620,16],[2100,22],[2700,30],[3600,45],[5400,80],[7200,130],[10800,250],[14400,450],[21600,900],[28800,1700],[43200,3500],[86400,9000]];
const needAt = t => { let i = 0; while (i + 1 < NEED.length && t >= NEED[i + 1][0]) i++; return NEED[i][1]; };
const MAX_CONN = 3000, MAX_IP = 25, STALE = 16000, START_H = 0.25;
// A level every 45 s. Every fifth level opens with a storm, and lasting through it wins the gold box.
const LEVEL = 45, STORM = 25, WARM = [45, 110, 200, 320];          // seconds of holding that make a hand pull 2, 3, 4 and 5
const levelOf = s => Math.floor(s / LEVEL) + 1;
const stormLeft = s => levelOf(s) % 5 === 0 && s % LEVEL < STORM ? Math.ceil(STORM - s % LEVEL) : 0;
// From level 2 every level ends with a gust: 15 hard seconds, then the next level and its gift.
const gustNow = s => s >= LEVEL && s % LEVEL >= 27 && s % LEVEL < 42;
// Gifts: seconds each one works, and how long a team waits before the same shared one.
const GIFT = { grip: 25, bear: 40, knot: 18, calm: 30, pull: 0, rest: 15, slow: 40 }, SHARED = { knot: 90, calm: 90 };
const BAG = 4, KEEP = 600000;
// Flag hour: three times a day (UTC), one for each part of the world. Every gift counts double.
const HOURS = [1, 12, 18], flagHour = now => HOURS.includes(new Date(now).getUTCHours());
const ROUNDS = 300;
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
    this.rounds = [];         // finished rounds of countries, replayed as rivals
    this.timer = null; this.tick = 0; this.evId = 0;
    ctx.blockConcurrencyWhile(async () => {
      const q = (...a) => ctx.storage.sql.exec(...a);
      q("CREATE TABLE IF NOT EXISTS team(id TEXT PRIMARY KEY,best REAL DEFAULT 0,dbest REAL DEFAULT 0,day TEXT,used INTEGER)");
      q("CREATE TABLE IF NOT EXISTS stat(day TEXT,k TEXT,n INTEGER,PRIMARY KEY(day,k))");
      q("CREATE TABLE IF NOT EXISTS round(id INTEGER PRIMARY KEY AUTOINCREMENT,team TEXT,s REAL,day TEXT,tape TEXT)");
      for (const r of q("SELECT * FROM team WHERE id NOT LIKE 'g:%'")) this.teams.set(r.id, this.fresh(r));
      this.rounds = [...q("SELECT id,team,s,day,tape FROM round ORDER BY id DESC LIMIT ?", ROUNDS)];
      const live = await ctx.storage.get("live");
      if (live && Date.now() - live.at < 60000) for (const [id, start, h] of live.up) { const t = this.team(id); if (t) { t.up = true; t.start = start; t.h = h; t.L = levelOf((Date.now() - start) / 1000); } }
      for (const ws of ctx.getWebSockets()) { const a = ws.deserializeAttachment() || {}; this.people.set(ws, { team: a.team || null, hold: false, seen: Date.now(), ip: a.ip || "", v: a.v || 1, n: 0, ...this.extra() }); }
      if ([...this.teams.values()].some(t => t.up)) this.run();
    });
  }
  fresh(r) { return { id: r.id, up: false, start: 0, h: 0, cool: 0, best: r.best || 0, dbest: r.dbest || 0, day: r.day || "", ...this.still() }; }
  still() { return { knot: 0, calm: 0, bears: [], lock: {}, L: 1, gold: 0, tape: "", ghost: null }; }     // no gift working
  extra() { return { bag: [], got: 0, deck: [], grip: 0, heat: 0, part: 0, saves: 0, rest: 0, ev: null, evAt: 0 }; }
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
    this.people.set(server, { team: null, hold: false, seen: Date.now(), ip, v: 1, n: 0, ...this.extra() });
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
      this.release(ws, p); p.team = id; p.v = m.v === 2 ? 2 : 1; if (m.via) this.stat("viaShare"); ws.serializeAttachment({ ip: p.ip, team: id, v: p.v });
      const old = m.r && this.kept.get(String(m.r)); if (old && !p.got) { this.kept.delete(String(m.r)); Object.assign(p, old.x); }
      this.send(ws, this.view(t)); this.send(ws, this.world()); this.purse(ws, p); if (t.up) this.send(ws, this.rival(t));
    } else if (m.a === "hold") {
      const t = p.team && this.teams.get(p.team); if (!t || p.hold || now < t.cool) return;
      p.hold = true; p.seen = now; p.ev = null; p.evAt = now + 11000 + Math.random() * 6000; if (!p.counted) { p.counted = 1; this.stat("players"); if (m.fresh) this.stat("newPlayers"); }
      if (!t.up) { t.up = true; t.start = now; t.h = START_H; t.last = 0; Object.assign(t, this.still()); t.ghost = this.pick(t, 20); this.shout(t, this.rival(t)); this.stat(t.id.startsWith("g:") ? "groupRounds" : "rounds"); }
      this.run(); this.tell(t); this.purse(ws, p);
    } else if (m.a === "beat") { p.seen = now; }
    else if (m.a === "drop") { const t = this.teams.get(p.team); this.release(ws, p); if (t) this.tell(t); }
    else if (m.a === "use") this.use(ws, p, String(m.g || ""), now);
    else if (m.a === "ev") this.solved(ws, p, m.i, now);
    else if (m.a === "call") {                                // wakes teammates who are watching but not holding
      const t = this.teams.get(p.team); if (!t || !t.up || now - (t.called || 0) < 8000) return;
      t.called = now; let n = 0;
      for (const [w, q] of this.people) if (q.team === t.id && !q.hold && w !== ws) { this.send(w, { k: "help", need: Math.max(1, this.need(t) - this.power(t, now)) }); n++; }
      this.send(ws, { k: "called", n });
    }
  }
  // ---- gifts ----
  purse(ws, p, x) { const t = this.teams.get(p.team), s = t?.up ? (Date.now() - t.start) / 1000 : 0; this.send(ws, { k: "bag", bag: p.bag, due: Math.ceil(LEVEL - s % LEVEL), every: LEVEL, heat: Math.round(p.heat), ...x }); }
  gift(ws, p, t, why, n = 1) {
    for (let i = 0; i < n; i++) {
      if (p.bag.length >= BAG) { t.h = Math.min(1, t.h + 0.15 * Math.min(1, 4 / this.need(t))); this.purse(ws, p, { full: 1, why }); return; }   // nothing is lost: it lifts the flag instead
      if (!p.deck.length) {
        p.deck = ["grip", "bear", "knot", "calm", "pull"]; if (p.v > 1) p.deck.push("slow", "save"); if (p.got > 120) p.deck.push("rest");
        for (let i = p.deck.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [p.deck[i], p.deck[j]] = [p.deck[j], p.deck[i]]; }
        if (!p.first) { p.first = 1; p.deck = p.deck.filter(g => g !== "grip"); p.deck.push("grip"); }   // the first one is always the iron grip
      }
      const g = p.deck.pop(); p.bag.push(g); this.stat("gifts"); this.purse(ws, p, { g, why });
    }
  }
  use(ws, p, g, now) {
    const t = p.team && this.teams.get(p.team), i = p.bag.indexOf(g); if (!t || i < 0 || g === "save") return;       // the rescue works by itself
    if (!t.up || !p.hold) { this.purse(ws, p); return; }
    if (SHARED[g] && now < (t.lock[g] || 0)) { this.send(ws, { k: "wait", g, s: Math.ceil((t.lock[g] - now) / 1000) }); return; }
    p.bag.splice(i, 1); const ms = GIFT[g] * 1000;
    if (g === "grip") p.grip = Math.max(now, p.grip) + ms;
    else if (g === "bear") t.bears.push(now + ms);
    else if (g === "pull") t.h = Math.min(1, t.h + 0.6 * Math.min(1, 4 / this.need(t)));
    else if (g === "rest") { p.rest = now + ms; p.ev = null; }
    else if (SHARED[g]) { t[g] = now + ms; t.lock[g] = now + SHARED[g] * 1000; }
    this.stat("use_" + g); this.purse(ws, p); this.effect(ws, t, g, GIFT[g], now); this.tell(t);
  }
  effect(ws, t, g, sec, now) {
    this.send(ws, { k: "fx", g, s: sec, me: 1 });
    if (now - (t.told || 0) > 1500) { t.told = now; for (const [w, q] of this.people) if (q.team === t.id && w !== ws && (q.v > 1 || g in GIFT && g !== "slow")) this.send(w, { k: "fx", g, s: sec }); }
  }
  strength(p) { let n = 1; while (n < 5 && p.heat >= WARM[n - 1]) n++; return n; }
  // Warm hands, iron grips and bears. The extras at most double the crowd, so a big crowd still has to grow.
  power(t, now) {
    let pull = 0, grips = 0; for (const p of this.people.values()) if (p.hold && p.team === t.id) { pull += this.strength(p); if (p.grip > now) grips++; }
    return this.sum(t, pull, grips, now);
  }
  sum(t, pull, grips, now) { return pull ? pull + Math.min(Math.max(6, pull), 3 * grips + 3 * t.bears.filter(b => b > now).length) : 0; }
  fx(t, now) { const o = {}; for (const g of ["knot", "calm"]) if (t[g] > now) o[g] = Math.ceil((t[g] - now) / 1000); t.bears = t.bears.filter(b => b > now); if (t.bears.length) o.bear = [t.bears.length, Math.ceil((Math.max(...t.bears) - now) / 1000)]; return o; }

  // ---- surprises: something to tap with the other hand ----
  surprise(ws, p, t, now, L) {
    if (p.ev) {
      if (now <= p.ev.until + 1500) return;
      const e = p.ev.e, hh = Math.max(1, this.hands(t)); p.ev = null; p.evAt = now + 14000 + Math.random() * 9000;
      if (e === "bird") t.h -= 0.08 / hh; else if (e === "cloud") t.h -= 0.12 / hh; else if (e === "goat") p.heat *= 0.5;
      this.send(ws, { k: "evr", e, ok: 0, heat: Math.round(p.heat) }); return;
    }
    if (now < p.evAt || p.rest > now) return;
    const list = ["balloon", "bird"]; if (L > 1) list.push("bird"); if (L > 2) list.push("goat", "goat"); if (L > 3) list.push("cloud", "cloud", "balloon");
    const e = list[Math.floor(Math.random() * list.length)], sec = Math.max(3.5, 6.5 - L * 0.2);
    p.ev = { i: ++this.evId, e, at: now, until: now + sec * 1000 }; this.send(ws, { k: "ev", i: p.ev.i, e, s: sec });
  }
  solved(ws, p, i, now) {
    const t = this.teams.get(p.team), ev = p.ev; if (!t?.up || !p.hold || !ev || ev.i !== i || now > ev.until + 1500 || now - ev.at < 250) return;
    p.ev = null; p.evAt = now + 13000 + Math.random() * 9000; this.stat("saves");
    const m = { k: "evr", e: ev.e, ok: 1 };
    if (ev.e !== "balloon") { p.heat += 10; t.h = Math.min(1, t.h + 0.05 / Math.max(1, this.hands(t))); m.heat = Math.round(p.heat); m.n = ++p.saves % 3; }
    this.send(ws, m);
    if (ev.e === "balloon") this.gift(ws, p, t, "balloon"); else if (p.saves % 3 === 0) this.gift(ws, p, t, "saves");
  }

  // ---- rivals: real finished rounds, shortest unbeaten first ----
  pick(t, min) {
    const seen = new Set(), list = [];
    for (const r of this.rounds) if (r.team !== t.id && r.s > min) list.push(r);
    for (const o of this.teams.values()) if (o.id !== t.id && !o.id.startsWith("g:") && o.best > min && !list.some(r => r.team === o.id && Math.abs(r.s - o.best) < 1)) list.push({ team: o.id, s: o.best, day: "", tape: "" });
    const near = list.sort((a, b) => a.s - b.s).filter(r => !seen.has(r.team) && seen.add(r.team)).slice(0, 3);
    return near.length ? near[Math.floor(Math.random() * near.length)] : null;
  }
  rival(t, beat) { const g = t.ghost; return { k: "ghost", g: g ? { t: g.team, s: Math.round(g.s), day: g.day, tape: g.tape } : null, ...(beat ? { beat: beat.team, bs: Math.round(beat.s) } : {}) }; }
  shout(t, o) { const s = JSON.stringify(o); for (const [w, p] of this.people) if (p.team === t.id && p.v > 1) this.send(w, s); }
  record(t, s) {
    if (t.id.startsWith("g:") || s < 25) return;
    const sql = this.ctx.storage.sql, d = day(); sql.exec("INSERT INTO round(team,s,day,tape) VALUES(?,?,?,?)", t.id, s, d, t.tape);
    this.rounds.unshift({ team: t.id, s, day: d, tape: t.tape }); if (this.rounds.length > ROUNDS) { this.rounds.length = ROUNDS; sql.exec("DELETE FROM round WHERE id <= (SELECT MAX(id) FROM round) - ?", ROUNDS); }
  }

  webSocketClose(ws) { this.gone(ws); }
  webSocketError(ws) { this.gone(ws); }
  gone(ws) { const p = this.people.get(ws); this.people.delete(ws);
    if (p?.r && p.got > 1) { if (this.kept.size > 5000) this.kept.clear(); this.kept.set(p.r, { at: Date.now(), x: { bag: p.bag, got: p.got, deck: p.deck, grip: p.grip, heat: p.heat * 0.5, first: p.first, saves: p.saves } }); }
    if (p?.hold) { const t = this.teams.get(p.team); if (t) this.tell(t); } }
  release(ws, p) { if (p.hold) { p.heat *= 0.5; p.ev = null; } p.hold = false; }

  hands(t) { let n = 0; for (const p of this.people.values()) if (p.hold && p.team === t.id) n++; return n; }
  watch(t) { let n = 0; for (const p of this.people.values()) if (p.team === t.id) n++; return n; }
  need(t) { const now = Date.now(), s = t.up ? (now - t.start) / 1000 : 0, n = needAt(s) * (gustNow(s) ? 1.6 : stormLeft(s) ? 1.5 : 1); return Math.ceil(t.calm > now ? n / 2 : n); }
  // One message for the whole team. n is pulling power, hh is people; L keeps the meaning the first version of the app knows.
  line(t, now, n, hh, w) {
    const s = t.up ? (now - t.start) / 1000 : 0, lv = levelOf(s), st = t.up ? stormLeft(s) : 0;
    return { k: "s", t: t.id, up: t.up, s: +s.toFixed(1), h: +t.h.toFixed(3), n, hh, w, need: this.need(t), fx: this.fx(t, now), L: lv - 1, lv, ...(st ? { storm: st } : {}), ...(t.up && gustNow(s) ? { gust: 1 } : {}), next: Math.ceil(LEVEL - s % LEVEL), today: +(t.day === day() ? t.dbest : 0).toFixed(1), best: +t.best.toFixed(1) };
  }
  view(t) { const now = Date.now(); return this.line(t, now, this.power(t, now), this.hands(t), this.watch(t)); }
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
    const n = new Map(), w = new Map(), pull = new Map(), gr = new Map(), add = (m, k, v = 1) => m.set(k, (m.get(k) || 0) + v);
    for (const [ws, p] of this.people) {
      if (p.hold && now - p.seen > STALE) { this.release(ws, p); this.send(ws, { k: "lost" }); }
      if (!p.team) continue;
      add(w, p.team); if (!p.hold) continue;
      p.heat += dt; p.got += dt; p.part += dt;
      add(n, p.team); add(pull, p.team, this.strength(p)); if (p.grip > now) add(gr, p.team);
      const t = this.teams.get(p.team); if (!t?.up) continue;
      if (p.v > 1) this.surprise(ws, p, t, now, t.L);
      if (!p.hello && p.got > 8) { p.hello = 1; this.gift(ws, p, t, "start"); }
    }
    let alive = 0; const fell = [], says = new Map(), won = new Map(), hour = flagHour(now) ? 2 : 1;
    for (const t of this.teams.values()) {
      if (!t.up) { if (this.tick % 60 === 0 && t.id.startsWith("g:") && !w.get(t.id)) this.teams.delete(t.id); continue; }
      const hh = n.get(t.id) || 0, c = this.sum(t, pull.get(t.id) || 0, gr.get(t.id) || 0, now), s = (now - t.start) / 1000, need = this.need(t), r = (c - need) / need;
      const v = r >= 0 ? 0.04 + Math.min(r, 0.5) * 0.12 : c === 0 ? (s < 30 ? -0.045 : -0.08) : Math.max(-0.04, r * 0.08);
      t.h = Math.min(1, t.h + dt * (t.knot > now ? Math.max(0, v) : v));
      if (t.h <= 0 && now >= (t.lock.save || 0)) for (const [ws, p] of this.people) if (p.hold && p.team === t.id && p.bag.includes("save")) {      // somebody carries a rescue
        p.bag.splice(p.bag.indexOf("save"), 1); t.h = 0.55; t.lock.save = now + 60000; this.stat("use_save"); this.purse(ws, p); this.effect(ws, t, "save", 0, now); break;
      }
      if (this.tick % 3 === 0 && t.tape.length < 1200) t.tape += Math.min(9, Math.floor(Math.max(0, t.h) * 10));
      if (t.h <= 0) {
        t.up = false; t.h = 0; t.last = s; t.cool = now + 2500;
        const rec = s > t.best && t.best > 0; if (t.day !== day()) { t.day = day(); t.dbest = 0; }
        t.dbest = Math.max(t.dbest, s); t.best = Math.max(t.best, s); this.save(t); this.record(t, s);
        says.set(t.id, JSON.stringify({ k: "fell", s: +s.toFixed(1), n: hh, lv: t.L, rec, today: +t.dbest.toFixed(1), best: +t.best.toFixed(1) })); fell.push(t); continue;
      }
      alive++; const L = levelOf(s), o = {};
      if (L > t.L) { t.L = L; o.level = hour; }
      if (L % 5 === 0 && s % LEVEL >= STORM && t.gold !== L) { t.gold = L; o.gold = 2; }
      if (t.ghost && s > t.ghost.s) { const g = t.ghost; t.ghost = this.pick(t, s + 5); this.shout(t, this.rival(t, g)); this.stat("beaten"); o.rival = 1; }
      if (o.level || o.gold || o.rival) won.set(t.id, o);
      says.set(t.id, JSON.stringify(this.line(t, now, c, hh, w.get(t.id) || 0)));
    }
    const world = this.tick % 3 === 0 || fell.length ? JSON.stringify(this.world()) : null;
    const falls = fell.filter(t => !t.id.startsWith("g:")).map(t => [t.id, JSON.stringify({ k: "down", t: t.id, s: Math.round(t.last) })]);
    for (const [ws, p] of this.people) {
      const m = p.team && says.get(p.team); if (m) this.send(ws, m);
      const o = p.hold && won.get(p.team), t = o && this.teams.get(p.team);
      if (o) { if (o.level) { if (p.part >= 15) this.gift(ws, p, t, "level", o.level); p.part = 0; } if (o.gold && p.part >= 15) this.gift(ws, p, t, "gold", o.gold); if (o.rival && p.part >= 5) this.gift(ws, p, t, "rival"); }
      if (fell.length && fell.some(t => t.id === p.team)) { p.hold = false; p.ev = null; p.heat = 0; p.part = 0; p.hello = 0; }
      if (world) this.send(ws, world);
      for (const [id, msg] of falls) if (id !== p.team) this.send(ws, msg);
    }
    if (this.tick % 15 === 0 || fell.length) this.ctx.storage.put("live", { at: now, up: [...this.teams.values()].filter(t => t.up).map(t => [t.id, t.start, t.h]) });
    if (this.tick % 60 === 0) for (const [k, v] of this.kept) if (now - v.at > KEEP) this.kept.delete(k);
    if (!alive) { clearInterval(this.timer); this.timer = null; }   // nobody holding: the object may sleep
  }
}
