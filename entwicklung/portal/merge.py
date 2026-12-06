import json,glob,re
D={}
for f in sorted(glob.glob('portal/en_*.json')): D.update(json.load(open(f)))
for k,v in list(D.items()):
    if '<' in k:
        for a,b in zip(re.split(r'<[^>]*>',k),re.split(r'<[^>]*>',v)):
            a=a.strip(); b=b.strip()
            if a and a not in D: D[a]=b
for k,v in list(D.items()):
    K=k.upper()
    if K!=k and K not in D: D[K]=v.upper()
json.dump(D,open('portal/en.json','w'),ensure_ascii=False)
print('dict',len(D))
