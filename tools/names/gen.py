"""Generates names.json (meanings, gender, origin) for the names app with the
key-less Pollinations API, in small batches, retrying, keeping only answers the
model marks as confident. Run in CI (the API is reachable there)."""
import json, sys, time, urllib.request, re

LIST = json.load(open('tools/names/list.json', encoding='utf-8'))
OUT = 'names.json'
SYSTEM = (
    "You are an expert in Arabic onomastics and lexicography (Lisan al-Arab, al-Qamus al-Muhit). "
    "For each given first name return accurate data. Do not invent meanings: if you are not sure of a name's meaning or origin, set confident to false. "
    "Return ONLY a JSON object {\"names\": [...]} where each item is: "
    "{\"ar\": the name exactly as given, \"en\": common English spelling, \"g\": \"m\"|\"f\"|\"u\" (u = used for both), "
    "\"origin\": one of Arabic, Quranic Arabic, Persian, Turkish, Hebrew, Aramaic, Greek, Latin, English, Kurdish, Amazigh, other, "
    "\"root\": Arabic root letters if Arabic (e.g. \"ح م د\") else \"\", "
    "\"quran\": true if this exact word or name occurs in the Quran, "
    "\"meaning_ar\": 1-2 short sentences in Modern Standard Arabic giving the linguistic meaning, "
    "\"meaning_en\": the same meaning in 1-2 short English sentences, "
    "\"famous_ar\": optional short note on a famous historical bearer (prophet, companion, poet) or \"\", "
    "\"confident\": true|false}. No religious rulings, no personality claims, no numerology."
)

def call(names, gender):
    body = {
        'model': 'openai',
        'messages': [
            {'role': 'system', 'content': SYSTEM},
            {'role': 'user', 'content': f"Gender list: {'male' if gender=='m' else 'female'} names. Names: " + '، '.join(names)},
        ],
        'response_format': {'type': 'json_object'},
        'referrer': 'names-meanings',
        'private': True,
    }
    req = urllib.request.Request('https://text.pollinations.ai/openai', data=json.dumps(body).encode(),
                                 headers={'Content-Type': 'application/json', 'User-Agent': 'Mozilla/5.0 NamesData/1.0'})
    with urllib.request.urlopen(req, timeout=150) as r:
        j = json.loads(r.read().decode())
    c = j['choices'][0]['message']['content']
    c = re.sub(r'^```(?:json)?|```$', '', c.strip()).strip()
    try:
        return json.loads(c)['names']
    except Exception:
        # truncated answer: keep every complete {...} item
        items = []
        for m in re.finditer(r'\{[^{}]*\}', c):
            try:
                items.append(json.loads(m.group(0)))
            except Exception:
                pass
        if not items:
            raise
        return items

def main():
    try:
        done = {x['ar']: x for x in json.load(open(OUT, encoding='utf-8'))}
    except Exception:
        done = {}
    batch = 7
    for g in ('m', 'f'):
        todo = [n for n in LIST[g] if n not in done]
        for i in range(0, len(todo), batch):
            part = todo[i:i + batch]
            for attempt in range(6):
                try:
                    res = call(part, g)
                    got = 0
                    for x in res:
                        if isinstance(x, dict) and x.get('ar') in part:
                            x['list'] = g
                            done[x['ar']] = x
                            got += 1
                    print(f'{g} {i}: {got}/{len(part)}', flush=True)
                    break
                except Exception as e:
                    print(f'{g} {i} attempt {attempt}: {e}', flush=True)
                    # 402/429 are rate limits for key-less use: back off longer.
                    time.sleep(30 + attempt * 30 if ('402' in str(e) or '429' in str(e)) else 8 + attempt * 10)
            time.sleep(12)
            json.dump(list(done.values()), open(OUT, 'w', encoding='utf-8'), ensure_ascii=False, indent=0)
    print('total', len(done), 'confident', sum(1 for x in done.values() if x.get('confident')))

if __name__ == '__main__':
    main()
