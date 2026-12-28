import re,os,json
B='/home/user/tosox/stalker-anomaly-gamedata/gamedata/configs';GM='/home/user/grokitach/stalker_gamma/G.A.M.M.A/modpack_addons'
KEY=re.compile(r'\s*((?:eat|boost)_\w+|max_uses|inv_name|kind|inv_grid_x|inv_grid_y|satiety\w*)\s*=\s*([^;\s]*)')
def scan(p,D,par,gm=False):
    sec=None
    for l in open(p,encoding='cp1251',errors='ignore'):
        m=re.match(r'\s*[!@]{0,2}\[([\w.-]+)\](?::([\w,\s]+))?',l)
        if m:
            sec=m[1]
            if m[2]:par[sec]=[x.strip() for x in m[2].split(',')]
            continue
        m=KEY.match(l)
        if sec and m:D.setdefault(sec,{})[m[1]]=(m[2],os.path.basename(p))
D={};par={}
for d,_,fs in os.walk(B+'/items'):
    for f in sorted(fs):
        if f.endswith('.ltx'):scan(os.path.join(d,f),D,par)
fs=[]
for a in []:
    for d,_,ff in os.walk(os.path.join(GM,a,'gamedata/configs')):
        fs+=[(f.lower(),os.path.join(d,f)) for f in ff if f.startswith('mod_system') and f.endswith('.ltx')]
fs=[(f.lower(),'/tmp/work/gm/'+f) for f in os.listdir('/tmp/work/gm') if f.startswith('mod_system')]
for f,p in sorted(fs):scan(p,D,par)
def res(s,seen=()):
    o={}
    for q in par.get(s,[]):
        if q not in seen:o.update(res(q,seen+(s,)))
    o.update(D.get(s,{}));return o
out={}
for s in set(D):
    r=res(s);v={k:float(x[0]) for k,x in r.items() if re.match(r'(eat|boost)_',k) and re.match(r'-?[\d.]+$',x[0]) and float(x[0])}
    if v:out[s]=v
json.dump(out,open('/tmp/work/cons.json','w'))
if __name__=='__main__':
    print(len(fs),len(out));K={}
    for s,v in out.items():
        for k in v:K.setdefault(k,[]).append(s)
    for k,l in sorted(K.items()):print(k,len(l),' '.join(sorted(l))[:420])
