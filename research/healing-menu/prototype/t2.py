import glob
from concurrent.futures import ThreadPoolExecutor
from playwright.sync_api import sync_playwright
exe=glob.glob('/opt/pw-browsers/chromium-*/chrome-linux*/chrome')[0]
open('/tmp/work/host.html','w').write('<body style="margin:0"><iframe sandbox="allow-scripts" src="index.html" style="border:0;width:100vw;height:100vh;display:block"></iframe>')
def A():
  out=[]
  with sync_playwright() as p:
    b=p.chromium.launch(executable_path=exe,ignore_default_args=['--hide-scrollbars'])
    pg=b.new_page(viewport={'width':1728,'height':1117},device_scale_factor=1.5);pg.set_default_timeout(3000);er=[];pg.on('pageerror',lambda e:er.append(str(e)));pg.goto('file:///tmp/work/index.html');pg.wait_for_timeout(600)
    J=pg.evaluate;ok=lambda n,c:out.append(('OK ' if c else 'FAIL ')+n);sx=lambda:J("+getComputedStyle($('[data-l=t2]')).transform.split('(')[1].split(',')[0]")
    see=lambda k:(J("k=>{const b=[...$$('#rows .it')].find(e=>e.dataset.k===k),t=b.closest('.strip'),i=[...t.querySelectorAll('.it')].indexOf(b),l=getComputedStyle(t.querySelector('.belt')).gridTemplateRows.split(' ').length;while((OFF[t.dataset.s]||0)+6<Math.floor(i/l))step(t.lastElementChild);t.scrollIntoView({block:'nearest'})}",k),pg.wait_for_timeout(200))
    hp=lambda:J("new DOMMatrix(getComputedStyle($('[data-v=hp]')).transform).a")
    pg.screenshot(path='w_main.png')
    ok('general heading',J("$$('.grp h3').map(e=>e.textContent)+''")=='Общее здоровье,')if 0 else ok('two groups',J("$$('#store h3').map(e=>e.textContent)+''")=='Общее здоровье,Кровотечение')
    ok('no digits outside counts',J("(()=>{const c=$('#win').cloneNode(true);c.querySelectorAll('small').forEach(e=>e.remove());return !/[0-9%]/.test(c.textContent)})()"))
    ok('stamina strokes as tall as health',J("(()=>{const [a,b]=$$('.ruler').map(e=>e.getBoundingClientRect());return a.height===b.height&&Math.abs(a.top-b.top)<1})()"))
    ok('nothing pulses',J("document.getAnimations().filter(a=>a.effect.getTiming().iterations===Infinity).length")==0)
    red=lambda:J("$$('.loss.on').map(e=>e.dataset.loss)+''");W=lambda k:J("k=>new DOMMatrix(getComputedStyle($(`#low [data-v=${k}]`)).transform).a",k)
    q='.grp:nth-child(2) .it';ok('bleeding looks like general health: no icon, no bar, three in a row',J("(()=>{const [a,b]=$$('.grp'),s=e=>getComputedStyle(e.querySelector('h3')),x=[...b.querySelectorAll('.it')];return !b.querySelector('.ic,.bar,.ar')&&s(a).font===s(b).font&&s(a).borderBottom===s(b).borderBottom&&new Set(x.map(e=>e.offsetLeft)).size===3&&x.map(e=>e.dataset.k)+''===rowItems('bleed')+''&&getComputedStyle(b.querySelector('.grid')).overflowY==='auto'})()"))
    three=lambda:J("$$('.grp .grid').map(g=>{const t=g.getBoundingClientRect(),k=t.height/g.offsetHeight;return Math.floor((g.clientHeight+.5)/50)+(g.clientHeight%50>4?'+':'')})+''")
    ok('three rows in each list '+three(),three()=='3,3');ok('health scrolls',J("(()=>{const g=$$('.grp .grid')[0];return g.scrollHeight>g.clientHeight&&g.offsetWidth>g.clientWidth})()"));pg.hover(q+'[data-k=band]');pg.wait_for_timeout(300);pg.screenshot(path='w_bl.png')
    J("window.Wb=worth.bleed;worth.bleed=k=>Wb(k)||(k in{ai:1,stim:1,morph:1,sal:1}?.01:0);draw()");ok('more bleeding items scroll down',J("(()=>{const g=$$('.grp .grid')[1];return g.scrollHeight>g.clientHeight&&g.offsetWidth>g.clientWidth})()"));J("worth.bleed=Wb;draw()")
    pg.click(q+'[data-k=surv]');pg.wait_for_timeout(200);ok('taking from it queues the item',J("draft.length===1&&draft[0].k==='surv'"));J("draft=[];draw()");pg.mouse.move(1500,500);pg.wait_for_timeout(300)
    pg.hover('.it[data-k=morph]');pg.wait_for_timeout(300);ok('pure gain has no red',red()=='')
    a=W('thirst');pg.hover('.it[data-k=mil]');pg.wait_for_timeout(300);ok('thirst from a kit is red, bar draws back',set(red().split(','))=={'thirst'} and W('thirst')<a);pg.mouse.move(1500,500);pg.wait_for_timeout(300);ok('red rolls back',red()=='' and abs(W('thirst')-a)<.001)
    a=hp();pg.hover('.it[data-k=surv]');pg.wait_for_timeout(40);m=hp();pg.wait_for_timeout(450);z=hp();pg.mouse.move(1500,500);pg.wait_for_timeout(40);m2=hp();pg.wait_for_timeout(450)
    ok(f'hp grows and rolls back smoothly {a:.2f} {m:.2f} {z:.2f} {m2:.2f} {hp():.2f}',a<m<z and hp()<m2<z and abs(hp()-a)<.001)
    hit=lambda:J("(()=>{const m=$('#man').getScreenCTM();return [0,1,2,3,4,5].map(z=>{const b=FIG[VN].bb[z],g=$(`.z[data-z=\"${z}\"] .edge`),M=g.getScreenCTM();let n=0;for(let i=1;i<20;i++)for(let j=1;j<20;j++){const p=new DOMPoint(b[0]+(b[2]-b[0])*i/20,b[1]+(b[3]-b[1])*j/20).matrixTransform(M);if(document.elementFromPoint(p.x,p.y)?.closest('.z')?.dataset.z==z)n++}return n})})()")
    G1=lambda:J("(()=>{const m=$('#man').getScreenCTM().inverse(),P=$$('#man .edge').flatMap(f=>{const Q=m.multiply(f.getScreenCTM()),a=[];for(let i=0,n=f.getTotalLength();i<n;i+=5)a.push(f.getPointAtLength(i).matrixTransform(Q));return a});return R.map(([x,y],z)=>+Math.min(...P.filter(p=>p.y>y-1&&p.y<y+8).map(p=>z%2?x-p.x:p.x-x-BW)).toFixed(1))})()")
    GP=G1();h=hit();ok('six zones clickable '+str(h),min(h)>40);pg.click('[data-d=KeyE]');pg.mouse.move(1500,500);pg.wait_for_timeout(300);h=hit();ok('and in the exoskeleton '+str(h),min(h)>40 and J('VN')==1);pg.screenshot(path='w_exo.png');GP=GP+G1();pg.click('[data-d=KeyE]');ok('back to standard',J('VN')==0);ok('bars do not touch the figures '+str(GP),min(GP)>2)
    pg.click('[data-z="2"] text');ok('split on limb',J("$$('.grp h3').map(e=>e.textContent)+''")=='Временно,Закрепить')
    ok('three rows each for a limb too '+three(),three()=='3,3')
    ok('sorted by strength',J("(()=>{const v=$$('.grp')[0].querySelectorAll('.it');const a=[...v].map(e=>points(e.dataset.k,2,2));return a.every((x,i)=>!i||a[i-1]>=x)})()"))
    pg.hover('.it[data-k=ai]');pg.wait_for_timeout(550);pg.screenshot(path='w_arm.png');pg.click('.it[data-k=ai]');pg.click('.grp:nth-child(2) .it[data-k=chlor]')
    for k in('band','band','tourn','morph','stim'):pg.click(f'.grp:nth-child(1) .it[data-k={k}]')
    pg.wait_for_timeout(500);ok('queue scrolls',J("$('#queue').scrollHeight>$('#queue').clientHeight&&$('#queue').offsetWidth>$('#queue').clientWidth"))
    ok('button counts the queue: '+J("$('#go').textContent"),J("$('#go').textContent==='Принять'+draft.length&&draft.length===7"));ok('button as wide as a tab',J("Math.abs($('#go').offsetWidth-$('[data-t=\"3\"]').offsetWidth)<=2"));pg.screenshot(path='w_queue.png')
    pg.click('[data-t="2"]');see('gluc');pg.hover('#rows .it[data-k=gluc]');pg.wait_for_timeout(550);pg.screenshot(path='w_food.png');ok('glucose hits hp and water: '+red(),set(red().split(','))=={'hp','thirst','sleep'});see('sausage');pg.hover('#rows .it[data-k=sausage]');pg.wait_for_timeout(300);pg.screenshot(path='w_red.png');a=W('thirst');pg.click('#rows .it[data-k=sausage]');pg.wait_for_timeout(500);ok('after click red is gone, loss stays',red()=='' and abs(W('thirst')-a)<.01);ok('stamina row',J("$$('.row').length")==4)
    pg.mouse.move(1500,500);pg.click('[data-t="1"]');pg.wait_for_timeout(300);pg.screenshot(path='w_fx.png');W1=lambda c:J("c=>new DOMMatrix(getComputedStyle($(`#rows ${c}=dizz]`)).transform).a",c)
    a=W1('[data-v');see('block');pg.hover('#rows .it[data-k=block]');pg.wait_for_timeout(300);ok('all four effects fit',J("$('#rows').scrollHeight<=$('#rows').clientHeight+1"));ok('blockade adds dizziness in red','dizz' in red() and W1('[data-loss')>a+.3 and abs(W1('[data-v')-a)<.001);pg.screenshot(path='w_dizz.png')
    pg.hover('.row:nth-child(4) .it >> nth=0');pg.wait_for_timeout(300);ok('remedy lowers dizziness',W1('[data-v')<a)
    ok('rows sorted',J("ROWS.flat().filter(Array.isArray).every(([s])=>{const a=rowItems(s).map(worth[s]);return a.every((x,i)=>!i||a[i-1]>=x)})"))
    pg.mouse.move(1500,500);pg.click('[data-t="3"]');see('adren');pg.hover('#rows .it[data-k=adren]');pg.wait_for_timeout(350);w=J("$('[data-kg]').textContent");ok('weight '+w,w=='46,8 / 50 → 61,1 кг');ok('no bar under weight',J("!$('.row:first-child .bar')&&$$('#rows .bar').length===4"));D=lambda k:J("k=>new DOMMatrix(getComputedStyle($(`#rows [data-v=def_${k}]`)).transform).a",k)
    ok(f'chem = suit + queued chloramphenicol {D("chem"):.3f}',abs(D('chem')-.4625)<.002);ok('tooltip numbers',J("$('#tip').innerText.includes('+2184 секунд')&&$('#tip').innerText.includes('+11,2 кг')"));a=D('psy');see('block');pg.hover('#rows .it[data-k=block]');pg.wait_for_timeout(350);z=D('psy');pg.screenshot(path='w_buff.png');pg.mouse.move(1500,500);pg.wait_for_timeout(350);ok(f'psy grows by the tooltip value and rolls back {a:.3f} {z:.3f}',abs(a-.15)<.002 and abs(z-a-.1856)<.002 and abs(D('psy')-a)<.002)
    pg.mouse.move(1500,500);ok('buffs scroll to the fifth row, no wound healing',J("$('#rows').scrollHeight>$('#rows').clientHeight+50&&$$('.row').length===5&&!$('#rows').textContent.includes('Заживление')"))
    pg.mouse.move(1500,500);pg.click('[data-t="1"]');pg.wait_for_timeout(200);pg.screenshot(path='w_strip.png')
    ok('alcohol and tobacco against radiation',J("['beer','vod1','vod2','vod3','cub','cig1','cig2','marl','luck','petr','leaf','tob'].every(k=>rowItems('rad').includes(k))"))
    ok('every row lists all that helps',J("ROWS.flat().filter(Array.isArray).every(([s])=>K.every(k=>worth[s](k)>0===rowItems(s).includes(k)))"))
    LN="(()=>$$('.strip').map(t=>{const x=[...t.querySelectorAll('.it')],n=new Set(x.map(e=>e.offsetTop)).size,v=t.querySelector('.view'),r=v.getBoundingClientRect();return [t.dataset.s,x.length,n,x.filter(e=>{const b=e.getBoundingClientRect();return b.left>=r.left-1&&b.right<=r.right+1&&b.bottom<=r.bottom+1}).length]}))()"
    for T in(1,2,3):
      J(f'tab={T};draw()');a=J(LN);ok(f'tab {T}: item, count, lines, in sight {a}',all(n==(2 if c>7 else 1) and s==min(c,14) for _,c,n,s in a) and J("($('#rows').scrollHeight>$('#rows').clientHeight+50)===(tab===3)&&new Set($$('.row').map(e=>Math.round(e.offsetHeight/2))).size===1&&Math.abs($('.row').offsetHeight-89)<=1&&$$('.view').every(v=>v.clientWidth===294)"));pg.wait_for_timeout(150);pg.screenshot(path=f'w_tab{T}.png')
    ok('backing hugs the icons, arrows outside it',J("$$('.strip').every(t=>{const v=t.querySelector('.view'),r=v.getBoundingClientRect(),[l,g]=[...t.querySelectorAll('.ar')].map(e=>e.getBoundingClientRect()),b=t.querySelector('.belt').getBoundingClientRect();return getComputedStyle(t).backgroundImage==='none'&&getComputedStyle(v).backgroundImage!=='none'&&l.right<=r.left&&g.left>=r.right&&Math.abs(b.left-r.left)<1&&v.offsetHeight===78})"))
    J('tab=1;draw()')
    q='.strip[data-s=rad]';f=lambda:J("$('.strip[data-s=rad] .belt').getBoundingClientRect().left");x0=f();k=J("getComputedStyle(document.documentElement).getPropertyValue('--k')*1")
    pg.click(q+' .ar[data-ar="1"]');pg.wait_for_timeout(250);ok('both arrows in the middle',J("[...$$('.strip[data-s=rad] .ar')].every(e=>getComputedStyle(e).visibility==='visible')"));ok('arrow moves one icon',abs(x0-f()-42*k)<1 and J('OFF.rad')==1)
    J("$('.strip[data-s=rad] .it:nth-child(3)').click()");pg.wait_for_timeout(100);ok('place kept after a click',J('OFF.rad')==1)
    pg.click(q+' .ar[data-ar="-1"]');pg.wait_for_timeout(250);V=lambda:J("[...$$('.strip[data-s=rad] .ar')].map(e=>getComputedStyle(e).visibility)+''");ok('and back, the left arrow is gone',J('OFF.rad')==0 and V()=='hidden,visible')
    pg.hover(q+' .ar[data-ar="1"]');pg.mouse.down();pg.wait_for_timeout(1000);pg.mouse.up();n=J('OFF.rad');pg.wait_for_timeout(300);ok('holding keeps moving, stops on release '+str(n),n>=4 and J('OFF.rad')==n)
    J("for(let i=0;i<99;i++)step($('.strip[data-s=rad]').lastElementChild)");pg.wait_for_timeout(250);ok('no right arrow at the end',V()=='visible,hidden');ok('stops at the last item',J("OFF.rad===over('rad')&&Math.abs($('.strip[data-s=rad] .it:last-child').getBoundingClientRect().right-$('.strip[data-s=rad] .view').getBoundingClientRect().right)<2"));pg.screenshot(path='w_strip2.png')
    J("for(const d of['r_hp','r_bleed','r_rad','w','r_st','rad','psy','chem','phys'])S.prot[d]=900");pg.click('#go');pg.wait_for_timeout(450);pg.screenshot(path='w_hud.png')
    ok('queue clear of status icons and figure',J("(()=>{const r=e=>$(e).getBoundingClientRect(),a=r('#run'),b=r('#fx'),c=r('#hud svg');return a.bottom<=b.top&&a.bottom<=c.top+1&&b.left>=c.right&&$$('#fx i').length>=9&&a.width>0})()"))
    pg.click('#hud');pg.wait_for_timeout(400);ok('status icons visible under the window',J("$('#fx').getBoundingClientRect().top>=$('#win').getBoundingClientRect().bottom&&$$('#fx i').length>=9"));ok('three cells, as wide as the figure',J("$$('.rs').length===3&&$('#run span').textContent==='+'+(jobs.length-3)&&$('#run').offsetWidth<=112"));ok('queue above the open window',J("$('#run').getBoundingClientRect().bottom<=$('#win').getBoundingClientRect().top+4&&$('#run').getBoundingClientRect().top>0"));pg.screenshot(path='w_open.png')
    out.append(str(er));b.close()
  return out
