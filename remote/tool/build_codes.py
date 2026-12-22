#!/usr/bin/env python3
"""Builds assets/data/codes.bin.gz and codes.json for the remote.

    build_codes.py <Flipper-IRDB checkout> <ac_off.txt> <ac_on.txt>

* TVs, receivers, fans, projectors and sound bars come from Flipper-IRDB (CC0): the address and
  command of every button are turned into on/off durations here.
* Air conditioners come from the ac files: every state recorded from IRremoteESP8266's own encoders
  (tool/ac_states.cpp), so no protocol is re-implemented by hand. ac_off.txt starts from a unit that
  is off, ac_on.txt from one that is running: they differ where the protocol only has a "flip the
  power" bit, and those units get a separate list of start signals.

Every signal is stored once: carrier frequency, a table of up to 16 durations, and one nibble per step.
"""
import collections
import gzip
import json
import pathlib
import re
import struct
import sys

OUT = pathlib.Path(__file__).resolve().parent.parent / 'assets/data'

# ------------------------------------------------------------------ protocols (durations in microseconds)


def bits(value, n):
    return [(value >> i) & 1 for i in range(n)]


def join(parts):
    """Merges neighbouring on-on / off-off pieces; positive is on, negative is off."""
    out = []
    for p in parts:
        if p == 0:
            continue
        if out and (out[-1] > 0) == (p > 0):
            out[-1] += p
        else:
            out.append(p)
    while out and out[0] < 0:
        out.pop(0)
    return [abs(p) for p in out]


def pulse_distance(data, head, mark, zero, one, gap=40000):
    seq = [head[0], -head[1]]
    for b in data:
        seq += [mark, -(one if b else zero)]
    return join(seq + [mark, -gap])


def nec(a, c, ext=False):
    if ext:
        data = bits(a & 0xFFFF, 16) + bits(c & 0xFFFF, 16)
    else:
        a, c = a & 0xFF, c & 0xFF
        data = bits(a, 8) + bits(a ^ 0xFF, 8) + bits(c, 8) + bits(c ^ 0xFF, 8)
    return 38000, pulse_distance(data, (9000, 4500), 560, 560, 1690), 'nec'


def nec42(a, c):
    a, c = a & 0x1FFF, c & 0xFF
    return 38000, pulse_distance(bits(a, 13) + bits(a ^ 0x1FFF, 13) + bits(c, 8) + bits(c ^ 0xFF, 8), (9000, 4500), 560, 560, 1690), 'nec'


def samsung32(a, c):
    a, c = a & 0xFF, c & 0xFF
    return 38000, pulse_distance(bits(a, 8) + bits(a, 8) + bits(c, 8) + bits(c ^ 0xFF, 8), (4500, 4500), 550, 550, 1650), 'samsung'


def pioneer(a, c):
    a, c = a & 0xFF, c & 0xFF
    one = pulse_distance(bits(a, 8) + bits(a ^ 0xFF, 8) + bits(c, 8) + bits(c ^ 0xFF, 8), (8500, 4225), 500, 500, 1500, 25500)
    return 40000, one + one, 'pioneer'


def rca(a, c):
    a, c = a & 0xF, c & 0xFF
    msb = lambda v, n: list(reversed(bits(v, n)))
    data = msb(a, 4) + msb(c, 8) + msb(a ^ 0xF, 4) + msb(c ^ 0xFF, 8)
    return 56000, pulse_distance(data, (4000, 4000), 500, 1000, 2000, 8000), 'rca'


def sirc(a, c, n):
    data = bits(c & 0x7F, 7) + bits(a, {12: 5, 15: 8, 20: 13}[n])
    seq = [2400, -600]
    for i, b in enumerate(data):
        seq += [1200 if b else 600, -600]
    frame = join(seq)
    length = sum(frame)
    frame[-1] += 45000 - length if length < 45000 else 0
    if len(frame) % 2:
        frame.append(max(10000, 45000 - length))
    return 40000, frame * 3, 'sirc'


