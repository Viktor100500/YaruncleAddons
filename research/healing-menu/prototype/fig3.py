import json,subprocess
HEAD='M287 101C267 100 251 113 247 134C245 146 246 158 243 169C240 180 232 189 221 196C240 209 262 215 286 215C310 215 331 209 348 196C338 188 331 179 329 168C326 157 328 146 326 134C322 114 307 102 287 101Z'
VOID='M287 142C272 141 263 149 262 163C261 177 270 189 287 197C303 189 312 177 311 163C310 149 302 142 287 142Z'
TOR='M217 200C238 214 261 220 286 220C311 220 333 214 352 200L370 209C365 228 361 250 361 276C361 300 363 318 361 336C360 352 364 372 366 392L368 421C342 429 314 432 286 432C258 432 230 429 204 421L207 392C209 372 212 352 211 336C209 318 211 300 211 276C211 250 207 228 202 209Z'
ARML='M197 211C181 216 171 228 167 246C163 266 162 282 159 302C156 322 157 336 156 354C155 374 154 392 156 410C156 424 158 440 164 455C168 464 176 463 179 455C183 444 185 432 185 418C187 396 191 372 195 350C199 330 206 312 206 294C207 262 204 232 197 211Z'
ARMR='M375 211C391 216 401 228 405 246C409 266 411 284 414 304C416 324 415 338 416 356C417 376 418 394 416 412C416 428 413 444 407 460C403 469 395 467 392 459C388 448 387 436 387 422C385 400 381 374 377 352C373 332 366 312 366 294C365 262 368 232 375 211Z'
LEGL='M203 427C229 435 256 438 283 438L283 478C274 496 268 518 264 542C261 562 262 580 259 600C257 616 257 628 254 642L252 668C252 684 253 700 252 712C252 718 251 723 247 723L192 723C184 721 184 712 190 705C196 698 199 690 199 678L198 660C193 646 190 630 190 612C191 584 191 560 193 532C195 502 199 462 203 427Z'
LEGR='M369 427C343 435 316 438 289 438L289 478C298 496 304 516 308 540C311 560 311 578 315 598C317 614 318 628 321 642L323 668C323 684 322 700 323 712C323 718 324 723 328 723L384 723C392 721 392 712 386 705C380 698 377 690 377 678L378 660C382 646 384 630 383 612C381 584 381 556 379 528C376 498 373 462 369 427Z'
import re,math
def T(d,f):
    out=[];n=[0]
    def pt(m):
        x,y=f(float(m[1]),float(m[2]));return '%.1f %.1f'%(x,y)
    d=re.sub(r'(-?[\d.]+) (-?[\d.]+)',pt,re.sub(r'([A-Za-z])',r'\1',d));return d
def absol(d): # expand H,V to L
    o='';cx=cy=0
    for c,a in re.findall(r'([MCLHVZ])([^MCLHVZ]*)',d):
        v=[float(q) for q in re.findall(r'-?[\d.]+',a)]
        if c=='H':v=[v[0],cy];c='L'
        elif c=='V':v=[cx,v[0]];c='L'
        if v:cx,cy=v[-2:]
        o+=c+' '.join('%g'%q for q in v)
    return o+('' if o.endswith('Z') else 'Z')
SX=.80
def body(x,y):
    x=286+(x-286)*SX
    # shoulders fall, whole trunk leans a touch
    if y<430: x+=(430-y)*.02
    return x,y+max(0,(abs(x-290)-52))*(.35 if y<300 else 0)*max(0,(300-y)/100)
def hd(x,y):
    x=286+(x-286)*(.86 if y<172 else .86-.04*(y-172)/43);y=218+(y-218)*.90+4
    a=math.radians(6);dx,dy=x-286,y-215
    return 286+dx*math.cos(a)-dy*math.sin(a)+4.4,215+dx*math.sin(a)+dy*math.cos(a)
HEAD,VOID=[T(absol(q),hd) for q in(HEAD,VOID)]
TOR,ARML,ARMR,LEGL,LEGR=[T(absol(q),body) for q in(TOR,ARML,ARMR,LEGL,LEGR)]
P=[HEAD,TOR,ARML,ARMR,LEGL,LEGR]
def g(c,rot=0,void=1):
    z='<g transform="rotate(%s 286 210)"><path d="%s"/>%s</g>'%(rot,HEAD,'<path d="%s" fill="#141614"/>'%VOID if void else '')
    return '<g fill="%s">%s%s</g>'%(c,z,''.join('<path d="%s"/>'%p for p in P[1:]))
s=lambda h,x:'<svg viewBox="140 92 292 640" height="%d">%s</svg>'%(h,x)
c='#cfc9bc'
open('/tmp/work/fig3.html','w').write('<body style="margin:0;background:#141614"><div style="display:flex;gap:40px;padding:20px;align-items:flex-end">'+s(700,g(c))+s(700,g(c,0,0))+''.join(s(h,g(c,0,v)) for h,v in((280,1),(280,0),(85,1),(85,0)))+'</div>')
json.dump({'p':P,'void':VOID},open('/tmp/work/as/body2.json','w'))
def bb(d):
    v=[float(q) for q in re.findall(r'-?[\d.]+',d)];x,y=v[::2],v[1::2];return [round(min(x)-1),round(min(y)-1),round(max(x)+1),round(max(y)+1)]
json.dump({'p':P,'void':VOID,'bb':[bb(p) for p in P]},open('/tmp/work/as/body2.json','w'))
