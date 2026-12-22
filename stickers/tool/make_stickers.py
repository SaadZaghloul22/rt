#!/usr/bin/env python3
"""Draws every sticker pack into assets/stickers/ (512x512 WebP, tray icon 96x96 PNG) and packs.json.

All characters and lettering are original vector drawings made here. Needs the Cairo font installed.
"""
import io
import json
import pathlib
import shutil
import subprocess

from PIL import Image

OUT = pathlib.Path(__file__).resolve().parent.parent / 'assets/stickers'
INK = '#3A1D12'


_widths = {}


def wide(line):
    """Real width of a line at font size 100, measured by rendering it once."""
    if line not in _widths:
        doc = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 3000 300"><text x="1500" y="200" text-anchor="middle" direction="rtl" '
               f'font-family="Cairo" font-weight="800" font-size="100">{line}</text></svg>')
        png = subprocess.run(['rsvg-convert', '-w', '1500'], input=doc.encode(), stdout=subprocess.PIPE, check=True).stdout
        box = Image.open(io.BytesIO(png)).getbbox()
        _widths[line] = (box[2] - box[0]) * 2
    return _widths[line]


def fitted(lines, size, limit):
    return min([size] + [limit * 100 / wide(l) for l in lines])


def text(lines, y, size, fill, edge='#fff', width=None, spacing=1.12):
    """Centred heavy lettering with a thick outline."""
    if isinstance(lines, str):
        lines = [lines]
    size = fitted(lines, size, width or 470)
    out = []
    for i, l in enumerate(lines):
        yy = y + i * size * spacing
        common = f'x="256" y="{yy:.1f}" text-anchor="middle" font-family="Cairo" font-weight="800" font-size="{size:.1f}" direction="rtl"'
        out.append(f'<text {common} fill="{edge}" stroke="{edge}" stroke-width="{size * .3:.1f}" stroke-linejoin="round">{l}</text>')
    for i, l in enumerate(lines):
        yy = y + i * size * spacing
        common = f'x="256" y="{yy:.1f}" text-anchor="middle" font-family="Cairo" font-weight="800" font-size="{size:.1f}" direction="rtl"'
        out.append(f'<text {common} fill="{fill}">{l}</text>')
    return ''.join(out)


def halo(body, width=26):
    """A white border around a drawing, like a cut-out sticker."""
    return f'<g stroke="#fff" stroke-width="{width}" stroke-linejoin="round" stroke-linecap="round" fill="#fff" class="halo">{body}</g>'