def kaseikyo(a, c):
    # Flipper packs: genre2:4 | vendor:16 | genre1:4 | id:2 in the address, data:10 in the command.
    id_, vendor, genre1, genre2 = (a >> 24) & 3, (a >> 8) & 0xFFFF, (a >> 4) & 0xF, a & 0xF
    b = [vendor & 0xFF, vendor >> 8, 0, 0, 0, 0]
    parity = b[0] ^ b[1]
    parity = (parity & 0xF) ^ (parity >> 4)
    b[2] = parity | (genre1 << 4)
    b[3] = genre2 | ((c & 0xF) << 4)
    b[4] = (id_ << 6) | (c >> 4)
    b[5] = b[2] ^ b[3] ^ b[4]
    data = [x for v in b for x in bits(v, 8)]
    return 37000, pulse_distance(data, (3456, 1728), 432, 432, 1296, 74000), 'kaseikyo'


def rc5(a, c, toggle, ext=False):
    # RC5X carries command bit 6, inverted, in the second start bit.
    s2 = 1 if c < 64 else 0
    word = [1, s2, toggle] + list(reversed(bits(a & 0x1F, 5))) + list(reversed(bits(c & 0x3F, 6)))
    seq = []
    for b in word:
        seq += [-889, 889] if b else [889, -889]
    return 36000, join(seq + [-89000]), 'rc5'


def rc6(a, c, toggle):
    t = 444
    seq = [6 * t, -2 * t]
    for i, b in enumerate([1, 0, 0, 0, toggle] + list(reversed(bits(a & 0xFF, 8))) + list(reversed(bits(c & 0xFF, 8)))):
        w = 2 * t if i == 4 else t
        seq += [w, -w] if b else [-w, w]
    return 36000, join(seq + [-83000]), 'rc6'


def number(field):
    return int.from_bytes(bytes(int(x, 16) for x in field.split()), 'little')


def encode(entry):
    """All forms of one button: two when the protocol flips a toggle bit between presses."""
    if entry.get('type') == 'raw':
        f, d = int(entry['frequency']), [int(x) for x in entry['data'].split()]
        if not 10 <= len(d) <= 400 or max(d) > 200000 or not 30000 <= f <= 60000:
            return []
        if len(d) % 2:
            d.append(40000)
        return [(f, squeeze(d))]
    p, a, c = entry['protocol'], number(entry['address']), number(entry['command'])
    if p == 'NEC':
        return [nec(a, c)[:2]]
    if p == 'NECext':
        return [nec(a, c, True)[:2]]
    if p == 'NEC42':
        return [nec42(a, c)[:2]]
    if p == 'Samsung32':
        return [samsung32(a, c)[:2]]
    if p == 'RCA':
        return [rca(a, c)[:2]]
    if p == 'Pioneer':
        return [pioneer(a, c)[:2]]
    if p in ('SIRC', 'SIRC15', 'SIRC20'):
        return [sirc(a, c, {'SIRC': 12, 'SIRC15': 15, 'SIRC20': 20}[p])[:2]]
    if p == 'Kaseikyo':
        return [kaseikyo(a, c)[:2]]
    if p in ('RC5', 'RC5X'):
        return [rc5(a, c, t)[:2] for t in (0, 1)]
    if p == 'RC6':
        return [rc6(a, c, t)[:2] for t in (0, 1)]
    return []


def squeeze(d):
    """Learned signals jitter by a few microseconds: group them so 16 distinct durations are enough."""
    values = sorted(set(d))
    for tolerance in (.08, .12, .18, .25, .35, .5):
        groups = [[values[0]]]
        for v in values[1:]:
            if v <= groups[-1][0] * (1 + tolerance) + 40:
                groups[-1].append(v)
            else:
                groups.append([v])
        if len(groups) <= 16:
            count = collections.Counter(d)
            mean = {v: round(sum(x * count[x] for x in g) / sum(count[x] for x in g)) for g in groups for v in g}
            return [mean[v] for v in d]
    return d[:0]


# ------------------------------------------------------------------ the Flipper files

