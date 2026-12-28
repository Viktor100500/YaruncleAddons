import json
s=open('exp2.py').read().replace('(11,12)','(83,90,91)');exec(s,{'__name__':'x'})
F=json.load(open('std.json'))
for e,h in zip(F,(301,280,280)):
    y0=min(b[1] for b in e['bb']);y1=max(b[3] for b in e['bb']);k=h/(y1-y0);e['fit']=[round(k,4),round(308-k*y1,1)];print(e['n'],e['w'],e['fit'])
json.dump(F,open('std.json','w'));open('site2/figs.js','w').write('const FIGS='+json.dumps(F)+';')