def face(x, y, k, mood, ink=INK):
    """Eyes and mouth; k scales, mood picks the expression."""
    w = f'stroke="{ink}" stroke-width="{9 * k}" stroke-linecap="round" stroke-linejoin="round" fill="none"'
    L, R = x - 42 * k, x + 42 * k
    dot = lambda cx, r=11: f'<ellipse cx="{cx}" cy="{y}" rx="{r * k}" ry="{(r + 4) * k}" fill="{ink}"/><circle cx="{cx - 4 * k}" cy="{y - 6 * k}" r="{4 * k}" fill="#fff"/>'
    cheeks = ''.join(f'<ellipse cx="{c}" cy="{y + 24 * k}" rx="{15 * k}" ry="{9 * k}" fill="#FF7F86" opacity=".7"/>' for c in (x - 70 * k, x + 70 * k))
    smile = f'<path d="M{x - 18 * k} {y + 20 * k} q{18 * k} {20 * k} {36 * k} 0" {w}/>'
    closed = lambda up: ''.join(f'<path d="M{c - 15 * k} {y} q{15 * k} {(-16 if up else 14) * k} {30 * k} 0" {w}/>' for c in (L, R))
    tears = ''.join(f'<path d="M{c} {y + 14 * k} c{12 * k} {18 * k} {14 * k} {24 * k} {14 * k} {32 * k} a{14 * k} {14 * k} 0 0 1 {-28 * k} 0 c0 {-8 * k} {2 * k} {-14 * k} {14 * k} {-32 * k} z" fill="#58B7F0"/>' for c in (L - 14 * k, R + 14 * k))
    brows = lambda a: f'<path d="M{L - 20 * k} {y - (26 - a) * k} L{L + 16 * k} {y - (26 + a) * k}" {w}/><path d="M{R + 20 * k} {y - (26 - a) * k} L{R - 16 * k} {y - (26 + a) * k}" {w}/>'
    m = {
        'happy': dot(L) + dot(R) + cheeks + smile,
        'laugh': closed(True) + cheeks + f'<path d="M{x - 30 * k} {y + 14 * k} h{60 * k} a{30 * k} {34 * k} 0 0 1 {-60 * k} 0 z" fill="{ink}"/><path d="M{x - 16 * k} {y + 38 * k} q{16 * k} {-10 * k} {32 * k} 0 a{20 * k} {16 * k} 0 0 1 {-32 * k} 0 z" fill="#FF7F86"/>',
        'cry': closed(False) + tears + f'<path d="M{x - 18 * k} {y + 40 * k} q{18 * k} {-20 * k} {36 * k} 0" {w}/>',
        'sad': dot(L) + dot(R) + brows(8) + f'<path d="M{x - 16 * k} {y + 34 * k} q{16 * k} {-16 * k} {32 * k} 0" {w}/>',
        'sleep': closed(False) + cheeks + f'<ellipse cx="{x}" cy="{y + 28 * k}" rx="{9 * k}" ry="{8 * k}" fill="{ink}"/>',
        'wow': dot(L, 14) + dot(R, 14) + f'<ellipse cx="{x}" cy="{y + 34 * k}" rx="{13 * k}" ry="{17 * k}" fill="{ink}"/>',
        'angry': dot(L) + dot(R) + brows(-10).replace(f'{y - 36 * k}', f'{y - 36 * k}') + f'<path d="M{L - 22 * k} {y - 34 * k} L{L + 16 * k} {y - 18 * k} M{R + 22 * k} {y - 34 * k} L{R - 16 * k} {y - 18 * k}" {w}/><path d="M{x - 22 * k} {y + 34 * k} h{44 * k}" {w}/>',
        'love': ''.join(f'<path d="M{c} {y + 16 * k} l{-20 * k} {-20 * k} a{11.5 * k} {11.5 * k} 0 0 1 {20 * k} {-12 * k} a{11.5 * k} {11.5 * k} 0 0 1 {20 * k} {12 * k} z" fill="#E8374A"/>' for c in (L, R)) + cheeks + smile,
        'cool': f'<path d="M{L - 34 * k} {y - 18 * k} H{R + 34 * k} L{R + 26 * k} {y + 10 * k} a{20 * k} {14 * k} 0 0 1 {-20 * k} {12 * k} h{-14 * k} a{18 * k} {18 * k} 0 0 1 {-20 * k} {-20 * k} h{-28 * k} a{18 * k} {18 * k} 0 0 1 {-20 * k} {20 * k} h{-14 * k} a{20 * k} {14 * k} 0 0 1 {-20 * k} {-12 * k} z" fill="{ink}"/>' + f'<path d="M{x - 14 * k} {y + 34 * k} q{18 * k} {12 * k} {32 * k} {-4 * k}" {w}/>',
        'wink': dot(L) + f'<path d="M{R - 16 * k} {y} h{32 * k}" {w}/>' + cheeks + smile,
        'meh': f'<path d="M{L - 16 * k} {y} h{32 * k} M{R - 16 * k} {y} h{32 * k} M{x - 20 * k} {y + 32 * k} h{40 * k}" {w}/>',
    }
    # The angry face has its own brows only.
    if mood == 'angry':
        return dot(L) + dot(R) + f'<path d="M{L - 22 * k} {y - 34 * k} L{L + 16 * k} {y - 18 * k} M{R + 22 * k} {y - 34 * k} L{R - 16 * k} {y - 18 * k} M{x - 22 * k} {y + 34 * k} h{44 * k}" {w}/>'
    return m[mood]


def arms(kind, x, y, w, color):
    s = f'stroke="{color}" stroke-width="15" stroke-linecap="round" stroke-linejoin="round" fill="none"'
    L, R = x - w, x + w
    return {
        'down': f'<path d="M{L} {y} q-34 14 -30 52 M{R} {y} q34 14 30 52" {s}/>',
        'up': f'<path d="M{L} {y} q-44 -14 -46 -64 M{R} {y} q44 -14 46 -64" {s}/>',
        'wave': f'<path d="M{L} {y} q-34 14 -30 52 M{R} {y} q48 -10 44 -66" {s}/>',
        'hips': f'<path d="M{L} {y} l-42 24 l36 34 M{R} {y} l42 24 l-36 34" {s}/>',
        'none': '',
    }[kind]


