#!/usr/bin/env python3
"""Creates or refreshes the shell of a new app from the huroof project.

    python3 tools/new_app.py lahja

Writes the Android project, fonts, pubspec, launcher icons and the shared Dart files
(ads, store prompts, kit). Never touches the app's own code in lib/, assets/data or test/.
"""
import json
import pathlib
import re
import shutil
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
TEMPLATE = 'huroof'
TEMPLATE_PACKAGE = 'com.tawsil.huroof'
TEST_APP_ID = 'ca-app-pub-3940256099942544~3347511713'
TEST_IDS = ('ca-app-pub-3940256099942544/9214589741', 'ca-app-pub-3940256099942544/1033173712')

# folder -> package, labels, colours, extra dependencies and assets
APPS = {
    'lahja': dict(package='com.lahja.asli', ar='إنت أصلي؟', en='Dialect Test', bg='#0E7C66', splash='#0A5B4B',
                  about='Arabic dialect test: ten questions and a result card to share.', assets=['assets/data/']),
    'fareeqen': dict(package='com.qaada.fareeqen', ar='فريقين', en='Two Teams Quiz', bg='#5B2A86', splash='#3D1A5E',
                     about='Two-team quiz and party challenges on one phone.', assets=['assets/data/']),
    'tablon': dict(package='com.tablon.simulator', ar='محاكي الطبلون', en='Dashboard Simulator', bg='#14181F', splash='#0B0E13',
                   about='Car dashboard simulator that explains every warning light.', assets=['assets/symbols/', 'assets/sounds/']),
    'squishy': dict(package='com.squishy.akalat', ar='سكوشي أكلات', en='Squishy Bites', bg='#FF7A59', splash='#D9552F',
                    about='Soft Arabic snacks to squeeze and collect.', assets=['assets/sounds/']),
    'stickers': dict(package='com.mulsaqat.dahk', ar='ملصقات ضحك', en='Arabic Stickers', bg='#12A150', splash='#0B7238',
                     about='Original Arabic sticker packs for WhatsApp.', assets=['assets/stickers/'] + [f'assets/stickers/{p}/' for p in ('shay', 'jamal', 'sambousa', 'rodood', 'shoghl', 'monasbat')]),
    'haircut': dict(package='com.qassa.washak', ar='قصة لوشك', en='Haircut Finder', bg='#1F3A5F', splash='#14263F',
                    about='Finds your face shape on the phone and suggests matching haircuts.', assets=[]),
    'remote': dict(package='com.remote.ashaa', ar='ريموت البيت', en='Home IR Remote', bg='#2B2F77', splash='#1B1E52',
                   about='Infrared remote for ACs, TVs and receivers.', assets=['assets/data/']),
    'kiosk': dict(package='com.sahib.kiosk', ar='صاحب الكشك', en='Kiosk Owner', bg='#C8452D', splash='#8F2D1B',
                  about='Run a small neighbourhood kiosk and deal with its customers.', assets=['assets/art/', 'assets/sounds/']),
    'henna': dict(package='com.naqsha.henna', ar='نقّاشة الحنة', en='Henna Artist', bg='#14624C', splash='#0E4A39',
                  labels={'ur': 'مہندی آرٹسٹ', 'hi': 'मेहंदी आर्टिस्ट', 'bn': 'মেহেদি আর্টিস্ট'},
                  about='Draws new henna designs, with a name hidden inside, and teaches them step by step.', assets=['assets/fonts/']),
    'biodata': dict(package='com.rishta.nikahbiodata', ar='سيرة الزواج', en='Nikah Biodata', bg='#0F5A4A', splash='#0A3F34',
                    labels={'ur': 'نکاح بائیو ڈیٹا', 'hi': 'निकाह बायोडाटा', 'bn': 'বিয়ের বায়োডাটা', 'in': 'CV Taaruf'},
                    about='Makes a one-page marriage biodata as a PDF or picture, in six languages.', assets=[]),
    'beads': dict(package='com.photobeads.pattern', ar='صورتك بالخرز', en='Fuse Bead Pattern', bg='#22306B', splash='#161F48',
                  labels={'de': 'Bügelperlen Vorlagen', 'fr': 'Perles à repasser', 'es': 'Patrones de Beads', 'ja': 'アイロンビーズ図案'},
                  about='Turns a photo into a fuse-bead pattern with bead counts per colour.', assets=['assets/data/']),
    'worktalk': dict(package='com.kalam.shoghl', ar='كلام الشغل', en='Work Talk Arabic', bg='#E4572E', splash='#A63A1B',
                     labels={'ur': 'کام کی عربی', 'hi': 'काम की अरबी', 'bn': 'কাজের আরবি', 'in': 'Arab Kerja', 'fil': 'Arabic sa Trabaho'},
                     about='Picture and voice phrases between Arabic-speaking homes and the people who work there.', assets=['assets/data/']),
    'citizen': dict(package='com.jinsiya.bilarabi', ar='امتحان الجنسية', en='Citizenship Test in Arabic', bg='#E3B64C', splash='#12284B',
                    about='German and US citizenship questions with Arabic translation and explanation.', assets=['assets/data/']),
}

