#!/usr/bin/env python3
"""Draws everything the kiosk shows (people, goods, street) as SVG and renders it to assets/art/.

    python3 tool/art.py            needs rsvg-convert
"""
import pathlib
import subprocess
import sys

OUT = pathlib.Path(__file__).resolve().parent.parent / 'assets/art'
INK = '#3B2417'


def render(name, w, h, body, scale=1.0, box=None):
    OUT.mkdir(parents=True, exist_ok=True)
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{box or f"0 0 {w} {h}"}">{body}</svg>'
    subprocess.run(['rsvg-convert', '-w', str(round(w * scale)), '-h', str(round(h * scale)), '-o', str(OUT / f'{name}.png')],
                   input=svg.encode(), check=True)


def shade(c, k):
    r, g, b = (int(c[i:i + 2], 16) for i in (1, 3, 5))
    f = (lambda v: round(v * (1 + k))) if k < 0 else (lambda v: round(v + (255 - v) * k))
    return '#%02X%02X%02X' % tuple(max(0, min(255, f(v))) for v in (r, g, b))


# ------------------------------------------------------------------ people: 400 x 430, shoulders cut by the counter

def face(mood, kid=False, brow=INK, lid=False, lashes=False):
    ey, dx = (196, 40) if not kid else (212, 38)
    out = ''
    for s in (-1, 1):
        x = 200 + s * dx
        if mood == 'happy':
            out += f'<path d="M{x-15} {ey+4} q15 -20 30 0" fill="none" stroke="{INK}" stroke-width="7" stroke-linecap="round"/>'
        else:
            out += f'<ellipse cx="{x}" cy="{ey}" rx="8.500" ry="{10.5 if not lid else 8}" fill="{INK}"/><circle cx="{x+3}" cy="{ey-4}" r="3" fill="#fff"/>'
            if lid:
                out += f'<path d="M{x-14} {ey-6} h28" stroke="{INK}" stroke-width="5" stroke-linecap="round"/>'
        if lashes:
            out += f'<path d="M{x+s*11} {ey-4} l{s*9} -7" stroke="{INK}" stroke-width="5" stroke-linecap="round"/>'
        by = ey - 30
        if mood == 'angry':
            out += f'<path d="M{x-s*17} {by+12} L{x+s*17} {by-5}" stroke="{brow}" stroke-width="9" stroke-linecap="round"/>'
        elif mood == 'happy':
            out += f'<path d="M{x-17} {by} q17 -14 34 0" fill="none" stroke="{brow}" stroke-width="8" stroke-linecap="round"/>'
        else:
            out += f'<path d="M{x-17} {by+2} q17 -7 34 0" fill="none" stroke="{brow}" stroke-width="8" stroke-linecap="round"/>'
    return out


def mouth(mood, y, lip=None):
    c = lip or '#7A2E22'
    if mood == 'happy':
        return f'<path d="M170 {y-4} q30 8 60 0 q-4 32 -30 32 q-26 0 -30 -32 z" fill="#7A2320"/><path d="M175 {y-1} q25 7 50 0 l-2 9 q-23 5 -46 0 z" fill="#fff"/>'
    if mood == 'angry':
        return f'<path d="M174 {y+13} q26 -22 52 0" fill="none" stroke="{c}" stroke-width="8" stroke-linecap="round"/>'
    return f'<path d="M178 {y+4} q22 9 44 0" fill="none" stroke="{c}" stroke-width="8" stroke-linecap="round"/>'


def person(mood, skin='#D99E6E', kid=False, body='', back='', front='', nose=True, brow=INK, moustache='', beard='',
           glasses='', lashes=False, lip=None, lid=False, ears=True, wide=1.0):
    dark = shade(skin, -.16)
    rx, ry, cy = (76 * wide, 88, 200) if not kid else (74, 78, 216)
    my = cy + 50 if not kid else cy + 38
    o = back
    o += f'<path d="M168 {cy+58} h64 v58 q-32 26 -64 0 z" fill="{dark}"/>'
    o += body
    if ears:
        for s in (-1, 1):
            o += f'<ellipse cx="{200+s*(rx+1)}" cy="{cy+4}" rx="13" ry="18" fill="{dark}"/>'
    o += f'<path d="M{200-rx} {cy-20} q0 -68 {rx} -68 q{rx} 0 {rx} 68 q0 {ry+22} -{rx} {ry+22} q-{rx} 0 -{rx} -{ry+22} z" fill="{skin}"/>'
    o += beard
    for s in (-1, 1):
        o += f'<ellipse cx="{200+s*50}" cy="{cy+34}" rx="15" ry="9" fill="#E2705A" opacity=".28"/>'
    o += face(mood, kid, brow, lid, lashes)
    if nose:
        o += f'<path d="M200 {cy+6} q15 22 -3 25" fill="none" stroke="{shade(skin,-.32)}" stroke-width="7" stroke-linecap="round"/>' if not kid else \
             f'<path d="M193 {cy+17} q7 7 14 0" fill="none" stroke="{shade(skin,-.32)}" stroke-width="6" stroke-linecap="round"/>'
    o += mouth(mood, my + (8 if moustache else 0), lip)
    return o + moustache + glasses + front