def tea(mood, pose='down'):
    """A glass of tea with a face."""
    glass = 'M176 96 H336 L322 226 Q320 244 330 262 L338 318 Q340 344 312 344 H200 Q172 344 174 318 L182 262 Q192 244 190 226 Z'
    body = arms(pose, 256, 222, 72, '#8A2E0C')
    steam = '<path d="M214 72 q-16 -18 0 -34 q14 -14 2 -30 M256 66 q-16 -18 0 -34 q14 -14 2 -30 M298 72 q-16 -18 0 -34 q14 -14 2 -30" stroke="#C9BDB2" stroke-width="10" stroke-linecap="round" fill="none"/>'
    return (steam + f'<ellipse cx="256" cy="350" rx="126" ry="17" fill="#E8EEF2" stroke="#9DB1BF" stroke-width="7"/>{body}'
            f'<path d="{glass}" fill="#EAF6FB" stroke="#9DB1BF" stroke-width="8" stroke-linejoin="round"/>'
            '<path d="M184 132 H328 L317 226 Q315 246 325 264 L332 316 Q333 334 312 334 H200 Q179 334 180 316 L187 264 Q197 246 195 226 Z" fill="#B8430F"/>'
            '<path d="M184 132 H328 L326 150 H186 Z" fill="#DA6A24"/><path d="M204 160 L210 226 Q210 246 203 264 L198 300" stroke="#fff" stroke-width="9" stroke-linecap="round" fill="none" opacity=".45"/>'
            '<g transform="translate(330 86) rotate(24)"><path d="M0 0 C-20 -30 14 -52 30 -30 C44 -8 20 8 0 0 Z" fill="#4CAF50" stroke="#2E7D32" stroke-width="5"/></g>'
            + face(256, 212, .92, mood, '#fff' if False else '#FFF4E4'))


def camel(mood, pose='none'):
    """A camel's head and neck in a tasselled halter."""
    fur, dark = '#D9A25B', '#8C5A22'
    return (f'<path d="M190 366 C186 300 196 262 214 236 L330 236 C322 280 330 322 344 366 Z" fill="{fur}" stroke="{dark}" stroke-width="8" stroke-linejoin="round"/>'
            f'<path d="M178 92 C150 60 148 40 168 34 C190 32 204 58 206 84 Z M334 92 C362 60 364 40 344 34 C322 32 308 58 306 84 Z" fill="{fur}" stroke="{dark}" stroke-width="8" stroke-linejoin="round"/>'
            f'<path d="M168 150 C162 88 202 62 256 62 C310 62 350 88 344 150 C342 190 356 214 352 246 C346 288 304 302 256 302 C208 302 166 288 160 246 C156 214 170 190 168 150 Z" fill="{fur}" stroke="{dark}" stroke-width="8"/>'
            f'<path d="M200 76 C214 44 236 60 244 42 C252 60 274 40 282 60 C296 50 306 66 310 78 C278 60 232 60 200 76 Z" fill="{dark}"/>'
            f'<path d="M170 214 C196 196 316 196 342 214 C358 262 330 296 256 296 C182 296 154 262 170 214 Z" fill="#F0CB92"/>'
            f'<path d="M224 222 q-10 8 -4 16 M288 222 q10 8 4 16" stroke="{dark}" stroke-width="8" stroke-linecap="round" fill="none"/>'
            '<path d="M163 182 C200 198 312 198 349 182" stroke="#C6393F" stroke-width="13" fill="none"/>'
            '<g fill="#F5B73B" stroke="#C6393F" stroke-width="4"><circle cx="200" cy="193" r="8"/><circle cx="256" cy="197" r="8"/><circle cx="312" cy="193" r="8"/></g>'
            + camel_face(mood))


def camel_face(mood):
    eyes = face(256, 140, 1, mood)
    # The camel's mouth sits low on the muzzle, so split the drawing: eyes above, mouth below.
    return f'<g>{eyes_only(256, 138, 1.05, mood)}</g><g>{mouth_only(256, 254, 1.05, mood)}</g>' if eyes else ''


def _parts(x, y, k, mood):
    return face(x, y, k, mood)


