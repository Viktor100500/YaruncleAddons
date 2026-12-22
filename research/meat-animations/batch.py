import sys,os,glob,subprocess; sys.path.insert(0,'/tmp/g/scr')
import res
from concurrent.futures import ThreadPoolExecutor
V='/tmp/g/vfs/meshes/'
O=glob.glob(V+'**/*.omf',recursive=True); D={f:open(f,'rb').read().lower() for f in O}
seen=set(); jobs=[]
for k,secs in res.g.items():
    if k[0]=='H' or not k[1]: continue
    vis,an=k; p=[x.strip() for x in an.split(',')]; hm=p[0]; im=p[1] if len(p)>1 else p[0]; sp=p[2] if len(p)>2 else '1'
    if (hm,im) in seen: continue
    seen.add((hm,im)); h=res.g[('H',)+k]
    def f(n,hand): 
        c=[x for x in O if n.lower().encode()+b'\0' in D[x] and ('hud_hands_animation' in x)==hand]
        return c
    H,I=f(hm,True),f(im,False); m=V+vis.replace('\\','/'); m+='' if m.endswith('.ogf') else '.ogf'
    real=subprocess.run(['find',V,'-ipath',m],capture_output=True,text=True).stdout.split('\n')[0]
    print(secs[0],hm,im,sp,[os.path.basename(x) for x in H],[os.path.basename(x) for x in I],bool(real))
    if not(H and I and real): continue
    # prefer omf referenced by model
    b=open(real,'rb').read().lower(); I.sort(key=lambda x: os.path.basename(x)[:-4].lower().encode() not in b)
    pos=[x.strip() for x in (h[2] or '0,0,0').split(',')]; pit=(h[3] or '0').split(',')[0].strip()
    jobs.append((secs[0],[real,I[0],im,H[0],hm,h[1] or '0.45',*pos,pit,'/tmp/g/out/'+secs[0],'12']))
def run(j):
    r=subprocess.run(['/tmp/g/venv/bin/python','/tmp/g/scr/prev.py',*j[1]],capture_output=True,text=True,env={**os.environ,'BLENDER_USER_SCRIPTS':'/tmp/g/bl'})
    return j[0],[l for l in (r.stdout+r.stderr).split('\n') if l.startswith(('len','no tex','available')) or 'Error' in l]
if len(sys.argv)>1: jobs=[j for j in jobs if j[0] in sys.argv[1:]]
with ThreadPoolExecutor(3) as ex:
    for r in ex.map(run,jobs): print(*r)
