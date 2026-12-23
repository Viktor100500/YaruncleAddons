import re,base64,json,glob,os,io
from PIL import Image
W='/tmp/work/';EQ=Image.open('/home/user/grokitach/stalker_gamma/G.A.M.M.A/modpack_addons/G.A.M.M.A. Icons/gamedata/textures/ui/ui_icon_equipment.dds').convert('RGBA')
b64=lambda b,t='image/png':f'data:{t};base64,'+base64.b64encode(b).decode()
def png(i):
    b=io.BytesIO();i.save(b,'PNG');return b64(b.getvalue())
AL={'frame.png':.76,'plate.png':.86,'boff.png':.84,'bon.png':.92,'slot.png':.86}
def uri(m):
    if m.endswith('woff2'):return b64(open(W+m,'rb').read(),'font/woff2')
    if m.endswith('jpg'):return b64(open(W+'as/'+m,'rb').read(),'image/jpeg')
    i=Image.open(W+'as/'+m).convert('RGBA')
    if m in AL:i.putalpha(i.getchannel('A').point(lambda v:int(v*AL[m])))
    return png(i)
s=open(W+'tpl.html').read();keys=re.findall(r'^(\w+):\["',s,re.M)
FXD='/home/user/grokitach/stalker_gamma/G.A.M.M.A/modpack_addons/G.A.M.M.A. Minimalist HUD/gamedata/textures/ui/alticons/'
fx=lambda f:png(Image.open(FXD+f).convert('RGBA'))
new={'herc':(3,65),'coke':(12,66),'reb':(17,65),'yad':(15,65),'eta':(13,65),'pills':(1,65),'joint':(0,60),'mari':(1,60),'chim':(7,33),'adren':(15,66),'energy':(4,61),'gluc':(9,66),'glucS':(11,66),'caff':(0,65)};tall={'mineral':(6,61),'tea':(8,61)}
CE=json.load(open(W+'cells.json'))
def big(k):
    if k in CE:   # longer items are fitted into the square cell
        x,y,w,h=CE[k];c=EQ.crop((x*50,y*50,(x+w)*50,(y+h)*50));f=100/50/max(w,h);z=(round(w*50*f),round(h*50*f));o=Image.new('RGBA',(100,100));o.alpha_composite(c.convert('RGBa').resize(z,Image.LANCZOS).convert('RGBA'),((100-z[0])//2,(100-z[1])//2));return png(o)
    if k in tall:
        x,y=tall[k];c=EQ.crop((x*50,y*50,x*50+50,y*50+100));o=Image.new('RGBA',(100,100));o.alpha_composite(c.convert('RGBa').resize((50,100),3).convert('RGBA'),(25,0));return png(o)
    im=EQ.crop((new[k][0]*50,new[k][1]*50,new[k][0]*50+50,new[k][1]*50+50)) if k in new else Image.open(W+f'a/{k}.png').convert('RGBA')
    return png(im.convert('RGBa').resize((100,100),Image.LANCZOS).convert('RGBA'))
s=s.replace('{{ICONS}}',json.dumps({k:big(k) for k in keys})).replace('{{UI}}',json.dumps({os.path.basename(f)[2:-4]:uri(os.path.basename(f)) for f in glob.glob(W+'as/i_*.png')}))
s=s.replace('{{FX}}',json.dumps({re.sub('^(Status|Buff|Boost)','',f)[:-4]:fx(f) for f in sorted(os.listdir(FXD)) if f[:2]!='bg'})).replace('{{FXBG}}',fx('bg1.dds'))
s=s.replace('{{BODY}}',open(W+'as/body.json').read()).replace('{{FIG}}',open(W+'as/body3.json').read())
s=re.sub(r'url\(\{\{(accept|grime)\.png\}\}\)','none',s)
s=s.replace('--bone:#c9c3b6','--red:#8d3b33;--bone:#c9c3b6')
s=re.sub(r'\{\{([\w.]+)\}\}',lambda m:uri(m[1]),s);open(W+'index.html','w').write(s);print(len(keys),len(s))
