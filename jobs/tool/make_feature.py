#!/usr/bin/env python3
"""Play feature graphic (1024x500). Needs playwright. Run from the app folder."""
import base64, os
from playwright.sync_api import sync_playwright
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
icon = base64.b64encode(open(os.path.join(ROOT, 'store', 'icon-preview.png'), 'rb').read()).decode()
shot = base64.b64encode(open(os.path.join(ROOT, 'store', 'listing', 'screenshots', 'ar', 'ar_04_match.png'), 'rb').read()).decode()
font = base64.b64encode(open(os.path.join(ROOT, 'assets', 'fonts', 'Cairo_800ExtraBold.ttf'), 'rb').read()).decode()
font2 = base64.b64encode(open(os.path.join(ROOT, 'assets', 'fonts', 'Cairo_600SemiBold.ttf'), 'rb').read()).decode()
html = f'''<html><head><style>
@font-face{{font-family:C;src:url(data:font/ttf;base64,{font});font-weight:800}}
@font-face{{font-family:C;src:url(data:font/ttf;base64,{font2});font-weight:600}}
body{{margin:0;width:1024px;height:500px;overflow:hidden;font-family:C;direction:rtl;
background:radial-gradient(circle at 75% 20%,#5644E0,#1E1766 70%)}}
.t{{position:absolute;right:70px;top:110px;color:#fff;width:520px}}
h1{{font-size:62px;margin:0;font-weight:800;line-height:1.2}}
h1 span{{color:#FF8A55}}
p{{font-size:29px;margin:14px 0 0;color:#DAD6FF;font-weight:600;line-height:1.5}}
.ic{{position:absolute;right:70px;top:30px;width:70px;height:70px;border-radius:18px}}
.ph{{position:absolute;left:90px;top:40px;width:250px;border-radius:26px;border:7px solid #0D0B1E;box-shadow:0 20px 50px rgba(0,0,0,.45);transform:rotate(-5deg)}}
</style></head><body>
<img class="ic" src="data:image/png;base64,{icon}">
<div class="t"><h1>وظيفتي <span>AI</span></h1><p>سيرة ذاتية احترافية بالذكاء الاصطناعي<br>وبحث أذكى عن وظائف الخليج</p></div>
<img class="ph" src="data:image/png;base64,{shot}">
</body></html>'''
with sync_playwright() as p:
    b = p.chromium.launch(); pg = b.new_page(viewport={'width': 1024, 'height': 500})
    pg.set_content(html); pg.wait_for_timeout(300)
    pg.screenshot(path=os.path.join(ROOT, 'store', 'listing', 'feature-graphic.png')); b.close()
print('ok')