KEYS = {
    'power': ['power', 'pwr', 'on/off', 'on_off', 'power_toggle', 'standby', 'power_on_off'],
    'vol+': ['vol_up', 'vol+', 'volume_up', 'volume+', 'vol +', 'volup', 'vol_+', 'volume up'],
    'vol-': ['vol_dn', 'vol-', 'vol_down', 'volume_down', 'volume-', 'vol -', 'voldown', 'vol_-', 'volume down'],
    'mute': ['mute'],
    'ch+': ['ch_next', 'ch+', 'ch_up', 'channel_up', 'chan_up', 'prog_up', 'p+', 'ch +', 'chup', 'channel+'],
    'ch-': ['ch_prev', 'ch-', 'ch_down', 'ch_dn', 'channel_down', 'chan_down', 'prog_down', 'p-', 'ch -', 'chdown', 'channel-'],
    'source': ['source', 'input', 'tv_input', 'inputs', 'av', 'tv/av', 'src'],
    'menu': ['menu', 'settings', 'setup', 'q.menu'],
    'home': ['home', 'smart_hub', 'smart'],
    'ok': ['ok', 'enter', 'select', 'okay'],
    'up': ['up'], 'down': ['down', 'dn'], 'left': ['left'], 'right': ['right'],
    'back': ['back', 'return', 'exit'],
    'info': ['info', 'display', 'i'],
    'guide': ['guide', 'epg'],
    'speed': ['speed', 'fan_speed', 'speed_up', 'speed+', 'fan'],
    'swing': ['swing', 'rotate', 'oscillate', 'osc', 'oscillation'],
    'timer': ['timer', 'sleep'],
    'mode': ['mode'],
    'play': ['play', 'play_pause', 'play/pause'],
    **{str(n): [str(n)] for n in range(10)},
}
NAMES = {alias: key for key, aliases in KEYS.items() for alias in aliases}

CATEGORIES = {
    'tv': ['TVs'],
    'box': ['Cable_Boxes', 'DVB-T', 'Streaming_Devices', 'TV_Tuner'],
    'fan': ['Fans'],
    'projector': ['Projectors'],
    'audio': ['SoundBars', 'Audio_and_Video_Receivers'],
}
NEEDED = {'tv': ['power', 'vol+', 'vol-'], 'box': ['power'], 'fan': ['power'], 'projector': ['power'], 'audio': ['power', 'vol+', 'vol-']}
SKIP_BRANDS = {'BrandUnknown', 'Hotels', 'Enseo', 'GuestTek', 'LodgeNet', 'PDi', 'Disney'}


def read(path):
    entries, cur = [], {}
    for line in path.read_text(encoding='utf-8', errors='ignore').splitlines():
        line = line.strip()
        if line.startswith('#') or not line:
            if cur.get('name'):
                entries.append(cur)
            cur = {}
            continue
        if ':' in line:
            k, v = line.split(':', 1)
            if k == 'name' and cur.get('name'):
                entries.append(cur)
                cur = {}
            cur[k.strip()] = v.strip()
    if cur.get('name'):
        entries.append(cur)
    return entries


