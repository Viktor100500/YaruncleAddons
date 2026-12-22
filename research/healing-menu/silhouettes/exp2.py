import numpy as np,cv2,json,base64,io
from PIL import Image
PAL={9:['#a8392e','#b0862a','#5a5850']};out=[]
b64=lambda im:'data:image/png;base64,'+base64.b64encode((lambda b:(im.save(b,'PNG'),b.getvalue())[1])(io.BytesIO())).decode()
for i in (11,12):
    d=np.load(f'o{i}.npz');A,T,Z=d['A'],d['T'],d['Z'];h,w=A.shape;a8=(np.clip(A,0,1)*255).round().astype(np.uint8)
    m=np.zeros((h,w,2),np.uint8);m[...,0]=255;m[...,1]=a8;sh=np.zeros((h,w,2),np.uint8);sh[...,1]=np.where(a8>0,(1-np.clip(T,0,1))*255,0).round()
    P=[];BB=[]
    own=np.argmax(np.vstack([np.full((1,h,w),.02),Z]),0)
    for k in range(6):
        c,_=cv2.findContours(cv2.resize((own==k+1).astype(np.uint8),None,fx=4,fy=4,interpolation=0),cv2.RETR_CCOMP,cv2.CHAIN_APPROX_NONE)
        c=[cv2.approxPolyDP(q,2.2,True)[:,0]/4 for q in c if cv2.contourArea(q)>16*6];P.append(''.join('M'+'L'.join('%.1f %.1f'%tuple(p) for p in q)+'Z' for q in c))
        q=np.vstack(c);BB.append([round(float(v),1) for v in(*q.min(0),*q.max(0))])
    out.append(dict(n=i,w=w,h=h,p=P,void='',bb=BB,mask=b64(Image.fromarray(m,'LA')),shade=b64(Image.fromarray(sh,'LA')),**({'pal':PAL[i]} if i in PAL else {})))
json.dump(out,open('std.json','w'));open('site2/figs.js','w').write('const FIGS='+json.dumps(out)+';')
print([len(o['mask'])//1000 for o in out],[len(o['shade'])//1000 for o in out],[sum(map(len,o['p'])) for o in out],[(o['w'],o['h']) for o in out])