def shoulders(c, neck='', w=150, top=300):
    return (f'<path d="M{200-w} 440 q2 -104 60 -118 l58 -14 q30 26 60 0 l24 6 q88 14 {w-54} 126 z" fill="{c}"/>'
            if False else f'<path d="M{200-w} 440 C{200-w} 340 {200-w+38} 326 168 {top+4} Q200 {top+34} 232 {top+4} C{200+w-38} 326 {200+w} 340 {200+w} 440 Z" fill="{c}"/>') + neck


def tash(c, w=1.0, thick=22):
    return f'<path d="M200 236 q-{30*w} -{thick*.6} -{52*w} {thick*.75} q{26*w} {thick*.55} {52*w} -2 q{26*w} {thick*.55} {52*w} -{thick*.0+0} q-{22*w} -{thick*1.35} -{52*w} -{thick*.75} z" fill="{c}"/>'


def specs(c='#26262B', r=25, y=196):
    return (f'<g fill="#ffffff" fill-opacity=".22" stroke="{c}" stroke-width="7"><circle cx="160" cy="{y}" r="{r}"/><circle cx="240" cy="{y}" r="{r}"/></g>'
            f'<path d="M185 {y-3} q15 -9 30 0 M135 {y-4} l-14 -5 M265 {y-4} l14 -5" stroke="{c}" stroke-width="7" fill="none" stroke-linecap="round"/>')


def hijab(c, pattern='', wide=False):
    """(behind the head, over the head)"""
    d = shade(c, -.18)
    back = f'<path d="M94 200 Q88 76 200 74 Q312 76 306 200 Q312 292 330 330 L70 330 Q88 292 94 200 Z" fill="{d}"/>'
    front = (f'<path fill-rule="evenodd" d="M98 214 Q88 80 200 78 Q312 80 302 214 Q300 300 262 334 Q200 366 138 334 Q100 300 98 214 Z '
             f'M126 206 Q124 292 200 306 Q276 292 274 206 Q270 128 200 126 Q130 128 126 206 Z" fill="{c}"/>'
             f'<path d="M108 300 Q200 372 292 300 Q330 330 322 372 Q200 420 78 372 Q70 330 108 300 Z" fill="{shade(c,.07)}"/>'
             f'<path d="M118 330 Q200 382 284 326 M104 356 Q190 402 306 350" fill="none" stroke="{d}" stroke-width="6" stroke-linecap="round"/>')
    return back, front + pattern


def dots(c, pts):
    return ''.join(f'<circle cx="{x}" cy="{y}" r="7" fill="{c}"/>' for x, y in pts)


