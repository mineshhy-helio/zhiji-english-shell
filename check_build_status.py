# -*- coding: utf-8 -*-
"""查构建完整状态，诊断TestFlight无可用构建。"""
import json, base64, time, urllib.request, urllib.error, jwt

SEC = json.load(open(r'D:\ZhiXueBan-iOS\dist_ios\secrets.json', encoding='utf-8'))
p8 = base64.b64decode(SEC['APPSTORE_API_KEY_BASE64']).decode('utf-8')
n = int(time.time())
t = jwt.encode({'iss': SEC['APPSTORE_ISSUER_ID'], 'iat': n, 'exp': n + 1200,
                'aud': 'appstoreconnect-v1'}, p8, algorithm='ES256',
               headers={'kid': SEC['APPSTORE_API_KEY_ID'], 'typ': 'JWT'})

def call(path):
    r = urllib.request.Request('https://api.appstoreconnect.apple.com/v1' + path,
        headers={'Authorization': 'Bearer ' + t, 'Accept': 'application/vnd.api+json'})
    try:
        return json.load(urllib.request.urlopen(r, timeout=30))
    except urllib.error.HTTPError as e:
        return {'ERR': e.code, 'body': e.read().decode('utf-8', 'replace')[:300]}

# 构建列表（完整属性）
b = call('/apps/6837852631/builds?limit=10')
print('=== 构建 ===')
for x in b.get('data', []):
    a = x['attributes']
    print('  id:', x['id'])
    for k in sorted(a.keys()):
        if any(s in k.lower() for s in ['state', 'expire', 'audience', 'encrypt', 'review', 'upload', 'version', 'buildnumber']):
            v = a[k]
            print('    %s = %s' % (k, json.dumps(v, ensure_ascii=False)[:150] if isinstance(v, (dict, list)) else v))

# 内部组关联的构建
g = call('/apps/6837852631/betaGroups?limit=100')
print('\n=== 组关联构建 ===')
for x in g.get('data', []):
    gid = x['id']; name = x['attributes'].get('name')
    rel = call('/betaGroups/%s/relationships/builds?limit=20' % gid)
    ds = rel.get('data', []) if isinstance(rel, dict) else []
    print('  组[%s] %s -> 关联构建数=%d' % (gid[:8], name, len(ds)))
    for d in ds: print('     ', d.get('id'))

# Beta审核提交状态
br = call('/apps/6837852631/betaAppReviewSubmissions?limit=10')
print('\n=== Beta审核提交 ===')
for x in br.get('data', []):
    a = x['attributes']
    print('  ', x['id'][:12], '| state:', a.get('state'), '| submitted:', a.get('submittedDate'))
if not br.get('data'): print('  (无)')