def eyes_only(x, y, k, mood):
    w = f'stroke="{INK}" stroke-width="{9 * k}" stroke-linecap="round" stroke-linejoin="round" fill="none"'
    L, R = x - 42 * k, x + 42 * k
    s = lambda c: -1 if c < x else 1
    dot = lambda c, r=11: f'<ellipse cx="{c}" cy="{y}" rx="{r * k}" ry="{(r + 5) * k}" fill="{INK}"/><circle cx="{c - 4 * k}" cy="{y - 6 * k}" r="{4 * k}" fill="#fff"/><path d="M{c + s(c) * 14 * k} {y - 10 * k} l{s(c) * 11 * k} {-7 * k}" {w}/>'
    arc = lambda up: ''.join(f'<path d="M{c - 17 * k} {y} q{17 * k} {(-18 if up else 15) * k} {34 * k} 0" {w}/>' for c in (L, R))
    lids = ''.join(f'<path d="M{c - 17 * k} {y - 8 * k} h{34 * k}" {w}/><circle cx="{c}" cy="{y + 2 * k}" r="{8 * k}" fill="{INK}"/>' for c in (L, R))
    brows = f'<path d="M{L - 22 * k} {y - 36 * k} L{L + 16 * k} {y - 20 * k} M{R + 22 * k} {y - 36 * k} L{R - 16 * k} {y - 20 * k}" {w}/>'
    worry = f'<path d="M{L - 20 * k} {y - 22 * k} L{L + 14 * k} {y - 38 * k} M{R + 20 * k} {y - 22 * k} L{R - 14 * k} {y - 38 * k}" {w}/>'
    tears = ''.join(f'<path d="M{c} {y + 12 * k} c{12 * k} {18 * k} {13 * k} {22 * k} {13 * k} {30 * k} a{13 * k} {13 * k} 0 0 1 {-26 * k} 0 c0 {-8 * k} {2 * k} {-12 * k} {13 * k} {-30 * k} z" fill="#58B7F0"/>' for c in (L, R))
    hearts = ''.join(f'<path d="M{c} {y + 18 * k} l{-22 * k} {-22 * k} a{12.5 * k} {12.5 * k} 0 0 1 {22 * k} {-13 * k} a{12.5 * k} {12.5 * k} 0 0 1 {22 * k} {13 * k} z" fill="#E8374A"/>' for c in (L, R))
    glasses = f'<path d="M{L - 40 * k} {y - 16 * k} H{R + 40 * k} L{R + 34 * k} {y + 8 * k} q{-4 * k} {16 * k} {-34 * k} {16 * k} q{-30 * k} 0 {-34 * k} {-20 * k} h{-16 * k} q{-4 * k} {20 * k} {-34 * k} {20 * k} q{-30 * k} 0 {-34 * k} {-16 * k} z" fill="{INK}"/>'
    return {'happy': dot(L) + dot(R), 'laugh': arc(True), 'cry': arc(False) + tears, 'sad': dot(L) + dot(R) + worry, 'sleep': arc(False), 'wow': dot(L, 15) + dot(R, 15),
            'angry': dot(L) + dot(R) + brows, 'love': hearts, 'cool': glasses, 'wink': dot(L) + f'<path d="M{R - 17 * k} {y} h{34 * k}" {w}/>', 'meh': lids}[mood]


def mouth_only(x, y, k, mood):
    w = f'stroke="{INK}" stroke-width="{9 * k}" stroke-linecap="round" stroke-linejoin="round" fill="none"'
    smile = f'<path d="M{x - 34 * k} {y} q{34 * k} {28 * k} {68 * k} 0" {w}/>'
    flat = f'<path d="M{x - 28 * k} {y + 8 * k} h{56 * k}" {w}/>'
    frown = f'<path d="M{x - 28 * k} {y + 18 * k} q{28 * k} {-24 * k} {56 * k} 0" {w}/>'
    big = f'<path d="M{x - 40 * k} {y - 6 * k} h{80 * k} a{40 * k} {38 * k} 0 0 1 {-80 * k} 0 z" fill="{INK}"/><path d="M{x - 26 * k} {y - 4 * k} h{52 * k} v{9 * k} h{-52 * k} z" fill="#fff"/>'
    oh = f'<ellipse cx="{x}" cy="{y + 8 * k}" rx="{15 * k}" ry="{18 * k}" fill="{INK}"/>'
    return {'happy': smile, 'laugh': big, 'cry': frown, 'sad': frown, 'sleep': oh, 'wow': oh, 'angry': flat, 'love': smile, 'cool': smile, 'wink': smile, 'meh': flat}[mood]


