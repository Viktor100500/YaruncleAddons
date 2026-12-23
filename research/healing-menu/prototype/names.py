import sys,re,json
sys.argv=['x'];exec(open('/tmp/work/cons.py').read().split("if __name__")[0])
S={}
import glob
for p in glob.glob('/home/user/tosox/stalker-anomaly-gamedata/gamedata/configs/text/rus/st_items_*.xml')+sorted(glob.glob('/tmp/work/tx/*.xml')):
    t=open(p,encoding='cp1251',errors='ignore').read()
    for m in re.finditer(r'<string id="([^"]+)">\s*<text>([^<]*)</text>',t):S.setdefault(m[1],[]).append(m[2].strip())
have=set(re.findall(r"'?(\w+)'?=?='(\w+)'",'')) 
for s in sorted(out):
    if s.startswith(('af_','mutant_')) :continue
    if not any(k!='eat_portions_num' for k in out[s]):continue
    r=res(s);n=r.get('inv_name',('?',))[0];print(s,[r.get(k,('?',))[0] for k in('inv_grid_x','inv_grid_y')],r.get('inv_grid_x',('','?'))[1],n,list(dict.fromkeys(S.get(n,[])))[-3:])