def people():
    P = {}
    flowers = dots('#FFE3B0', [(118, 130), (150, 98), (200, 98), (250, 100), (284, 134), (108, 180), (293, 184), (130, 350), (180, 372), (232, 370), (280, 346)])

    def om_hassan(m):
        b, f = hijab('#A63D57', flowers)
        return person(m, '#D8A074', back=b, front=f, body=shoulders('#5B2F4A'), ears=False, lashes=True, wide=1.06, lip='#A5403E')

    def am_sayed(m):
        cap = '<path d="M126 146 Q128 84 200 82 Q272 84 274 146 Q200 124 126 146 Z" fill="#F3EEE2"/><path d="M126 146 Q200 122 274 146 L274 156 Q200 134 126 156 Z" fill="#D8CFBA"/><path d="M150 112 h100 M142 126 h116" stroke="#D8CFBA" stroke-width="4" stroke-dasharray="8 7"/>'
        return person(m, '#C98A5B', body=shoulders('#7C8FA3', '<path d="M176 312 Q200 332 224 312 L212 360 L188 360 Z" fill="#E8E2D4"/>'), front=cap, brow='#8B8680', moustache=tash('#8B8680'))

    def hamada(m):
        cap = '<path d="M122 170 Q120 100 200 98 Q280 100 278 170 Z" fill="#2E86C8"/><path d="M116 172 Q200 140 292 168 Q314 176 306 188 Q210 160 118 184 Z" fill="#1F639A"/><circle cx="200" cy="102" r="8" fill="#1F639A"/>'
        return person(m, '#C98D5E', kid=True, body=shoulders('#F2B134', '<path d="M118 372 h164 v20 h-164 z" fill="#D84C3E"/>', w=124, top=306), front=cap)

    def medhat(m):
        hair = '<path d="M122 176 Q112 112 158 106 Q200 84 250 104 Q290 118 279 178 Q272 142 252 134 Q200 126 152 134 Q128 142 122 176 Z" fill="#4A4A4F"/>'
        suit = shoulders('#46505E', '<path d="M168 308 L200 346 L232 308 L244 326 L214 440 L186 440 L156 326 Z" fill="#F4F4F2"/><path d="M190 344 h20 l6 14 l-8 82 h-16 l-8 -82 z" fill="#A5322B"/>')
        return person(m, '#E0AC80', body=suit, front=hair, glasses=specs(), brow='#4A4A4F', wide=.95)

    def basant(m):
        curl = lambda pts, r, c: ''.join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{c}"/>' for x, y in pts)
        back = curl([(112, 180), (100, 224), (108, 268), (124, 304), (288, 180), (300, 224), (292, 268), (276, 304), (120, 140), (280, 140)], 36, '#3A2118')
        front = curl([(136, 134), (166, 112), (200, 104), (234, 112), (264, 134)], 30, '#4A2B1E')
        phones = '<path d="M112 196 Q104 78 200 76 Q296 78 288 196" fill="none" stroke="#F4F1EA" stroke-width="12"/><rect x="96" y="176" width="28" height="52" rx="13" fill="#2BB6A3"/><rect x="276" y="176" width="28" height="52" rx="13" fill="#2BB6A3"/>'
        return person(m, '#D59B6C', back=back, body=shoulders('#2BB6A3', '<path d="M168 306 Q200 346 232 306 L240 314 Q200 366 160 314 Z" fill="#1E8E7F"/>', w=132), front=front + phones, lashes=True, ears=False, lip='#C4504C', wide=.95)

    def shawky(m):
        hair = '<path d="M120 180 Q114 100 200 98 Q286 100 280 180 Q276 138 240 132 Q200 126 160 132 Q124 138 120 180 Z" fill="#1F1712"/>'
        gal = shoulders('#5E7A54', '<path d="M182 316 Q200 330 218 316 L212 440 L188 440 Z" fill="#4A6142"/><circle cx="200" cy="356" r="5" fill="#E9E2CF"/><circle cx="200" cy="384" r="5" fill="#E9E2CF"/>', w=168)
        return person(m, '#BE7E50', body=gal, front=hair, moustache=tash('#1F1712', 1.35, 30), wide=1.12, brow='#1F1712')

    def toto(m):
        hair = '<path d="M116 178 L104 120 L136 128 L140 82 L172 108 L196 66 L218 106 L252 80 L256 122 L296 112 L282 178 Q272 146 248 144 L224 160 L200 142 L172 160 L150 144 Q126 148 116 178 Z" fill="#5A3A1E"/>'
        hood = '<path d="M104 330 Q120 292 164 300 Q200 336 236 300 Q280 292 296 330 Q250 372 200 372 Q150 372 104 330 Z" fill="#39394A"/>'
        return person(m, '#DCA679', body=shoulders('#4B4B61', hood + '<path d="M176 352 v50 M224 352 v50" stroke="#E9E2CF" stroke-width="6" stroke-linecap="round"/>', w=130), front=hair, lid=True, wide=.93)

    def mona(m):
        b, f = hijab('#E8DCC6')
        coat = shoulders('#F7F8F8', '<path d="M150 372 L186 440 L150 440 Z M250 372 L214 440 L250 440 Z" fill="#D6DCE0"/>')
        steth = '<path d="M146 366 Q150 424 186 428 M254 366 Q252 400 246 420" fill="none" stroke="#3E4C59" stroke-width="8" stroke-linecap="round"/><circle cx="244" cy="424" r="12" fill="#7E8C99"/>'
        return person(m, '#E3B189', back=b, front=f + steth, body=coat, ears=False, lashes=True, lip='#B9504A', wide=.96, glasses=specs('#7B4A9E', 24))

    def ramy(m):
        hair = '<path d="M122 170 Q118 100 200 98 Q282 100 278 170 L270 140 Q200 122 130 140 Z" fill="#17120F"/>'
        band = '<path d="M121 160 Q200 130 279 160 L278 182 Q200 152 122 182 Z" fill="#E5452F"/>'
        beard = '<path d="M124 214 Q128 300 200 304 Q272 300 276 214 Q262 246 232 240 Q200 232 168 240 Q138 246 124 214 Z" fill="#17120F" opacity=".9"/>'
        return person(m, '#A96B42', body=shoulders('#20242C', '<path d="M118 340 Q140 326 150 440 L108 440 Z M282 340 Q260 326 250 440 L292 440 Z" fill="#E5452F"/>', w=172), front=hair + band, beard=beard, brow='#17120F', lip='#E9B7A0' if m != 'happy' else None, wide=1.04)

    def fathia(m):
        b, f = hijab('#2B2730')
        wr = '<path d="M150 240 q-8 10 -4 22 M250 240 q8 10 4 22 M126 178 l12 6 M274 178 l-12 6" stroke="#A8714A" stroke-width="5" fill="none" stroke-linecap="round"/>'
        return person(m, '#CF9870', back=b, front=f + wr, body=shoulders('#2B2730'), ears=False, brow='#B9B3AE', wide=.98, lip='#A8564A')

    def fawzy(m):
        cap = '<path d="M122 160 Q118 92 200 90 Q282 92 278 160 Z" fill="#B7562A"/><path d="M118 160 Q200 134 282 160 Q300 170 286 178 Q200 150 114 178 Q100 170 118 160 Z" fill="#8D3F1C"/>'
        towel = '<path d="M108 332 Q150 300 168 306 L156 440 L120 440 Z" fill="#F0E6CE"/><path d="M112 366 l46 -8 M114 392 l44 -6" stroke="#D84C3E" stroke-width="6"/>'
        beard = '<path d="M130 232 Q140 298 200 300 Q260 298 270 232 Q250 262 200 262 Q150 262 130 232 Z" fill="#3B2A20" opacity=".35"/>'
        return person(m, '#B97A4C', body=shoulders('#8A8F78', towel), front=cap, beard=beard, moustache=tash('#3B2A20', .85, 18), wide=1.04)

    def salma(m):
        back = '<circle cx="98" cy="180" r="38" fill="#2B1A12"/><circle cx="302" cy="180" r="38" fill="#2B1A12"/><circle cx="120" cy="164" r="13" fill="#FF7AA2"/><circle cx="280" cy="164" r="13" fill="#FF7AA2"/>'
        hair = '<path d="M124 194 Q112 112 200 110 Q288 112 276 194 Q270 158 236 152 Q212 170 200 142 Q188 170 164 152 Q130 158 124 194 Z" fill="#3A241A"/>'
        return person(m, '#D9A074', kid=True, back=back, body=shoulders('#FF8FB1', '<path d="M160 312 Q200 350 240 312 L232 344 Q200 366 168 344 Z" fill="#fff"/>', w=118, top=306), front=hair, lashes=True)

    def karim(m):
        hair = '<path d="M120 172 Q110 98 176 100 Q232 78 268 108 Q292 124 278 176 Q272 146 256 140 Q196 150 166 124 Q160 144 132 146 Q122 156 120 172 Z" fill="#241711"/>'
        suit = shoulders('#1E2B4D', '<path d="M168 308 L200 340 L232 308 L246 324 L212 440 L188 440 L154 324 Z" fill="#fff"/><path d="M200 340 l-26 -14 v30 z M200 340 l26 -14 v30 z" fill="#8B1E2D"/><circle cx="200" cy="340" r="7" fill="#6A1420"/><circle cx="276" cy="368" r="11" fill="#F6F0E2"/><circle cx="276" cy="368" r="5" fill="#E5452F"/>')
        return person(m, '#DBA274', body=suit, front=hair, beard='<path d="M172 276 Q200 312 228 276 Q200 290 172 276 Z" fill="#241711"/>', wide=.98)

    def waleed(m):
        hat = '<path d="M118 158 Q116 84 200 82 Q284 84 282 158 Z" fill="#F6C21C"/><path d="M100 158 Q200 130 300 158 Q306 172 294 174 Q200 148 106 174 Q94 172 100 158 Z" fill="#D9A40F"/><path d="M186 82 h28 v54 h-28 z" fill="#FFD95A"/>'
        vest = shoulders('#54708C', '<path d="M126 336 L160 318 L182 440 L112 440 Z M274 336 L240 318 L218 440 L288 440 Z" fill="#F07A1C"/><path d="M116 398 h60 M224 398 h60" stroke="#FFF3B8" stroke-width="12"/>', w=160)
        beard = '<path d="M128 224 Q134 302 200 304 Q266 302 272 224 Q254 256 200 254 Q146 256 128 224 Z" fill="#2B1C13"/>'
        return person(m, '#B8774A', body=vest, front=hat, beard=beard, lip='#E3A48C' if m != 'happy' else None, brow='#2B1C13')

    def seller(m):
        hair = '<path d="M122 172 Q118 104 200 104 Q282 104 278 172 Q262 138 200 136 Q138 138 122 172 Z" fill="#6B5A4B"/>'
        box = '<rect x="66" y="352" width="268" height="90" rx="6" fill="#C08A4E"/><path d="M66 372 h268 M190 352 v90 h22 v-90 z" fill="#A9743B" stroke="#A9743B" stroke-width="4"/>'
        return person(m, '#CB8F62', body=shoulders('#C9B28A', w=156), front=hair + box, moustache=tash('#6B5A4B', .9, 18), wide=1.02)

    def abla(m):
        b, f = hijab('#3F7F8C')
        return person(m, '#D9A47B', back=b, front=f, body=shoulders('#C9836B'), ears=False, lashes=True, lip='#B0524A')

    P.update(hassan=om_hassan, sayed=am_sayed, hamada=hamada, medhat=medhat, basant=basant, shawky=shawky, toto=toto, mona=mona, ramy=ramy,
             fathia=fathia, fawzy=fawzy, salma=salma, karim=karim, waleed=waleed, seller=seller, abla=abla)
    return P


