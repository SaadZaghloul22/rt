"""Probes the key-less text API: status and latency at different spacings."""
import json, time, urllib.request, urllib.parse

def post(url, body):
    req = urllib.request.Request(url, data=json.dumps(body).encode(), headers={'Content-Type': 'application/json', 'User-Agent': 'Mozilla/5.0 Probe/1.0'})
    with urllib.request.urlopen(req, timeout=90) as r:
        return r.status, r.read()[:200]

def get(url):
    req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0 Probe/1.0'})
    with urllib.request.urlopen(req, timeout=90) as r:
        return r.status, r.read()[:200]

def run(name, f):
    t = time.time()
    try:
        s, b = f()
        print(f'{name}: {s} {time.time()-t:.1f}s {b[:120]!r}', flush=True)
        return s
    except Exception as e:
        print(f'{name}: ERR {time.time()-t:.1f}s {e}', flush=True)
        return None

body = {'model': 'openai', 'messages': [{'role': 'user', 'content': 'قل مرحبا في كلمة واحدة'}], 'referrer': 'names-meanings', 'private': True}
for spacing in (3, 12, 25):
    ok = 0
    for i in range(6):
        if run(f'post spacing={spacing} #{i}', lambda: post('https://text.pollinations.ai/openai', body)) == 200:
            ok += 1
        time.sleep(spacing)
    print(f'== spacing {spacing}: {ok}/6 ok', flush=True)
for i in range(4):
    run(f'get #{i}', lambda: get('https://text.pollinations.ai/' + urllib.parse.quote('say hello in one word') + '?referrer=names-meanings'))
    time.sleep(12)
run('models', lambda: get('https://text.pollinations.ai/models'))
