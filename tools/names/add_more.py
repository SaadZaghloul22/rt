"""Adds the reviewed names in more*.txt to the bundled list; refuses duplicates and bad lines."""
import glob, json, os, re
here = os.path.dirname(os.path.abspath(__file__))
out = os.path.join(here, '..', '..', 'names', 'assets', 'data', 'names.json')
def key(s):
    s = re.sub('[ً-ْٰـ]', '', s)
    for a, b in {'أ': 'ا', 'إ': 'ا', 'آ': 'ا', 'ٱ': 'ا', 'ة': 'ه', 'ى': 'ي', 'ؤ': 'و', 'ئ': 'ي'}.items(): s = s.replace(a, b)
    s = s.replace(' ', '')
    return s[2:] if s.startswith('ال') and len(s) > 4 else s
names = json.load(open(out)); have = {key(x['ar']) for x in names}; added = 0
for f in sorted(glob.glob(os.path.join(here, 'more*.txt'))):
    for n, line in enumerate(open(f), 1):
        line = line.rstrip('\n')
        if not line or line.startswith('#'): continue
        p = line.split('|'); assert len(p) == 9, (f, n, len(p), line)
        ar, en, g, origin, root, quran, mar, men, famous = p
        assert g in 'mfu' and quran in '01' and mar and men and en, (f, n)
        if key(ar) in have: print('already there:', ar); continue
        have.add(key(ar)); added += 1
        e = {'ar': ar, 'en': en, 'g': g, 'origin': origin, 'root': root, 'quran': quran == '1', 'meaning_ar': mar, 'meaning_en': men}
        if famous: e['famous_ar'] = famous
        names.append(e)
json.dump(names, open(out, 'w'), ensure_ascii=False)
print('added', added, 'total', len(names))
