#!/usr/bin/env python3
"""Draws the dashboard symbols (white on transparent, tinted by the app) into assets/symbols/."""
import pathlib
import subprocess

OUT = pathlib.Path(__file__).resolve().parent.parent / 'assets/symbols'
ARCS = '<path d="M10.500 11.500 a18.500 18.500 0 0 0 0 25 M37.500 11.500 a18.500 18.500 0 0 1 0 25"/>'
RING = '<circle cx="24" cy="24" r="11.500"/>'
BANG = '<path d="M24 17 v8.500"/><circle cx="24" cy="30.500" r="2" fill="#fff" stroke="none"/>'
LAMP = 'M25 10 h3 c8.500 3 12.500 8 12.500 14 s-4 11 -12.500 14 h-3 c2.800 -8 2.800 -20 0 -28 z'
CAR = 'M13 21 l3.500 -9 h15 l3.500 9 v8 h-22 z M16.500 29 v3 M31.500 29 v3 M13.500 21 h21'


def text(t, size, y=28.5, x=24):
    return f'<text x="{x}" y="{y}" font-family="Cairo" font-weight="800" font-size="{size}" text-anchor="middle" fill="#fff" stroke="none">{t}</text>'


S = {
    'oil': '<path d="M5 21.500 h6 l4 -3 h13 l4 4 l11 -4 l-11 13 H14 v-7 z M21.500 18 v-4 M17 14 h9"/><path d="M41.500 27.500 c1.800 2.800 2.600 3.900 2.600 5.200 a2.600 2.600 0 0 1 -5.200 0 c0 -1.300 .8 -2.400 2.600 -5.200 z" fill="#fff" stroke-width="1"/>',
    'temp': '<path d="M24 7 v18 M24 9 h6 M24 14.500 h6 M24 20 h6"/><circle cx="24" cy="28.500" r="4" fill="#fff"/><path d="M5 40 q4.750 -4.500 9.500 0 t9.500 0 t9.500 0 t9.500 0 M5 32.500 q4 -4 8.500 -.5 M34 32 q4.500 -3.500 9 .5"/>',
    'battery': '<rect x="5" y="15" width="38" height="23" rx="2"/><path d="M10 15 v-4 h7 v4 M31 15 v-4 h7 v4 M11 26.500 h8 M29 26.500 h8 M33 22.500 v8"/>',
    'brake': RING + BANG + ARCS,
    'handbrake': RING + ARCS + '<path d="M21 30.500 v-13 h4.200 a3.700 3.700 0 0 1 0 7.400 h-4.200"/>',
    'brake_pad': RING + '<path d="M10.500 11.500 a18.500 18.500 0 0 0 0 25 M37.500 11.500 a18.500 18.500 0 0 1 0 25" stroke-dasharray="4 4.500"/>',
    'seatbelt': '<circle cx="23" cy="10.500" r="4.500" fill="#fff"/><path d="M13 40 V27 a10 8 0 0 1 20 0 V40 M13 38 L34 19"/><circle cx="17.500" cy="33.500" r="2.200" fill="#fff"/>',
    'airbag': '<circle cx="16" cy="10" r="4" fill="#fff"/><path d="M13 18 l2.500 15 h12 l5 8 M15 24 l7 3"/><circle cx="31" cy="21" r="7.500"/>',
    'door': '<rect x="16.500" y="6" width="15" height="36" rx="6"/><path d="M16.500 20 L6 27 M31.500 20 L42 27 M19 15.500 h10 M19 34 h10"/>',
    'steering': '<circle cx="19" cy="24" r="13.500"/><circle cx="19" cy="24" r="3.200"/><path d="M5.800 21.500 l10 1.500 M32.200 21.500 l-10 1.500 M19 27.200 v10 M41 13 v14"/><circle cx="41" cy="33.500" r="2" fill="#fff" stroke="none"/>',
    'engine': '<path d="M12 22 h3 l4 -4 h12.500 l5 5 h3 v-4 h4 v16 h-4 v-4 h-3 l-5 5 H20 l-5 -5 h-3 z M7 20.500 v12 M7 26.500 h5 M20 12 h9.500 M24.700 12 v6"/>',
    'abs': RING + ARCS + text('ABS', 9.5, 27.4),
    'esp': f'<path d="{CAR} M15.500 36 c-4 2.500 4 4 0 7 M32.500 36 c-4 2.500 4 4 0 7"/>',
    'esp_off': f'<g transform="translate(0 -4)"><path d="{CAR} M15.500 34 c-3 2 3 3 0 5 M32.500 34 c-3 2 3 3 0 5"/></g>' + text('OFF', 11, 45),
    'tpms': '<path d="M13 38 C5 29 7 15 14.500 8.500 M35 38 C43 29 41 15 33.500 8.500 M12 38 h24 M16 38 v3.500 M21.300 38 v3.500 M26.600 38 v3.500 M32 38 v3.500 M24 13 v12"/><circle cx="24" cy="31" r="2" fill="#fff" stroke="none"/>',
    'fuel': '<path d="M10 40 V10 a2.500 2.500 0 0 1 2.500 -2.500 h13 a2.500 2.500 0 0 1 2.500 2.500 v30 M6.500 40.500 h25 M14 12.500 h10 v8 h-10 z M28 23 h3 a2 2 0 0 1 2 2 v8 a3 3 0 0 0 6 0 V18 l-6 -6"/>',
    'glow': '<path d="M3 29 h6.500 C13 29 12.500 14 18 14 s4.500 18 .500 18 s-3.500 -18 5.500 -18 s4.500 18 .500 18 s-3.500 -18 5 -18 C35 14 35 29 38.500 29 H45"/>',
    'dpf': '<path d="M3 24 h8 M37 24 h8"/><rect x="11" y="14.500" width="26" height="19" rx="3"/><g fill="#fff" stroke="none"><circle cx="18" cy="20.500" r="1.900"/><circle cx="24.500" cy="20.500" r="1.900"/><circle cx="31" cy="20.500" r="1.900"/><circle cx="21" cy="27.500" r="1.900"/><circle cx="27.500" cy="27.500" r="1.900"/></g>',
    'washer': '<path d="M5 21 Q24 9 43 21 L36.500 40 Q24 34.500 11.500 40 z M24 33 V25 M24 24 c-1 -5 -5 -6 -9 -4 M24 24 c1 -5 5 -6 9 -4" /><path d="M24 7 v-1"/>',
    'bulb': '<path d="M19 31 c0 -4 -5 -5.500 -5 -12 a10 10 0 0 1 20 0 c0 6.500 -5 8 -5 12 z M20 36 h8 M21.500 40.500 h5 M24 13.500 v7"/><circle cx="24" cy="25" r="1.800" fill="#fff" stroke="none"/><path d="M7 19 h-3 M44 19 h-3 M11 7.500 l-2 -2 M37 7.500 l2 -2"/>',
    'service': '<path d="M32.500 7.500 a9.500 9.500 0 0 0 -11.500 12.500 L7.500 33.500 a4.600 4.600 0 0 0 6.500 6.500 L27.500 26.500 a9.500 9.500 0 0 0 12.500 -11.500 l-6 5.500 l-5.500 -1.500 l-1.500 -5.500 z"/>',
    'frost': '<path d="M24 5 v38 M7.500 14.500 l33 19 M7.500 33.500 l33 -19 M19 8.500 l5 5 l5 -5 M19 39.500 l5 -5 l5 5 M8.500 20.500 l6.600 -1.700 l-1.700 -6.600 M39.500 27.500 l-6.600 1.700 l1.700 6.600 M8.500 27.500 l6.600 1.700 l-1.700 6.600 M39.500 20.500 l-6.600 -1.700 l1.700 -6.600"/>',
    'gearbox': '<circle cx="24" cy="24" r="12.500"/><circle cx="24" cy="24" r="16.500" stroke-width="5" stroke-dasharray="6.480 6.480"/>' + BANG,
    'immobilizer': '<path d="M4 33 v-8 l7 -2.500 l6 -8.500 h13 l7 8.500 l7 2.500 v8 z"/><circle cx="18" cy="27" r="3"/><path d="M21 27 h10 v3.500 M27 27 v3"/>',
    'low_beam': f'<path d="{LAMP} M19 12.500 L6 16.500 M20 20 L7 24 M20 27.500 L7 31.500 M19 35 L6 39"/>',
    'high_beam': f'<path d="{LAMP} M19 12.500 H6 M20 20 H7 M20 27.500 H7 M19 35 H6"/>',
    'fog_front': f'<path d="{LAMP} M20 13 L4 18 M20.500 22 L4 27 M20 31 L4 36 M12 8 q4 4 0 8 t0 8 t0 8 t0 8"/>',
    'fog_rear': f'<g transform="matrix(-1 0 0 1 48 0)"><path d="{LAMP} M20 14 H4 M20.500 24 H4 M20 34 H4 M12 8 q4 4 0 8 t0 8 t0 8 t0 8"/></g>',
    'position': '<path d="M20 15 c-6 1.500 -9 5 -9 9 s3 7.500 9 9 z M28 15 c6 1.500 9 5 9 9 s-3 7.500 -9 9 z M7.500 16 l-4 -2 M6.500 24 h-4.500 M7.500 32 l-4 2 M40.500 16 l4 -2 M41.500 24 h4.500 M40.500 32 l4 2"/>',
    'turn_left': '<path d="M5 24 L22 9 v8.500 h21 v13 H22 V39 z" fill="#fff"/>',
    'turn_right': '<path d="M43 24 L26 9 v8.500 H5 v13 h21 V39 z" fill="#fff"/>',
    'hazard': '<path d="M24 6 L44 40 H4 z M24 18.500 L33.500 34.500 H14.500 z"/>',
    'cruise': '<path d="M10.500 37 a18 18 0 1 1 27 0 M24 26 l8 -9 M24 11 v3 M12 20 l2.500 1.500 M36 20 l-1 .6"/><circle cx="24" cy="27" r="2.500" fill="#fff"/>',
    'eco': '<path d="M9 34 C5 18 18 8 40 9 C42 30 28 41 14 36 M7 42 C12 31 20 23 30 18"/>',
}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob('*.png'):
        old.unlink()
    for name, body in S.items():
        svg = ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48"><g fill="none" stroke="#fff" stroke-width="2.700" '
               f'stroke-linecap="round" stroke-linejoin="round">{body}</g></svg>')
        subprocess.run(['rsvg-convert', '-w', '192', '-h', '192', '-o', str(OUT / f'{name}.png')], input=svg.encode(), check=True)
    print(len(S), 'symbols')


if __name__ == '__main__':
    main()