AUDIO = 'audioplayers: ^6.5.0'
GALLERY = 'gal: ^2.3.1'
EXTRA_DEPS = {
    'tablon': [AUDIO],
    'squishy': [AUDIO],
    'kiosk': [AUDIO],
    'haircut': ["google_mlkit_face_detection: '>=0.13.0 <1.0.0'", 'image_picker: ^1.2.0'],
    'henna': ['image_picker: ^1.2.0', GALLERY],
    'biodata': ['image_picker: ^1.2.0', 'image: ^4.5.4', 'pdf: ^3.11.3', GALLERY],
    'beads': ['image_picker: ^1.2.0', 'image: ^4.5.4', 'pdf: ^3.11.3', GALLERY],
    'worktalk': ['flutter_tts: ^4.2.3'],
    'citizen': ['flutter_tts: ^4.2.3'],
}

# Fonts besides Cairo: family, then the files in assets/fonts.
EXTRA_FONTS = {
    'henna': [('Ruqaa', ['ArefRuqaa-Bold.ttf'])],
    'biodata': [('Nastaliq', ['NotoNastaliqUrdu.ttf']), ('Siliguri', ['HindSiliguri-Regular.ttf', 'HindSiliguri-Bold.ttf']), ('Hind', ['Hind-Regular.ttf', 'Hind-Bold.ttf']),
                ('Ruqaa', ['ArefRuqaa-Bold.ttf'])],
}

DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding='utf-8')


def copy_template(name, app, ads):
    files = subprocess.run(['git', 'ls-files', TEMPLATE], cwd=ROOT, check=True, capture_output=True, text=True).stdout.split('\n')
    for f in filter(None, files):
        rel = f[len(TEMPLATE) + 1:]
        if not (rel.startswith('android/') or rel.startswith('assets/fonts/') or rel == 'analysis_options.yaml'):
            continue
        if rel.endswith('MainActivity.kt') or 'ic_launcher' in rel and rel.endswith('.png'):
            continue
        out = ROOT / name / rel
        out.parent.mkdir(parents=True, exist_ok=True)
        if rel.endswith(('.ttf', '.png')):
            shutil.copyfile(ROOT / f, out)
            continue
        if out.name == 'AndroidManifest.xml' and (ROOT / name / '.own_manifest').exists():
            # The app added permissions or components of its own: only refresh the AdMob id.
            text = out.read_text(encoding='utf-8')
        else:
            text = (ROOT / f).read_text(encoding='utf-8').replace(TEMPLATE_PACKAGE, app['package'])
        text = re.sub(r'(APPLICATION_ID" android:value=")[^"]+', lambda m: m.group(1) + ads['app'], text)
        write(out, text)
    res = ROOT / name / 'android/app/src/main/res'
    for folder, label in [('values', app['en']), ('values-ar', app['ar']), *((f'values-{k}', v) for k, v in app.get('labels', {}).items())]:
        write(res / folder / 'strings.xml',
              f'<?xml version="1.0" encoding="utf-8"?>\n<resources>\n    <string name="app_name">{label}</string>\n</resources>\n')
    write(res / 'values/colors.xml',
          '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
          f'    <color name="ic_launcher_background">{app["bg"]}</color>\n'
          f'    <color name="splash_background">{app["splash"]}</color>\n'
          f'    <color name="splash_background_night">{app["splash"]}</color>\n</resources>\n')
    kt = ROOT / name / 'android/app/src/main/kotlin' / app['package'].replace('.', '/') / 'MainActivity.kt'
    if not kt.exists():
        write(kt, f'package {app["package"]}\n\nimport io.flutter.embedding.android.FlutterActivity\n\nclass MainActivity : FlutterActivity()\n')


