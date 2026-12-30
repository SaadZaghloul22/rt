#!/usr/bin/env python3
"""App icon: an open mushaf whose lines rise like a voice. Writes the launcher icons and the 512 px Play icon."""
import os
from playwright.sync_api import sync_playwright

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, 'android', 'app', 'src', 'main', 'res')
DEFS = '''<defs><linearGradient id="bg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#15737B"/><stop offset="1" stop-color="#0A454B"/></linearGradient></defs>'''


def mark(s=1.0):
    bars = [(-124, 58), (-74, 118), (-24, 176), (26, 226), (76, 150), (126, 82)]
    out = f'<g transform="translate(256 256) scale({s})">'
    for i, (x, h) in enumerate(bars):
        out += f'<rect x="{x - 17}" y="{62 - h}" width="34" height="{h}" rx="17" fill="{"#F6C667" if i == 3 else "#FFFFFF"}"/>'
    # the open book under the voice
    out += ('<path d="M0 118 C-44 84 -108 76 -168 88 L-168 146 C-108 134 -44 142 0 176 C44 142 108 134 168 146 L168 88 C108 76 44 84 0 118 Z" fill="#FFFFFF"/>'
            '<path d="M0 120 L0 172" stroke="#0E555C" stroke-width="9" stroke-linecap="round"/>')
    return out + '</g>'


def full(rounded=True):
    return DEFS + f'<rect width="512" height="512" rx="{112 if rounded else 0}" fill="url(#bg)"/>' + mark(1.06)


def render(page, svg, size, path, transparent=True):
    page.set_viewport_size({'width': size, 'height': size})
    page.set_content(f'<html><body style="margin:0;background:transparent"><svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 512 512">{svg}</svg></body></html>')
    os.makedirs(os.path.dirname(path), exist_ok=True)
    page.screenshot(path=path, omit_background=transparent)


with sync_playwright() as p:
    b = p.chromium.launch()
    page = b.new_page()
    for name, px in {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}.items():
        render(page, full(), px, f'{RES}/mipmap-{name}/ic_launcher.png')
    for name, px in {'mdpi': 108, 'hdpi': 162, 'xhdpi': 216, 'xxhdpi': 324, 'xxxhdpi': 432}.items():
        render(page, mark(.72), px, f'{RES}/mipmap-{name}/ic_launcher_foreground.png')
    render(page, full(rounded=False), 512, os.path.join(ROOT, 'store', 'listing', 'icon-512.png'), transparent=False)
    b.close()