def B(sz):
  w,h=sz
  with sync_playwright() as p:
    b=p.chromium.launch(executable_path=exe,ignore_default_args=['--hide-scrollbars']);er=[];pg=b.new_page(viewport={'width':w,'height':h});pg.set_default_timeout(3000);pg.on('pageerror',lambda e:er.append(str(e)));pg.goto('file:///tmp/work/host.html');pg.wait_for_timeout(600);f=pg.frames[1]
    f.click('#go');pg.wait_for_timeout(300);a=f.evaluate('open');f.click('#hud');pg.wait_for_timeout(400);c=f.evaluate('open')
    f.click('[data-z="2"] text');f.click('.it[data-k=ai]');f.click('.grp:nth-child(2) .it[data-k=chlor]');pg.wait_for_timeout(500);pg.screenshot(path=f'w_{w}.png')
    f.click('#go');pg.wait_for_timeout(500);one=f.evaluate('jobs.length')==2 and f.evaluate('S.l[2]+""')=='1,0';f.click('#hud');pg.wait_for_timeout(300);f.click('.it[data-k=morph]');pg.wait_for_timeout(3500)
    r=[w,'close',not a,'reopen',c,'sequential',one,'arm',f.evaluate('S.l[2]+""'),'2nd queue waits',f.evaluate('draft.length+","+stock.morph'),er];b.close();return r
with ThreadPoolExecutor(4) as ex:
  x=ex.submit(A);ys=[ex.submit(B,s) for s in((1280,800),(720,640),(390,760))]
  print('\n'.join(x.result()));[print(y.result()) for y in ys]
