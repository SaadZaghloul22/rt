#!/usr/bin/env python3
"""App icon: a briefcase with a check coin on deep navy.

Writes the launcher icons (legacy + adaptive foreground), the splash mark and the
512 px Play Store icon. Needs playwright (Chromium). Run from the repo root.
"""
import os

from playwright.sync_api import sync_playwright

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, 'android', 'app', 'src', 'main', 'res')

DEFS = '''<defs>
 <radialGradient id="bg" cx=".5" cy=".3" r=".85"><stop offset="0" stop-color="#1D5C8A"/><stop offset="1" stop-color="#0B2740"/></radialGradient>
 <linearGradient id="bag" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFFFFF"/><stop offset="1" stop-color="#DCE6EE"/></linearGradient>
 <linearGradient id="coin" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#3FD3B5"/><stop offset="1" stop-color="#0E8F78"/></linearGradient>
</defs>'''

def mark(cy=256, s=1.0):
    """Briefcase with a teal coin (end-of-service award)."""
    def X(x): return f'{256 + x * s:.1f}'
    def Y(y): return f'{cy + y * s:.1f}'
    handle = (f'<path d="M{X(-46)},{Y(-70)} v-22 a18,18 0 0 1 18,-18 h56 a18,18 0 0 1 18,18 v22" '
              f'fill="none" stroke="#FFFFFF" stroke-width="{16 * s:.1f}" stroke-linejoin="round"/>')
    bag = f'<rect x="{X(-130)}" y="{Y(-72)}" width="{260 * s:.1f}" height="{176 * s:.1f}" rx="{30 * s:.1f}" fill="url(#bag)"/>'
    band = f'<rect x="{X(-130)}" y="{Y(-10)}" width="{260 * s:.1f}" height="{14 * s:.1f}" fill="#B8C8D6"/>'
    coin = (f'<circle cx="{X(86)}" cy="{Y(80)}" r="{62 * s:.1f}" fill="url(#coin)" stroke="#0B2740" stroke-width="{10 * s:.1f}"/>'
            f'<path d="M{X(60)},{Y(80)} l{18 * s:.1f},{18 * s:.1f} l{34 * s:.1f},{-36 * s:.1f}" fill="none" stroke="#FFFFFF" '
            f'stroke-width="{14 * s:.1f}" stroke-linecap="round" stroke-linejoin="round"/>')
    return handle + bag + band + coin

def full(rounded=True):
    r = 112 if rounded else 0
    return DEFS + f'<rect width="512" height="512" rx="{r}" fill="url(#bg)"/>' + mark(236, 1.05)


def foreground():
    # adaptive icon: 108dp canvas, masked to ~66dp in the middle
    return DEFS + mark(236, .78)


def render(page, svg, size, path, transparent=True):
    page.set_viewport_size({'width': size, 'height': size})
    page.set_content(f'<html><body style="margin:0;background:transparent"><svg xmlns="http://www.w3.org/2000/svg" '
                     f'width="{size}" height="{size}" viewBox="0 0 512 512">{svg}</svg></body></html>')
    os.makedirs(os.path.dirname(path), exist_ok=True)
    page.screenshot(path=path, omit_background=transparent)


with sync_playwright() as p:
    browser = p.chromium.launch()
    page = browser.new_page()
    for name, px in {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}.items():
        render(page, full(), px, f'{RES}/mipmap-{name}/ic_launcher.png')
    for name, px in {'mdpi': 108, 'hdpi': 162, 'xhdpi': 216, 'xxhdpi': 324, 'xxxhdpi': 432}.items():
        render(page, foreground(), px, f'{RES}/mipmap-{name}/ic_launcher_foreground.png')
    render(page, full(rounded=False), 512, os.path.join(ROOT, 'store', 'listing', 'icon-512.png'), transparent=False)
    render(page, full(), 1024, os.path.join(ROOT, 'store', 'icon-preview.png'))
    browser.close()
os.makedirs(f'{RES}/mipmap-anydpi-v26', exist_ok=True)
open(f'{RES}/mipmap-anydpi-v26/ic_launcher.xml', 'w').write('''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
    <monochrome android:drawable="@mipmap/ic_launcher_foreground"/>
</adaptive-icon>
''')
print('ok')
