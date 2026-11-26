#!/usr/bin/env python3
"""App icon: two coins with exchange arrows on money green.

Writes the launcher icons (legacy + adaptive foreground), the splash mark and the
512 px Play Store icon. Needs playwright (Chromium). Run from the repo root.
"""
import os

from playwright.sync_api import sync_playwright

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, 'android', 'app', 'src', 'main', 'res')

DEFS = '''<defs>
 <radialGradient id="bg" cx=".5" cy=".3" r=".85"><stop offset="0" stop-color="#16805A"/><stop offset="1" stop-color="#083A2A"/></radialGradient>
 <linearGradient id="c1" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#FFE08A"/><stop offset="1" stop-color="#E0A526"/></linearGradient>
 <linearGradient id="c2" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#FFFFFF"/><stop offset="1" stop-color="#D5E9E0"/></linearGradient>
</defs>'''

def mark(cy=256, s=1.0):
    """Two coins with exchange arrows."""
    def X(x): return f'{256 + x * s:.1f}'
    def Y(y): return f'{cy + y * s:.1f}'
    r = 78 * s
    c1 = f'<circle cx="{X(-62)}" cy="{Y(-50)}" r="{r:.1f}" fill="url(#c1)"/>'
    c2 = f'<circle cx="{X(62)}" cy="{Y(58)}" r="{r:.1f}" fill="url(#c2)" stroke="#083A2A" stroke-width="{10 * s:.1f}"/>'
    t1 = f'<text x="{X(-62)}" y="{Y(-50 + 26)}" font-family="Arial Black,Arial" font-weight="900" font-size="{76 * s:.1f}" text-anchor="middle" fill="#7A5200">$</text>'
    t2 = f'<text x="{X(62)}" y="{Y(58 + 24)}" font-family="Arial Black,Arial" font-weight="900" font-size="{70 * s:.1f}" text-anchor="middle" fill="#0E5A43">€</text>'
    w = 14 * s
    a1 = (f'<path d="M{X(40)},{Y(-118)} a{110 * s:.1f},{110 * s:.1f} 0 0 1 {96 * s:.1f},{84 * s:.1f}" fill="none" stroke="#FFFFFF" stroke-width="{w:.1f}" stroke-linecap="round"/>'
          f'<path d="M{X(116)},{Y(-48)} l{20 * s:.1f},{18 * s:.1f} l{14 * s:.1f},{-26 * s:.1f}" fill="none" stroke="#FFFFFF" stroke-width="{w:.1f}" stroke-linecap="round" stroke-linejoin="round"/>')
    a2 = (f'<path d="M{X(-40)},{Y(126)} a{110 * s:.1f},{110 * s:.1f} 0 0 1 {-96 * s:.1f},{-84 * s:.1f}" fill="none" stroke="#FFFFFF" stroke-width="{w:.1f}" stroke-linecap="round"/>'
          f'<path d="M{X(-116)},{Y(56)} l{-20 * s:.1f},{-18 * s:.1f} l{-14 * s:.1f},{26 * s:.1f}" fill="none" stroke="#FFFFFF" stroke-width="{w:.1f}" stroke-linecap="round" stroke-linejoin="round"/>')
    return c1 + t1 + c2 + t2 + a1 + a2

def full(rounded=True):
    r = 112 if rounded else 0
    return DEFS + f'<rect width="512" height="512" rx="{r}" fill="url(#bg)"/>' + mark(256, 1.0)


def foreground():
    # adaptive icon: 108dp canvas, masked to ~66dp in the middle
    return DEFS + mark(256, .74)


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
