import re,glob,os,json
C='/tmp/g/vfs/configs/'
def parse(files):
    S={}
    for f in files:
        cur=None
        for ln in open(f,encoding='cp1251',errors='replace'):
            ln=ln.split(';')[0].split('--')[0].strip()
            m=re.match(r'^([!@]*)\[([^\]]+)\]\s*:?\s*(.*)$',ln)
            if m:
                n=m[2].strip(); par=[p.strip() for p in m[3].split(',') if p.strip()]
                if n not in S or not m[1]: S.setdefault(n,{'_p':[],'_f':os.path.basename(f)})
                if par: S[n]['_p']=par
                cur=S[n]; cur['_f']=os.path.basename(f); continue
            if cur is not None and ln:
                k,_,v=ln.partition('='); k=k.strip()
                if k.startswith('!'): cur[k[1:]]=None
                else: cur[k]=v.strip()
    return S
def get(S,n,d=0):
    if n not in S or d>9: return {}
    r={}
    for p in S[n]['_p']: r.update({k:v for k,v in get(S,p,d+1).items()})
    r.update(S[n]); return r
I=C+'items/items/'
anim=parse([I+'anims_list.ltx',I+'anims_cigga_smoke.ltx']+sorted(glob.glob(I+'mod_anim*')))
hud=parse(sorted(glob.glob(I+'items_anm*.ltx'))+sorted(glob.glob(C+'mod_system*')))
g={}
for s in anim:
    a=get(anim,s)
    if 'anm' not in a: continue
    h=get(hud,a['anm']+'_hud'); key=(h.get('item_visual'),h.get('anm_ea_show'))
    g.setdefault(key,[]).append(s); 
    for k in ('hud_fov','hands_position_16x9','hands_orientation_16x9'): h.setdefault(k,None)
    g.setdefault(('H',)+key,(a['anm'],h['hud_fov'],h['hands_position_16x9'],h['hands_orientation_16x9'],a.get('tm'),h.get('_f')))
if __name__=='__main__':
    for k,v in g.items():
        if k[0]!='H': print(k,v,g[('H',)+k])