def samosa(mood, pose='down'):
    fill, dark = '#F3BE6B', '#8A4A17'
    return (arms(pose, 256, 250, 96, dark)
            + f'<path d="M226 72 C238 50 274 50 286 72 L392 262 C414 304 396 336 352 336 C296 344 216 344 160 336 C116 336 98 304 120 262 Z" fill="{fill}" stroke="{dark}" stroke-width="9" stroke-linejoin="round"/>'
            '<path d="M128 286 C196 302 316 302 384 286" stroke="#C57A24" stroke-width="9" fill="none" stroke-linecap="round"/>'
            '<path d="M160 304 l6 20 M206 310 l4 20 M256 312 v20 M306 310 l-4 20 M352 304 l-6 20" stroke="#C57A24" stroke-width="9" stroke-linecap="round"/>'
            '<ellipse cx="222" cy="110" rx="24" ry="9" transform="rotate(-58 222 110)" fill="#fff" opacity=".6"/>'
            + face(256, 218, .95, mood))


BUBBLES = [('#FFD23F', '#22262C'), ('#1FA97A', '#FFFFFF'), ('#EF5B3A', '#FFFFFF'), ('#2F6BD8', '#FFFFFF'), ('#FFFFFF', '#C0282F'), ('#6B3FA0', '#FFFFFF'), ('#22262C', '#FFD23F'), ('#FF8FB1', '#4A1230')]


def bubble(lines, i, tail=True):
    """A speech bubble with heavy lettering: for replies."""
    if isinstance(lines, str):
        lines = [lines]
    fill, ink = BUBBLES[i % len(BUBBLES)]
    n = len(lines)
    size = fitted(lines, min(150, 250 / n), 392)
    h = max(170, n * size * 1.2 + 90)
    top = 236 - h / 2
    side = 1 if i % 2 else -1
    x = 256 + side * 120
    shape = f'<rect x="22" y="{top}" width="468" height="{h}" rx="{min(76, h / 2.4)}"/>'
    if tail:
        shape += f'<path d="M{x - 40} {top + h - 14} L{x + side * 46} {top + h + 74} L{x + 44} {top + h - 14} Z"/>'
    turn = [-4, 3, -2, 5][i % 4]
    out = f'<g transform="rotate({turn} 256 256)"><g fill="#fff" stroke="#fff" stroke-width="30" stroke-linejoin="round">{shape}</g><g fill="{fill}" stroke="{fill}" stroke-width="2">{shape}</g>'
    y = top + h / 2 - (n - 1) * size * .6 + size * .34
    for k, l in enumerate(lines):
        out += f'<text x="256" y="{y + k * size * 1.2:.1f}" text-anchor="middle" direction="rtl" font-family="Cairo" font-weight="800" font-size="{size:.1f}" fill="{ink}">{l}</text>'
    return out + '</g>'


def note(lines, i):
    """Office notes: paper pinned with tape."""
    if isinstance(lines, str):
        lines = [lines]
    paper, ink, tape = [('#FFF3B0', '#4A3B00', '#E8A33D'), ('#CFE8FF', '#0F3A63', '#4A8FD0'), ('#FFD6DE', '#6B1230', '#E36A8B'), ('#D8F5D0', '#1D4D16', '#63B054')][i % 4]
    n = len(lines)
    size = fitted(lines, min(118, 300 / n), 366)
    turn = [-5, 4, -3, 6][i % 4]
    out = f'<g transform="rotate({turn} 256 256)"><rect x="44" y="70" width="424" height="386" fill="#fff" stroke="#fff" stroke-width="26" stroke-linejoin="round"/><rect x="44" y="70" width="424" height="386" fill="{paper}"/>'
    out += f'<path d="M468 380 V456 H392 Z" fill="#fff" opacity=".65"/><rect x="176" y="44" width="160" height="50" fill="{tape}" opacity=".9" transform="rotate(-3 256 69)"/>'
    y = 268 - (n - 1) * size * .6 + size * .34
    for k, l in enumerate(lines):
        out += f'<text x="256" y="{y + k * size * 1.2:.1f}" text-anchor="middle" direction="rtl" font-family="Cairo" font-weight="800" font-size="{size:.1f}" fill="{ink}">{l}</text>'
    return out + '</g>'


def lantern():
    return ('<path d="M256 26 v26 M226 84 L256 50 L286 84 Z" stroke="#B9770E" stroke-width="9" fill="#F5B73B" stroke-linejoin="round"/>'
            '<path d="M206 92 H306 L326 128 H186 Z" fill="#C6393F" stroke="#B9770E" stroke-width="7" stroke-linejoin="round"/>'
            '<path d="M190 128 H322 L306 244 H206 Z" fill="#FFE59A" stroke="#B9770E" stroke-width="8" stroke-linejoin="round"/>'
            '<path d="M256 128 V244 M223 128 L228 244 M289 128 L284 244" stroke="#B9770E" stroke-width="7"/><path d="M196 244 H316 L326 272 H186 Z" fill="#1FA97A" stroke="#B9770E" stroke-width="7" stroke-linejoin="round"/>')


