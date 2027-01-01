#!/usr/bin/env python3
"""Store pictures: the real screens (from test_shots) with one line above each, and the banner. Usage: make_store.py <screens dir>"""
import base64, os, sys
from playwright.sync_api import sync_playwright

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC, OUT = sys.argv[1], os.path.join(ROOT, 'store', 'listing')
b64 = lambda p: base64.b64encode(open(p, 'rb').read()).decode()
FONT = ''.join(f"@font-face{{font-family:Plex;font-weight:{w};src:url(data:font/ttf;base64,{b64(f'{ROOT}/assets/fonts/IBMPlexSansArabic-{n}.ttf')})}}" for n, w in (('SemiBold', 600), ('Bold', 700)))
FONT += f"@font-face{{font-family:Q;src:url(data:font/ttf;base64,{b64(ROOT + '/assets/fonts/AmiriQuran-Regular.ttf')})}}"
CAP = {
    'ar': [('3_listening', 'سمّع من حفظك،<br>وكل كلمة تظهر وأنت تقولها', '#0F5C63'), ('4_result', 'اعرف ما نسيت<br>وما بدّلت', '#8E2B27'), ('3c_sura', 'أظهر السورة كاملة<br>أو أخفها بضغطة', '#1C5B45'),
           ('dark_3_listening', 'بدون إنترنت:<br>صوتك لا يخرج من هاتفك', '#101B1A'), ('3e_moved', 'من سورة إلى سورة<br>بدون الرجوع للقائمة', '#23486F'), ('6_review', 'راجع كل يوم<br>ما عليك فقط', '#1C5B45'),
           ('7_slips', 'كلماتك الصعبة<br>في مكان واحد', '#7A4E00'), ('1_home', 'المصحف كاملًا:<br>سور وأجزاء', '#23486F')],
    'en': [('3_listening', 'Recite from memory.<br>Words appear as you say them', '#0F5C63'), ('4_result', 'See what you missed<br>and what you changed', '#8E2B27'), ('3c_sura', 'Show the whole surah<br>or hide it with a tap', '#1C5B45'),
           ('dark_3_listening', 'Offline: your voice<br>never leaves your phone', '#101B1A'), ('3e_moved', 'From surah to surah<br>without the list', '#23486F'), ('6_review', 'Review only<br>what is due today', '#1C5B45'),
           ('7_slips', 'Your hard words<br>in one place', '#7A4E00'), ('1_home', 'The whole Quran,<br>by surah or juz', '#23486F')],
}

def phone(lang, shot):
    p = f'{SRC}/{lang}_{shot}.png'
    if not os.path.exists(p):
        p = f'{SRC}/ar_{shot}.png'
    return b64(p)


with sync_playwright() as p:
    b = p.chromium.launch()
    g = b.new_page(viewport={'width': 1080, 'height': 1920})
    for lang, items in CAP.items():
        for i, (shot, text, color) in enumerate(items, 1):
            g.set_content(f'''<style>{FONT}*{{margin:0;box-sizing:border-box}}body{{width:1080px;height:1920px;background:{color};font-family:Plex;overflow:hidden;color:#fff;text-align:center}}
h1{{font-weight:700;font-size:{76 if lang == 'ar' else 66}px;line-height:1.35;height:330px;display:flex;align-items:center;justify-content:center;padding-top:36px}}
.f{{width:826px;margin:0 auto;border-radius:74px;padding:16px;background:#0b1211;box-shadow:0 30px 80px #0006}}.f img{{display:block;width:100%;border-radius:58px}}</style>
<body dir="{'rtl' if lang == 'ar' else 'ltr'}"><h1><span>{text}</span></h1><div class="f"><img src="data:image/png;base64,{phone(lang, shot)}"></div></body>''')
            g.wait_for_timeout(250)
            g.screenshot(path=f'{OUT}/{lang}_{i}.png')
    g.set_viewport_size({'width': 1024, 'height': 500})
    icon = b64(OUT + '/icon-512.png')
    for lang, name, line in (('ar', 'راجع حفظك', 'سمّع القرآن بدون إنترنت، واعرف ما نسيت'), ('en', 'Quran Recall', 'Recite offline and see what you missed')):
        words = 'ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَٰلَمِينَ'.split()
        spans = ''.join(f'<span>{w}</span>' for w in words) + ''.join(f'<i style="width:{w}px"></i>' for w in (150, 118, 96, 140, 104, 160, 84))
        g.set_content(f'''<style>{FONT}*{{margin:0;box-sizing:border-box}}body{{width:1024px;height:500px;background:linear-gradient(#15737B,#0A454B);font-family:Plex;color:#fff;overflow:hidden;padding:58px 64px;display:flex;flex-direction:column;justify-content:space-between}}
h1{{font-size:78px;font-weight:700;line-height:1.2}}p{{font-size:34px;font-weight:600;color:#D3E8E8}}.r{{display:flex;gap:28px;align-items:center}}.r img{{width:124px;border-radius:28px}}
.v{{direction:rtl;font-family:Q;font-size:62px;line-height:1.75;display:flex;flex-wrap:wrap;gap:0 22px;align-items:center;height:216px;overflow:hidden}}.v i{{height:32px;border-radius:10px;background:#ffffff38}}</style>
<body dir="{'rtl' if lang == 'ar' else 'ltr'}"><div class="r"><div style="flex:1"><h1>{name}</h1><p>{line}</p></div></div><div class="v">{spans}</div></body>''')
        g.wait_for_timeout(250)
        g.screenshot(path=f'{OUT}/{lang}_feature.png')
    b.close()