# ------------------------------------------------------------------ goods: 120 x 120

def goods():
    g = {}
    g['gum'] = '<g transform="rotate(-14 60 60)"><rect x="20" y="42" width="80" height="36" rx="5" fill="#35A0D9"/><path d="M20 42 h14 v36 h-14 z M86 42 h14 v36 h-14 z" fill="#C9E9F7"/><circle cx="60" cy="60" r="11" fill="#FF7AA2"/></g>'
    g['lolly'] = '<path d="M60 62 L60 112" stroke="#F4EFE2" stroke-width="7" stroke-linecap="round"/><circle cx="60" cy="42" r="31" fill="#F0503C"/><path d="M60 42 m0 -20 a20 20 0 1 1 -20 20 a12 12 0 0 0 24 2 a6 6 0 0 0 -10 -4" fill="none" stroke="#FFD3C4" stroke-width="7" stroke-linecap="round"/>'
    g['chips'] = '<path d="M26 16 L94 16 L90 26 Q98 60 90 98 L94 108 L26 108 L30 98 Q22 60 30 26 Z" fill="#E8402F"/><path d="M26 16 L94 16 L90 26 L30 26 Z M30 98 L90 98 L94 108 L26 108 Z" fill="#B92A1D"/><ellipse cx="60" cy="52" rx="25" ry="15" fill="#FFD34D"/><g fill="#F0B63A" stroke="#C98B1B" stroke-width="2.500"><ellipse cx="50" cy="80" rx="13" ry="8" transform="rotate(-18 50 80)"/><ellipse cx="70" cy="82" rx="13" ry="8" transform="rotate(16 70 82)"/></g>'
    g['biscuit'] = '<rect x="14" y="36" width="92" height="50" rx="8" fill="#5A2E83"/><path d="M14 36 h12 v50 h-12 z M94 36 h12 v50 h-12 z" fill="#46236A"/><circle cx="60" cy="61" r="20" fill="#E8B269"/><circle cx="60" cy="61" r="20" fill="none" stroke="#C48A3F" stroke-width="4" stroke-dasharray="5 4"/><g fill="#A86D28"><circle cx="53" cy="55" r="2.600"/><circle cx="67" cy="55" r="2.600"/><circle cx="60" cy="67" r="2.600"/></g>'
    g['seeds'] = '<path d="M28 34 L92 34 L64 112 Q60 116 56 112 Z" fill="#E9DDBE"/><path d="M28 34 L92 34 L88 46 L32 46 Z" fill="#CDBD93"/><path d="M44 60 h32 M50 74 h20" stroke="#B9A877" stroke-width="3"/><g fill="#4B3A2C" stroke="#EFE6CF" stroke-width="1.800"><ellipse cx="42" cy="28" rx="5" ry="9" transform="rotate(-30 42 28)"/><ellipse cx="56" cy="22" rx="5" ry="9"/><ellipse cx="70" cy="25" rx="5" ry="9" transform="rotate(24 70 25)"/><ellipse cx="82" cy="31" rx="5" ry="8" transform="rotate(50 82 31)"/><ellipse cx="62" cy="32" rx="5" ry="8" transform="rotate(70 62 32)"/></g>'
    g['water'] = '<path d="M50 10 h20 v12 h-20 z" fill="#2E86C8"/><path d="M50 22 h20 q0 10 9 15 v66 q0 9 -9 9 h-20 q-9 0 -9 -9 v-66 q9 -5 9 -15 z" fill="#BFE4F6"/><path d="M41 56 h38 v28 h-38 z" fill="#2E86C8"/><path d="M50 70 q5 -7 10 0 t10 0" fill="none" stroke="#fff" stroke-width="4" stroke-linecap="round"/>'
    g['choco'] = '<g transform="rotate(-10 60 60)"><path d="M24 32 h72 v54 h-72 z" fill="#5B3218"/><g fill="#6F4022"><path d="M29 37 h19 v20 h-19 z M51 37 h19 v20 h-19 z M73 37 h18 v20 h-18 z"/></g><path d="M20 58 h80 v34 h-80 z" fill="#C8372D"/><path d="M20 58 h80 v7 h-80 z" fill="#F4CE74"/><path d="M34 78 h52" stroke="#F4CE74" stroke-width="6" stroke-linecap="round"/></g>'
    g['cola'] = '<rect x="36" y="16" width="48" height="90" rx="9" fill="#8C1D2A"/><path d="M36 26 h48 v-3 q0 -8 -9 -8 h-30 q-9 0 -9 8 z M36 98 h48 v2 q0 8 -9 8 h-30 q-9 0 -9 -8 z" fill="#C9CED3"/><circle cx="60" cy="62" r="17" fill="#F6EFE2"/><g fill="#8C1D2A"><circle cx="54" cy="64" r="4"/><circle cx="64" cy="57" r="5"/><circle cx="66" cy="69" r="3"/></g>'
    g['juice'] = '<path d="M34 34 L86 34 L86 108 L34 108 Z" fill="#F59A23"/><path d="M34 34 L46 20 L98 20 L86 34 Z" fill="#FFC36B"/><path d="M86 34 L98 20 L98 94 L86 108 Z" fill="#D67D0E"/><path d="M72 26 L80 4 L92 6" fill="none" stroke="#fff" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"/><circle cx="60" cy="68" r="17" fill="#FFE08A"/><path d="M60 51 v34 M43 68 h34 M48 56 l24 24 M72 56 l-24 24" stroke="#F59A23" stroke-width="3"/>'
    g['icecream'] = '<path d="M38 56 L82 56 L60 114 Z" fill="#E0A458"/><path d="M44 66 l24 24 M56 60 l16 17 M76 66 l-24 24 M64 60 l-16 17" stroke="#B87A32" stroke-width="3"/><circle cx="46" cy="42" r="19" fill="#FF9EBB"/><circle cx="74" cy="42" r="19" fill="#8A5530"/><circle cx="60" cy="26" r="19" fill="#FFF3D6"/><path d="M34 54 q26 14 52 0" stroke="#fff" stroke-opacity=".5" stroke-width="5" fill="none"/>'
    g['tissue'] = '<path d="M16 50 h88 v50 q0 6 -6 6 h-76 q-6 0 -6 -6 z" fill="#4DB6AC"/><path d="M16 50 l10 -10 h68 l10 10 z" fill="#7FD0C8"/><path d="M40 48 q6 -34 18 -34 q6 12 18 8 q8 16 4 26 z" fill="#fff"/><path d="M52 46 q2 -16 8 -22 M66 46 q4 -10 4 -18" stroke="#D8E6E6" stroke-width="3" fill="none"/><path d="M32 78 h56" stroke="#E6F6F4" stroke-width="7" stroke-linecap="round"/>'
    g['battery'] = '<g transform="rotate(-12 60 60)"><rect x="30" y="26" width="26" height="78" rx="5" fill="#2B2D33"/><path d="M30 26 h26 v24 h-26 z" fill="#D9A441"/><rect x="38" y="18" width="10" height="9" rx="2" fill="#C9CED3"/><rect x="64" y="26" width="26" height="78" rx="5" fill="#2B2D33"/><path d="M64 26 h26 v24 h-26 z" fill="#D9A441"/><rect x="72" y="18" width="10" height="9" rx="2" fill="#C9CED3"/><path d="M80 60 l-10 16 h8 l-3 14 l11 -18 h-8 z M46 60 l-10 16 h8 l-3 14 l11 -18 h-8 z" fill="#FFD34D"/></g>'
    g['notebook'] = '<rect x="26" y="18" width="62" height="86" rx="6" fill="#2F6FB5"/><path d="M26 18 h12 v86 h-12 z" fill="#1F4F86"/><rect x="48" y="32" width="32" height="22" rx="3" fill="#F6F3EA"/><path d="M53 40 h22 M53 47 h14" stroke="#8DA3BD" stroke-width="3"/><path d="M88 34 l14 -14 l8 8 l-14 14 l-10 2 z" fill="#F2B134" transform="translate(-6 44)"/><path d="M82 78 l-3 11 l11 -3 z" fill="#3B2417"/>'
    g['tea'] = '<rect x="22" y="30" width="76" height="76" rx="6" fill="#1F7A4D"/><path d="M22 30 h76 v16 h-76 z" fill="#155A38"/><path d="M42 66 h32 v18 q0 10 -10 10 h-12 q-10 0 -10 -10 z" fill="#F4E9CF"/><path d="M74 70 q12 0 8 12 q-3 5 -10 4" fill="none" stroke="#F4E9CF" stroke-width="5"/><path d="M50 60 q-4 -5 0 -9 M62 60 q-4 -5 0 -9" stroke="#F4E9CF" stroke-width="3.500" fill="none" stroke-linecap="round"/>'
    g['sugar'] = '<path d="M28 30 Q60 18 92 30 L96 102 Q60 114 24 102 Z" fill="#F7F7F4"/><path d="M28 30 Q60 40 92 30 Q60 18 28 30 Z" fill="#DADDD8"/><path d="M26 58 L94 58 L95 86 L25 86 Z" fill="#2E86C8"/><g fill="#fff"><path d="M42 64 h14 v14 h-14 z M60 66 h12 v12 h-12 z M75 64 h10 v10 h-10 z"/></g>'
    g['soap'] = '<rect x="18" y="44" width="84" height="48" rx="16" fill="#7CC36A"/><rect x="26" y="51" width="68" height="34" rx="12" fill="#A4DB93"/><path d="M42 68 h36" stroke="#5A9E49" stroke-width="6" stroke-linecap="round"/><g fill="#fff" fill-opacity=".85" stroke="#CFE9F5" stroke-width="2"><circle cx="34" cy="32" r="10"/><circle cx="56" cy="22" r="7"/><circle cx="88" cy="30" r="12"/></g>'
    g['card'] = '<g transform="rotate(-9 60 60)"><rect x="14" y="32" width="92" height="58" rx="8" fill="#7B3FA0"/><path d="M14 44 h92 v11 h-92 z" fill="#5C2B7C"/><rect x="24" y="64" width="50" height="14" rx="3" fill="#C9CED3"/><path d="M26 71 h46" stroke="#9AA0A8" stroke-width="7" stroke-dasharray="5 3"/><path d="M86 84 v-9 M93 84 v-14 M100 84 v-20" stroke="#FFD34D" stroke-width="5" stroke-linecap="round" transform="translate(-4 0)"/></g>'
    return g