def crescent():
    return ('<path d="M300 60 A108 108 0 1 0 330 236 A88 88 0 1 1 300 60 Z" fill="#F5B73B" stroke="#B9770E" stroke-width="7" stroke-linejoin="round"/>'
            '<path d="M330 110 l10 24 l26 3 l-20 17 l6 26 l-22 -14 l-22 14 l6 -26 l-20 -17 l26 -3 z" fill="#FFE59A" stroke="#B9770E" stroke-width="6" stroke-linejoin="round"/>')


def flower():
    petals = ''.join(f'<ellipse cx="256" cy="92" rx="36" ry="54" transform="rotate({a} 256 150)" fill="#FF8FB1" stroke="#C2436B" stroke-width="6"/>' for a in range(0, 360, 60))
    return petals + '<circle cx="256" cy="150" r="36" fill="#FFD23F" stroke="#C48A0A" stroke-width="6"/>'


def sun():
    rays = ''.join(f'<path d="M256 34 v30" transform="rotate({a} 256 156)" stroke="#F08A2C" stroke-width="16" stroke-linecap="round"/>' for a in range(0, 360, 30))
    return rays + '<circle cx="256" cy="156" r="82" fill="#FFD23F" stroke="#F08A2C" stroke-width="8"/>' + face(256, 144, .8, 'happy')


def moon():
    return '<path d="M296 52 A110 110 0 1 0 344 222 A92 92 0 0 1 296 52 Z" fill="#8FA6F0" stroke="#3B4FA8" stroke-width="8" stroke-linejoin="round"/>' + face(218, 160, .62, 'sleep', '#1D2A66') + ''.join(f'<circle cx="{x}" cy="{y}" r="7" fill="#FFD23F"/>' for x, y in ((336, 90), (372, 140), (352, 60)))


def gift():
    return ('<rect x="156" y="120" width="200" height="150" rx="10" fill="#C6393F" stroke="#7E1C22" stroke-width="8"/><rect x="140" y="88" width="232" height="50" rx="10" fill="#E0525C" stroke="#7E1C22" stroke-width="8"/>'
            '<rect x="238" y="88" width="36" height="182" fill="#FFD23F"/><path d="M256 88 C196 30 176 78 256 88 C336 78 316 30 256 88 Z" fill="none" stroke="#FFD23F" stroke-width="16" stroke-linejoin="round"/>')


def heart():
    return '<path d="M256 262 L142 150 A62 62 0 0 1 256 96 A62 62 0 0 1 370 150 Z" fill="#E8374A" stroke="#9E1526" stroke-width="8" stroke-linejoin="round"/>' + face(256, 150, .8, 'love').replace('#E8374A', '#fff')


def card(art, lines, color):
    lines = [lines] if isinstance(lines, str) else lines
    return halo(art) + art + text(lines, 384 if len(lines) == 1 else 352, 112 if len(lines) == 1 else 92, color)


def cast(draw, mood, pose, lines, color):
    lines = [lines] if isinstance(lines, str) else lines
    art = f'<g transform="translate(26 8) scale(.9)">{draw(mood, pose)}</g>' if len(lines) == 1 else f'<g transform="translate(64 0) scale(.75)">{draw(mood, pose)}</g>'
    return halo(art) + art + text(lines, 446 if len(lines) == 1 else 372, 108 if len(lines) == 1 else 92, color)


