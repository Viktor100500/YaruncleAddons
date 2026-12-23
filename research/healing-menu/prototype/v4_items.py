# v4: game names for every item, plus all alcohol, tobacco and food that has any effect
import re,json,io,contextlib
src=open('/tmp/work/items.py').read()
src=src.split("if __name__")[0]
ns={'__name__':'x'};exec(src,ns)
A=open('/tmp/work/app2.js').read()
a=A.index('const I={');b=A.index('};\n',a)+2
ns['old'].clear()
for l in A[a:b].split('\n'):
    m=re.match(r'(\w+):(\[.*\])(,|\};)$',l)
    if m:v=json.loads(m[2]);ns['old'][m[1]]=(v[0],v[1],v[2],v[3])
ADD=dict(beer='beer',vod1='vodka',vod2='vodka2',vod3='vodka_quality',metal='bottle_metal',crow='drink_crow',cub='cigar',cig1='cigar1',cig2='cigar2',marl='cigarettes',luck='cigarettes_lucky',petr='cigarettes_russian',leaf='hand_rolling_tobacco',tob='tobacco',mint='mint',beans='beans',old='breadold',chili='chili',choc='chocolate',chocp='chocolate_p',corn='corn',mre='mre',nuts='nuts',bar='protein',rais='raisins',ru='ration_ru',ukr='ration_ukr',salm='salmon',saus='sausage',tom='tomato',tush='tushonka')
CNT=dict(vod2=2,marl=3,petr=2,mint=2,nuts=2,tush=2)
with contextlib.redirect_stdout(io.StringIO()):
    n={'__name__':'x'};t=open('/tmp/work/names.py').read()
    exec(t.split('have=')[0],n)
    # icon cells incl. size
    import glob
K2=re.compile(r'\s*(inv_grid_\w+)\s*=\s*(\d+)');G={};sec=None
import os
for d,_,fs in os.walk('/home/user/tosox/stalker-anomaly-gamedata/gamedata/configs/items'):
    for f in fs:
        if not f.endswith('.ltx'):continue
        for l in open(os.path.join(d,f),encoding='cp1251',errors='ignore'):
            m=re.match(r'\s*\[([\w.-]+)\]',l)
            if m:sec=m[1]
            m=K2.match(l)
            if m and sec:G.setdefault(sec,{})[m[1]]=int(m[2])
ns['M'].update(ADD)
cells={}
for k,s in ns['M'].items():
    r=n['res'](s);nm=n['S'].get(r.get('inv_name',('?',))[0])
    if k in ADD:
        ns['old'][k]=(nm[-1],CNT.get(k,1),0,0);g=G[s];cells[k]=[g['inv_grid_x'],g['inv_grid_y'],g.get('inv_grid_width',1),g.get('inv_grid_height',1)]
    elif nm:ns['old'][k]=(nm[-1],)+ns['old'][k][1:]
new='const I={\n'+',\n'.join(ns['row'](k) for k in ns['M'])+'};'
open('/tmp/work/app2.js','w').write(A[:a]+new+A[b:]);json.dump(cells,open('/tmp/work/cells.json','w'));print(cells)
