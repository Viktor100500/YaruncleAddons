# compose + write dds with mips, bump pair, thm ; args types
import sys,struct,io
from PIL import Image,ImageChops,ImageFilter
B='/tmp/g/build/'; O='/tmp/g/addon/gamedata/textures/usable_items/yar_meat/'
def dds(im,p,fmt):
    im=im.convert('RGBA' if fmt=='DXT5' else 'RGB').convert('RGBA'); w,h=im.size; data=[];hd=None;n=0
    while True:
        b=io.BytesIO(); im.save(b,'DDS',pixel_format=fmt); b=b.getvalue(); hd=hd or bytearray(b[:128]); data.append(b[128:]); n+=1
        if im.size==(1,1): break
        im=im.resize((max(1,im.width//2),max(1,im.height//2)),Image.BOX)
    struct.pack_into('<I',hd,8,0x1|0x2|0x4|0x1000|0x20000|0x80000); struct.pack_into('<I',hd,20,len(data[0])); struct.pack_into('<I',hd,28,n); struct.pack_into('<I',hd,108,0x1000|0x8|0x400000); open(p,'wb').write(bytes(hd)+b''.join(data))
def thm(p,w,h,bump,src):
    d=open(src,'rb').read(); o=b''; q=0
    while q<len(d):
        i,s=struct.unpack_from('<II',d,q); c=d[q+8:q+8+s]; q+=8+s
        if i==0x812: c=c[:-8]+struct.pack('<II',w,h) if s==32 else c
        if i==0x817 and bump: c=c[:4]+c[4:8]+bump.encode()+b'\0'
        o+=struct.pack('<II',i,len(c))+c
    open(p,'wb').write(o)
L='/tmp/g/en3/main/gamedata/textures/usable_items/liz/item_plate_dog'
for T in sys.argv[1:]:
    fc=Image.open(B+T+'_fc.png').convert('RGB'); fa=Image.open(B+T+'_fa.png').convert('L').point(lambda v:int(70+v*185/255)); f=ImageChops.multiply(fc,Image.merge('RGB',[fa]*3))
    ta=Image.open(B+T+'_ta.png').convert('L').resize((1024,256)).point(lambda v:int(90+v*165/255)); t=ImageChops.multiply(Image.open(B+T+'_tin.png').convert('RGB').resize((1024,256),Image.LANCZOS),Image.merge('RGB',[ta]*3))
    f.save(B+T+'_food_d.png'); t.save(B+T+'_tin_d.png')
    fn=Image.open(B+T+'_fn.png').convert('RGB')
    # tin normal from luminance
    g=Image.open(B+T+'_tin.png').convert('L').resize((1024,256),Image.LANCZOS); 
    dx=ImageChops.subtract(ImageChops.offset(g,1,0),ImageChops.offset(g,-1,0),4,128); dy=ImageChops.subtract(ImageChops.offset(g,0,-1),ImageChops.offset(g,0,1),4,128)
    tn=Image.merge('RGB',[dx,dy,Image.new('L',g.size,250)]); tn.save(B+T+'_tn.png')
    for k,d,n,gl in(('food',f,fn,150),('tin',t,tn,120)):
        w,h=d.size; dds(d,O+f'{T}_{k}.dds','DXT1')
        x,y,z=n.split(); gloss=d.convert('L').point(lambda v,gl=gl:min(255,int(gl*.55+v*.5)))
        dds(Image.merge('RGBA',(gloss,z,y,x)),O+f'{T}_{k}_bump.dds','DXT5'); dds(Image.merge('RGBA',[Image.new('L',(w//4,h//4),128)]*4),O+f'{T}_{k}_bump#.dds','DXT5')
        thm(O+f'{T}_{k}.thm',w,h,f'usable_items\\yar_meat\\{T}_{k}_bump',L+'.thm'); thm(O+f'{T}_{k}_bump.thm',w,h,None,L+'_bump.thm')