T, C, S = '#8A2E0C', '#7A4A12', '#B3541A'
PACKS = [
    dict(id='shay', name='كوباية شاي', tray=lambda: tea('happy', 'down'), items=[
        (cast(tea, 'happy', 'wave', 'صباح الشاي', T), '☕😊'),
        (cast(tea, 'cool', 'hips', 'اشرب وروّق', T), '😎☕'),
        (cast(tea, 'laugh', 'up', 'هههههههه', T), '😂🤣'),
        (cast(tea, 'cry', 'down', 'مش قادر', T), '😭😢'),
        (cast(tea, 'angry', 'hips', 'اتعصبت', T), '😡😤'),
        (cast(tea, 'wow', 'up', 'إيه ده؟!', T), '😱😮'),
        (cast(tea, 'love', 'up', 'بحبكم', T), '😍❤️'),
        (cast(tea, 'sleep', 'down', 'أنا نمت', T), '😴💤'),
        (cast(tea, 'wink', 'wave', 'تمام يا كبير', T), '😉👍'),
        (cast(tea, 'meh', 'hips', 'يا سلام', T), '🙄😒'),
        (cast(tea, 'sad', 'down', 'زعلان منك', T), '😔💔'),
        (cast(tea, 'happy', 'up', 'ألف مبروك', T), '🎉👏'),
        (cast(tea, 'meh', 'down', ['استنى', 'أخلص الشاي'], T), '✋☕'),
        (cast(tea, 'happy', 'wave', 'باي باي', T), '👋😊'),
    ]),
    dict(id='jamal', name='الجمل الرايق', tray=lambda: camel('cool'), items=[
        (cast(camel, 'cool', 'none', 'كفو', C), '😎👍'),
        (cast(camel, 'happy', 'none', 'يا هلا', C), '👋😊'),
        (cast(camel, 'wink', 'none', 'أبشر', C), '😉👌'),
        (cast(camel, 'wow', 'none', 'وش السالفة؟', C), '😮🤔'),
        (cast(camel, 'cry', 'none', 'تكفى', C), '🙏😭'),
        (cast(camel, 'meh', 'none', 'طفشت', C), '😑😒'),
        (cast(camel, 'laugh', 'none', 'ههههههه', C), '😂🤣'),
        (cast(camel, 'love', 'none', 'فديتك', C), '😍❤️'),
        (cast(camel, 'angry', 'none', 'خلاص عاد', C), '😠😤'),
        (cast(camel, 'sleep', 'none', 'بنام', C), '😴💤'),
        (cast(camel, 'happy', 'none', 'ما عليك', C), '👌🙂'),
        (cast(camel, 'sad', 'none', 'الله يعين', C), '😔🤲'),
    ]),
    dict(id='sambousa', name='سمبوسة جعانة', tray=lambda: samosa('wow', 'none'), items=[
        (cast(samosa, 'cry', 'down', 'جعااان', S), '😩🍽️'),
        (cast(samosa, 'love', 'up', 'أكل!', S), '😍🍴'),
        (cast(samosa, 'happy', 'wave', 'اتفضلوا معانا', S), '😊🍽️'),
        (cast(samosa, 'wow', 'up', 'الفطار فين؟', S), '😮🍳'),
        (cast(samosa, 'happy', 'up', 'صحة وهنا', S), '😋👍'),
        (cast(samosa, 'angry', 'hips', 'مين أكل أكلي؟', S), '😡🍕'),
        (cast(samosa, 'sleep', 'down', 'شبعت ونمت', S), '😴🤤'),
        (cast(samosa, 'cool', 'hips', ['الدايت', 'من بكرة'], S), '😎🥗'),
        (cast(samosa, 'laugh', 'up', 'قربت تستوي', S), '😂🔥'),
        (cast(samosa, 'sad', 'down', 'الأكل خلص', S), '😢🍽️'),
        (cast(samosa, 'wink', 'wave', 'عازمك', S), '😉🍽️'),
        (cast(samosa, 'meh', 'hips', 'مش عاجبني', S), '😒👎'),
    ]),
    dict(id='rodood', name='ردود جاهزة', tray=lambda: bubble('رد', 0), items=[(bubble(l, i), e) for i, (l, e) in enumerate([
        (['ماشي', 'يا باشا'], '👌😎'), (['حصل خير'], '🙂👍'), (['ولا يهمك'], '🤝😊'), (['إنت', 'بتهزر؟'], '😳😂'), (['والله؟'], '🤨😮'), (['أنا في', 'السكة'], '🚗💨'),
        (['خمس', 'دقايق'], '⏰✋'), (['فين', 'الفلوس؟'], '💸🤑'), (['متشكرين'], '🙏😊'), (['عايز أنام'], '😴🛌'), (['على راسي'], '🫡❤️'), (['مش فاهم'], '🤔❓'),
        (['هكلمك', 'بعدين'], '📞⌛'), (['ربنا', 'يسهّل'], '🤲🙂'), (['لأ طبعًا'], '🙅❌'), (['موافق'], '✅👍'),
    ])]),
    dict(id='shoghl', name='يوميات الشغل', tray=lambda: note('شغل', 0), items=[(note(l, i), e) for i, (l, e) in enumerate([
        (['الاجتماع كان', 'ينفع رسالة'], '😑📧'), (['حاضر', 'من عينيا'], '🫡👀'), (['النهارده؟', 'مستحيل'], '🙅📅'), (['خلصت!'], '✅🎉'), (['لسه شغال', 'عليها'], '⏳💻'), (['أنا', 'في إجازة'], '🏖️😎'),
        (['القبض', 'فين؟'], '💰🤔'), (['المدير', 'جه'], '👀🤫'), (['محتاج', 'قهوة'], '☕😩'), (['بكرة', 'إن شاء الله'], '📆🙂'), (['مين طلب', 'التعديل ده؟'], '😤📝'), (['تم'], '✔️👍'),
    ])]),
    dict(id='monasbat', name='تهاني ومناسبات', tray=lambda: lantern(), items=[
        (card(sun(), 'صباح الخير', '#C25A00'), '☀️😊'),
        (card(moon(), 'تصبح على خير', '#2E3C8C'), '🌙😴'),
        (card(lantern(), 'رمضان كريم', '#9A1F2A'), '🌙🕌'),
        (card(crescent(), 'عيد مبارك', '#0E6B4C'), '🎉🌙'),
        (card(crescent(), 'جمعة مباركة', '#7A5200'), '🕌🤲'),
        (card(gift(), 'كل سنة وإنت طيب', '#9A1F2A'), '🎂🎁'),
        (card(gift(), 'مبروك!', '#9A1F2A'), '🎉👏'),
        (card(flower(), 'سلامتك', '#A22B55'), '🌸💐'),
        (card(flower(), 'شكرًا', '#A22B55'), '🙏🌸'),
        (card(heart(), 'وحشتني', '#A5142A'), '❤️🥺'),
        (card(heart(), 'تسلم إيدك', '#A5142A'), '❤️👏'),
        (card(sun(), 'نهارك سعيد', '#C25A00'), '☀️🙂'),
    ]),
]


