#!/usr/bin/env python3
"""App icon: white briefcase with a coral AI sparkle on deep indigo.

Writes the launcher icons (legacy + adaptive foreground), the splash mark and the
512 px Play Store icon. Needs playwright (Chromium). Run from the repo root.
"""
import os

from playwright.sync_api import sync_playwright

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, 'android', 'app', 'src', 'main', 'res')

DEFS = '''<defs>
 <radialGradient id="bg" cx=".35" cy=".25" r=".95"><stop offset="0" stop-color="#5644E0"/><stop offset="1" stop-color="#1E1766"/></radialGradient>
 <linearGradient id="sp" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#FFB08A"/><stop offset="1" stop-color="#FF6A30"/></linearGradient>
</defs>'''


def star(cx, cy, r):
    k = r * .28
    return (f'<path d="M{cx},{cy - r} Q{cx + k},{cy - k} {cx + r},{cy} Q{cx + k},{cy + k} {cx},{cy + r} '
            f'Q{cx - k},{cy + k} {cx - r},{cy} Q{cx - k},{cy - k} {cx},{cy - r}Z" fill="url(#sp)"/>')


def mark(cy=256, s=1.0):
    """White briefcase with a coral AI sparkle."""
    def X(x): return 256 + x * s
    def Y(y): return cy + y * s
    w, h = 250 * s, 170 * s
    x0, y0 = X(-125) - 14 * s, Y(-50)
    out = (f'<path d="M{X(-52) - 14 * s:.1f},{y0:.1f} v{-28 * s:.1f} a{20 * s:.1f},{20 * s:.1f} 0 0 1 {20 * s:.1f},{-20 * s:.1f} '
           f'h{64 * s:.1f} a{20 * s:.1f},{20 * s:.1f} 0 0 1 {20 * s:.1f},{20 * s:.1f} v{28 * s:.1f}" fill="none" stroke="#FFFFFF" '
           f'stroke-width="{18 * s:.1f}" stroke-linejoin="round"/>')
    out += f'<rect x="{x0:.1f}" y="{y0:.1f}" width="{w:.1f}" height="{h:.1f}" rx="{30 * s:.1f}" fill="#FFFFFF"/>'
    out += f'<rect x="{x0:.1f}" y="{Y(10):.1f}" width="{w:.1f}" height="{12 * s:.1f}" fill="#D9D4FF"/>'
    out += f'<rect x="{X(-14) - 14 * s:.1f}" y="{Y(-2):.1f}" width="{28 * s:.1f}" height="{36 * s:.1f}" rx="{8 * s:.1f}" fill="#2E2391"/>'
    out += star(X(118), Y(-112), 62 * s)
    out += star(X(160), Y(-30), 26 * s)
    return out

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