def pubspec(name, app):
    path = ROOT / name / 'pubspec.yaml'
    version = '1.0.0+1'
    if path.exists():
        version = re.search(r'^version:\s*(\S+)', path.read_text(encoding='utf-8'), re.M).group(1)
    extra = ''.join(f'  {d}\n' for d in EXTRA_DEPS.get(name, []))
    assets = ''.join(f'    - {a}\n' for a in app['assets'])
    driven = '  integration_test:\n    sdk: flutter\n' if (ROOT / name / 'integration_test').exists() else ''
    write(path, f'''name: {name}
description: "{app['about']}"
publish_to: 'none'
version: {version}

environment:
  sdk: ^3.13.7

dependencies:
  flutter:
    sdk: flutter
  google_mobile_ads: '>=5.3.0 <8.0.0'
  flutter_localizations:
    sdk: flutter
  shared_preferences: ^2.5.6
  share_plus: ^13.3.1
  url_launcher: ^6.3.1
  in_app_review: ^2.0.10
  in_app_update: ^4.2.3
{extra}
dev_dependencies:
  flutter_test:
    sdk: flutter
{driven}  flutter_lints: ^6.0.0

flutter:
  uses-material-design: true
''' + (f'  assets:\n{assets}' if assets else '') + '''  fonts:
    - family: Cairo
      fonts:
        - asset: assets/fonts/Cairo_400Regular.ttf
        - asset: assets/fonts/Cairo_600SemiBold.ttf
          weight: 600
        - asset: assets/fonts/Cairo_700Bold.ttf
          weight: 700
        - asset: assets/fonts/Cairo_800ExtraBold.ttf
          weight: 800
''' + ''.join(f'    - family: {family}\n      fonts:\n' + ''.join(f'        - asset: assets/fonts/{f}\n' + ('          weight: 700\n' if len(files) > 1 and 'Bold' in f else '') for f in files)
              for family, files in EXTRA_FONTS.get(name, [])))


def icons(name, app):
    """tools/icons/<name>.svg is the 108x108 foreground; the subject stays in the middle 66."""
    svg = ROOT / 'tools/icons' / f'{name}.svg'
    if not svg.exists():
        print(f'  no icon yet: {svg.relative_to(ROOT)}')
        return
    inner = re.search(r'<svg[^>]*>(.*)</svg>', svg.read_text(encoding='utf-8'), re.S).group(1)

    def render(body, size, out, box='0 0 108 108'):
        out.parent.mkdir(parents=True, exist_ok=True)
        doc = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{box}">{body}</svg>'
        subprocess.run(['rsvg-convert', '-w', str(size), '-h', str(size), '-o', str(out)], input=doc.encode(), check=True)

    crop = '18 18 72 72'
    rounded = f'<rect x="18" y="18" width="72" height="72" rx="16" fill="{app["bg"]}"/>{inner}'
    square = f'<rect width="108" height="108" fill="{app["bg"]}"/>{inner}'
    res = ROOT / name / 'android/app/src/main/res'
    for d, k in DENSITIES.items():
        render(rounded, round(48 * k), res / f'mipmap-{d}/ic_launcher.png', crop)
        render(inner, round(108 * k), res / f'mipmap-{d}/ic_launcher_foreground.png')
    render(square, 512, ROOT / name / 'store/icon.png', crop)


def main(name):
    app = APPS[name]
    known = json.loads((ROOT / 'ADMOB.json').read_text(encoding='utf-8'))['apps'].get(app['package'])
    ads = known or dict(app=TEST_APP_ID, banner=TEST_IDS[0], interstitial=TEST_IDS[1])
    copy_template(name, app, ads)
    pubspec(name, app)
    icons(name, app)
    lib = ROOT / name / 'lib'
    for src, dst in (('_shared/ads.dart', 'ads/ads.dart'), (f'{TEMPLATE}/lib/services/store_prompts.dart', 'services/store_prompts.dart'),
                     ('tools/kit/kit.dart', 'kit/kit.dart'), ('tools/kit/shot_kit.dart', '../test_shots/shot_kit.dart')):
        (lib / dst).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / src, lib / dst)
    if name in ('henna', 'biodata'):
        (lib / 'art').mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / 'tools/kit/pen.dart', lib / 'art/pen.dart')
    if AUDIO in EXTRA_DEPS.get(name, []):
        shutil.copyfile(ROOT / 'tools/kit/sound.dart', lib / 'kit/sound.dart')
    write(lib / 'ad_ids.dart',
          "// Written by tools/new_app.py from ADMOB.json.\nimport 'ads/ads.dart';\n\n"
          f"const adIds = AdIds('{ads['banner']}', '{ads['interstitial']}');\n")
    print(f'{name}: {app["package"]} ads={"real" if known else "TEST IDS, not ready for the store"}')


if __name__ == '__main__':
    for n in sys.argv[1:] or APPS:
        main(n)