# ------------------------------------------------------------------ street: 1080 x 620, seen from inside the kiosk

def street():
    def building(x, w, top, c, floors, cols, shutters):
        o = f'<rect x="{x}" y="{top}" width="{w}" height="{620-top}" fill="{c}"/><rect x="{x-8}" y="{top-14}" width="{w+16}" height="18" fill="{shade(c,-.14)}"/>'
        cw = w / cols
        for f in range(floors):
            for k in range(cols):
                wx, wy = x + cw * k + cw / 2 - 27, top + 34 + f * 128
                if (f + k) % 3 == 1:
                    o += f'<rect x="{wx-10}" y="{wy}" width="74" height="78" fill="{shade(c,-.4)}"/><path d="M{wx-10} {wy} h20 v78 h-20 z M{wx+44} {wy} h20 v78 h-20 z" fill="{shutters}"/>'
                    o += f'<path d="M{wx-24} {wy+76} h102 v8 h-102 z" fill="{shade(c,-.3)}"/>' + ''.join(f'<path d="M{wx-20+i*12} {wy+50} v28" stroke="{shade(c,-.45)}" stroke-width="4"/>' for i in range(9)) + f'<path d="M{wx-24} {wy+48} h102" stroke="{shade(c,-.45)}" stroke-width="6"/>'
                else:
                    o += f'<rect x="{wx}" y="{wy}" width="54" height="68" rx="4" fill="{shade(c,-.35)}"/><path d="M{wx+27} {wy} v68 M{wx} {wy+30} h54" stroke="{shade(c,.35)}" stroke-width="5"/><rect x="{wx-5}" y="{wy+66}" width="64" height="8" fill="{shade(c,-.2)}"/>'
        return o
    b = '<defs><linearGradient id="s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#8FD0EA"/><stop offset="1" stop-color="#FCE8C4"/></linearGradient></defs><rect width="1080" height="620" fill="url(#s)"/>'
    b += '<g fill="#fff" fill-opacity=".75"><ellipse cx="430" cy="76" rx="70" ry="20"/><ellipse cx="478" cy="60" rx="44" ry="20"/><ellipse cx="840" cy="42" rx="60" ry="16"/></g>'
    b += building(-20, 300, 90, '#D9A67A', 4, 2, '#3F7F6E') + building(690, 420, 60, '#C98B6B', 4, 3, '#2F6FB5') + building(285, 220, 210, '#E5C494', 3, 2, '#8C3B2E') + building(505, 185, 160, '#B9785A', 3, 1, '#3F7F6E')
    b += '<path d="M282 170 Q480 230 690 150" fill="none" stroke="#5B4A3C" stroke-width="4"/>'
    for x, y, c in ((340, 186, '#E5452F'), (404, 198, '#fff'), (470, 203, '#F2B134'), (540, 198, '#2E86C8'), (606, 182, '#fff')):
        b += f'<path d="M{x} {y} h42 l3 52 h-48 z" fill="{c}"/><path d="M{x+8} {y-6} v12 M{x+34} {y-6} v12" stroke="#5B4A3C" stroke-width="4"/>'
    b += '<path d="M0 548 H1080 V620 H0 Z" fill="#8E8377"/><path d="M0 548 H1080 V560 H0 Z" fill="#B9AC9B"/>'
    b += '<g transform="translate(820 470)"><path d="M0 60 q0 -44 36 -48 l84 -4 q30 0 44 40 q22 2 22 30 h-186 z" fill="#2BB6A3"/><path d="M40 20 h34 v24 h-46 q2 -18 12 -24 z M82 18 h34 q18 2 26 26 h-60 z" fill="#D6F2EE"/><circle cx="44" cy="80" r="19" fill="#2B2D33"/><circle cx="146" cy="80" r="19" fill="#2B2D33"/><circle cx="44" cy="80" r="8" fill="#C9CED3"/><circle cx="146" cy="80" r="8" fill="#C9CED3"/></g>'
    b += '<g transform="translate(70 452)"><path d="M10 96 L18 40 H62 L70 96 Z" fill="#B5583A"/><path d="M10 40 h60 v12 h-60 z" fill="#8F4028"/><g fill="#3E8E4E"><ellipse cx="40" cy="18" rx="34" ry="26"/><ellipse cx="14" cy="28" rx="20" ry="16"/><ellipse cx="66" cy="28" rx="20" ry="16"/></g></g>'
    return b


def main():
    for f in OUT.glob('*.png'):
        f.unlink()
    for name, draw in people().items():
        for mood in ('ok', 'happy', 'angry'):
            render(f'{name}_{mood}', 400, 440, draw(mood), 1.05)
    for name, body in goods().items():
        render(f'g_{name}', 120, 120, body, 1.6)
    render('street', 1080, 620, street(), 1)
    print(len(list(OUT.glob('*.png'))), 'pictures', sum(f.stat().st_size for f in OUT.glob('*.png')) // 1024, 'KB')


if __name__ == '__main__':
    main()