def render(body, size):
    doc = ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512"><style>.halo *{stroke:#fff !important;fill:#fff !important;opacity:1 !important;stroke-width:34px !important;stroke-linejoin:round}</style>'
           + body + '</svg>')
    png = subprocess.run(['rsvg-convert', '-w', str(size), '-h', str(size)], input=doc.encode(), stdout=subprocess.PIPE, check=True).stdout
    return Image.open(io.BytesIO(png)).convert('RGBA')


def fit(im, size, pad):
    """Centres what was drawn with a transparent margin, as WhatsApp asks."""
    box = im.getbbox()
    im = im.crop(box)
    k = min((size - 2 * pad) / im.width, (size - 2 * pad) / im.height, 1.35)
    im = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)
    out = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    out.paste(im, ((size - im.width) // 2, (size - im.height) // 2))
    return out


def main():
    if OUT.exists():
        shutil.rmtree(OUT)
    index = []
    for p in PACKS:
        d = OUT / p['id']
        d.mkdir(parents=True)
        fit(render(p['tray'](), 384), 96, 3).save(d / 'tray.png')
        stickers = []
        for i, (body, emoji) in enumerate(p['items'], 1):
            im = fit(render(body, 700), 512, 16)
            for q in (90, 80, 70, 60, 50):
                buf = io.BytesIO()
                im.save(buf, 'WEBP', quality=q, method=4)
                if buf.tell() < 95_000:
                    break
            assert buf.tell() < 100_000, (p['id'], i, buf.tell())
            (d / f'{i:02}.webp').write_bytes(buf.getvalue())
            stickers.append({'file': f'{i:02}.webp', 'emojis': split_emoji(emoji)})
        assert 3 <= len(stickers) <= 30
        assert (d / 'tray.png').stat().st_size < 50_000
        index.append({'id': p['id'], 'name': p['name'], 'stickers': stickers})
    (OUT / 'packs.json').write_text(json.dumps(index, ensure_ascii=False, indent=1), encoding='utf-8')
    print({p['id']: len(p['stickers']) for p in index}, sum(f.stat().st_size for f in OUT.rglob('*')) // 1024, 'KB')


def split_emoji(s):
    out = []
    for ch in s:
        if ch in '\ufe0f' and out:
            out[-1] += ch
        else:
            out.append(ch)
    assert 1 <= len(out) <= 3, s
    return out


if __name__ == '__main__':
    main()