class Pool:
    """Identical signals are stored once."""

    def __init__(self):
        self.blob = bytearray()
        self.index = {}
        self.count = 0
        self.offsets = []

    def add(self, freq, d):
        key = (freq, tuple(d))
        if key in self.index:
            return self.index[key]
        table = sorted(set(d))
        assert 0 < len(table) <= 16 and len(d) % 2 == 0 and len(d) < 65536, (len(table), len(d))
        assert all(0 < v < 2 ** 24 for v in table)
        self.offsets.append(len(self.blob))
        self.blob += struct.pack('<HBH', freq // 10, len(table), len(d))
        for v in table:
            self.blob += v.to_bytes(3, 'little')
        at = {v: i for i, v in enumerate(table)}
        n = [at[v] for v in d] + ([0] if len(d) % 2 else [])
        self.blob += bytes(n[i] | n[i + 1] << 4 for i in range(0, len(n), 2))
        self.index[key] = self.count
        self.count += 1
        return self.count - 1


def main(irdb, off_file, on_file):
    pool = Pool()
    out = {}
    skipped = collections.Counter()
    for cat, folders in CATEGORIES.items():
        brands = collections.defaultdict(list)
        for folder in folders:
            root = pathlib.Path(irdb) / folder
            for path in sorted(root.rglob('*.ir')):
                rel = path.relative_to(root).parts
                brand = rel[0] if len(rel) > 1 else path.stem.split('_')[0]
                if brand in SKIP_BRANDS:
                    continue
                keys = {}
                for e in read(path):
                    key = NAMES.get(e['name'].strip().lower().replace(' ', '_')) or NAMES.get(e['name'].strip().lower())
                    if not key or key in keys:
                        continue
                    try:
                        forms = encode(e)
                    except (KeyError, ValueError):
                        forms = []
                    forms = [(f, d) for f, d in forms if d]
                    if forms:
                        keys[key] = [pool.add(f, d) for f, d in forms]
                    else:
                        skipped[e.get('protocol', e.get('type'))] += 1
                if all(k in keys for k in NEEDED[cat]) and len(keys) >= (2 if cat != 'fan' else 1):
                    brands[brand.replace('_', ' ')].append(keys)
        result = {}
        for brand, sets in brands.items():
            # Remotes that agree on power and volume are one remote: keep the fullest.
            best = {}
            for keys in sets:
                sign = tuple(tuple(keys.get(k, ())) for k in ('power', 'vol+', 'vol-', 'ch+', 'ok'))
                if sign not in best or len(keys) > len(best[sign]):
                    best[sign] = keys
            result[brand] = sorted(best.values(), key=lambda k: -len(k))
        out[cat] = dict(sorted(result.items(), key=lambda kv: kv[0].lower()))
    def recorded(path):
        ac = collections.defaultdict(dict)
        for line in open(path):
            proto, model, state, freq, d = line.strip().split('|')
            d = [int(x) for x in d.split(',')]
            if len(d) % 2:
                d.append(40000)
            ac[f'{proto}_{model}' if model != '-1' else proto][state] = pool.add(int(freq), squeeze(d) if len(set(d)) > 16 else d)
        return ac

    ac, start = recorded(on_file), recorded(off_file)
    order = lambda s: [s[k] for k in sorted(s) if k != 'off']
    out['ac'] = {p: {'off': s['off'], 'on': order(s), **({'start': order(start[p])} if start[p] != s else {})} for p, s in ac.items()}
    states = sorted(k for k in next(iter(ac.values())) if k != 'off')
    assert all(sorted(k for k in s if k != 'off') == states for s in ac.values())
    out['states'] = states
    # For a brand nobody listed: every remote once, the most widely shared power code first.
    out['common'] = {}
    for cat in CATEGORIES:
        shared = collections.defaultdict(list)
        for brand, sets in out[cat].items():
            for i, keys in enumerate(sets):
                shared[keys['power'][0]].append((brand, i, keys))
        ranked = sorted(shared.values(), key=lambda v: (-len({b for b, _, _ in v}), v[0][0]))
        out['common'][cat] = [max(v, key=lambda x: len(x[2]))[:2] for v in ranked]
    OUT.mkdir(parents=True, exist_ok=True)
    raw = struct.pack('<I', pool.count) + struct.pack(f'<{pool.count}I', *pool.offsets) + bytes(pool.blob)
    (OUT / 'signals.gz').write_bytes(gzip.compress(raw, 9, mtime=0))
    (OUT / 'codes.gz').write_bytes(gzip.compress(json.dumps(out, separators=(',', ':'), ensure_ascii=False).encode(), 9, mtime=0))
    print('signals', pool.count, 'raw', len(raw), 'gz', (OUT / 'signals.gz').stat().st_size, 'codes gz', (OUT / 'codes.gz').stat().st_size)
    for cat in CATEGORIES:
        print(cat, len(out[cat]), 'brands', sum(len(v) for v in out[cat].values()), 'remotes')
    print('common', {k: len(v) for k, v in out['common'].items()}, out['common']['tv'][:12])
    print('ac', len(out['ac']), 'protocols', [p for p in out['ac'] if 'start' in out['ac'][p]], len(states), 'states; skipped', dict(skipped))


if __name__ == '__main__':
    main(*sys.argv[1:4])
