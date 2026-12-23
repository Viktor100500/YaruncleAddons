# v2 template from v1 parts
import re
s=open('/tmp/work/tpl_v1.html').read()
css_a=s.index('/* scaled game layer');css_b=s.index('</style>')
CSS='''/* scaled game layer, anchored bottom left like the HUD */
#game{position:fixed;left:0;bottom:0;transform:scale(var(--k));transform-origin:0 100%;width:0;height:0}
button,.z,#hud,.plate.a{cursor:pointer}
/* every value is a layer that grows or shrinks; nothing blinks */
.g{transition:transform .2s ease-out}
.still .g{transition:none}

#hud{position:absolute;left:8px;bottom:12px;width:112px;transition:opacity .16s .1s}
#hud:hover{filter:brightness(1.35)}
#hud svg{display:block;width:112px;overflow:visible;filter:drop-shadow(0 0 1.5px #000c)}
.open #hud{opacity:0;pointer-events:none;transition:opacity .06s}
/* the queue sits above the figure; the row to its right belongs to the game's status icons */
#run{position:absolute;left:8px;bottom:134px;display:flex;gap:2px;align-items:center}
.open #run{bottom:calc(var(--winh,510px) + 54px)}
#run span{position:absolute;left:92px;top:-5px;padding:0 4px;font-size:13px;line-height:15px;color:#d8d3a6;background:#0d100df0;border-radius:2px}
#fx{position:absolute;left:126px;bottom:11px;display:flex;gap:2px}
#fx i{width:30px;height:30px;background:center/contain no-repeat;position:relative}
#fx .bad::before{content:"";position:absolute;inset:0;background:url({{FXBG}}) center/contain}
.rs{position:relative;width:36px;height:36px;background:var(--slot) 0 0/100% 100%;opacity:.55}
.rs img{position:absolute;inset:3px;width:30px;height:30px}
.rs.now{opacity:1}
.rs.now::after{content:"";position:absolute;left:4px;bottom:3px;height:2px;background:var(--bone);animation:prog var(--t) linear both}
@keyframes prog{from{width:0}to{width:28px}}
.rs.now img{animation:use var(--t) ease-in-out both}
@keyframes use{0%{transform:translateY(5px);opacity:.4}18%{transform:none;opacity:1}80%{opacity:1;filter:none}100%{opacity:0;filter:brightness(2.2)}}

/* the window stands above the game's own row of status icons */
#win{position:absolute;left:8px;bottom:50px;width:600px;visibility:hidden;clip-path:inset(56% 80% 0 0);opacity:0;transition:clip-path .17s cubic-bezier(.5,0,.8,.4),opacity .1s .08s,visibility 0s .18s}
.open #win{visibility:visible;clip-path:inset(-4px);opacity:1;transition:clip-path .27s cubic-bezier(.15,.75,.25,1),opacity .07s}
.steel{position:relative;background:#0a0b0a5c;padding:4px 6px 5px;border-radius:3px}
#frame{position:relative;height:376px;border:22px solid transparent;border-image:url({{frame.png}}) 60 fill stretch;border-image-width:30px}
#frame>*{position:absolute}
#head{display:flex;gap:4px;height:46px}
.plate{position:relative;background:var(--plate) 0 0/100% 100%;display:flex;align-items:center}
.plate.a{flex:1;padding:0 16px 2px 9px}.plate.b{width:190px;padding:0 14px 2px 8px}
.plate.a:hover,.plate.a.on{filter:brightness(1.4)}
.ic{display:inline-block;background:currentColor;-webkit-mask:var(--m) center/contain no-repeat;mask:var(--m) center/contain no-repeat;width:20px;height:20px;flex:none}
.plate .ic{width:26px;height:26px;margin-right:9px}.plate.b .ic{width:18px;height:18px}
.ruler{position:relative;flex:1;height:17px;overflow:hidden;-webkit-mask:var(--ruler) 0 0/auto 100% repeat-x;mask:var(--ruler) 0 0/auto 100% repeat-x;background:#3b3834}
.ruler i,.bar i{position:absolute;inset:0;background:var(--bone);transform-origin:0 0;transform:scaleX(var(--v,0))}
.ruler .loss,.bar .loss{background:#b8382c;opacity:0;transition:transform .2s ease-out,opacity .1s .2s}
.ruler .loss.on,.bar .loss.on{opacity:1;transition:transform .2s ease-out}
#tabs{display:flex;gap:2px;height:35px;padding:3px 0 0}
.tab{flex:1;display:flex;align-items:center;justify-content:center;gap:7px;color:#8a877d;background:var(--boff) 0 0/100% 100%;font-size:15px}
.tab:hover{color:#c4c0b3}.tab.on{background-image:var(--bon);color:#ebe5d6}
.tab .ic{width:16px;height:16px}

/* native-looking scroll bars that stay visible on a Mac too */
::-webkit-scrollbar{width:7px}::-webkit-scrollbar-track{background:#0a0b0a;box-shadow:inset 0 0 0 1px #252623}
::-webkit-scrollbar-thumb{background:#6c695f;border:1px solid #0a0b0a}::-webkit-scrollbar-thumb:hover{background:#a09c8f}
@supports not selector(::-webkit-scrollbar){.grid,#queue,#rows{scrollbar-width:thin;scrollbar-color:#6c695f #0a0b0a}}

#queue{left:-13px;top:-9px;width:65px;height:348px;overflow-y:auto}
.q{position:relative;width:57px;height:58px;background:var(--slot) 0 0/100% 100%}
.q img{position:absolute;left:5px;top:6px;width:47px;height:47px}
.q button{position:absolute;right:4px;top:4px;width:16px;height:16px;color:#a5a195;background:#0b0c0bd0}
.q button::before,.q button::after{content:"";position:absolute;left:3px;top:7px;width:10px;height:1.5px;background:currentColor;transform:rotate(45deg)}.q button::after{transform:rotate(-45deg)}
.q button:hover{color:#e2564a}
.q.new img{animation:drop .2s}@keyframes drop{from{transform:scale(1.5);opacity:0}}

#body{left:56px;top:-14px;width:300px;height:360px;background:var(--glow) center/150% 104%;-webkit-mask:radial-gradient(closest-side,#000 15%,transparent 96%);mask:radial-gradient(closest-side,#000 15%,transparent 96%);opacity:.5}
#man{transform-origin:0 0;left:56px;top:-8px;width:300px;height:346px;overflow:visible}
#man text{font:13px Tac;fill:var(--txt)}
#man .z{outline:none;transition:opacity .15s}
#man .edge{fill:none;stroke:transparent;stroke-width:5}
#man .z:hover .edge,#man .z:focus-visible .edge{stroke:#8b8779}#man .sel .edge{stroke:#eee7d8!important}
#man .off{opacity:.45}#man .off:hover{opacity:.85}#man .sel text,#man .z:hover text{fill:#fff}
#man .g,#hud .g{transform-box:fill-box}.gx{transform-origin:0 0;transform:scaleX(var(--v,0))}.gy{transform-origin:0 100%;transform:scaleY(var(--v,0))}
#wire{left:-22px;top:-22px;width:588px;height:376px;pointer-events:none;overflow:visible}
#wire path{fill:none;stroke-width:1.2;stroke-dasharray:1000;animation:wire .28s ease-out both}@keyframes wire{from{stroke-dashoffset:1000}}

#store{left:362px;top:-13px;width:193px;height:354px;display:flex;flex-direction:column;gap:5px}
.grp{flex:1 1 0;min-height:0;display:flex;flex-direction:column}
.grp h3{font-weight:400;font-size:14px;line-height:19px;height:20px;padding:0 0 0 4px;border-bottom:1px solid var(--c);margin-bottom:2px;color:#e4dfd1}
.grid{display:grid;grid-template-columns:repeat(3,61px);align-content:start;overflow-y:auto;flex:0 0 150px}
/* 50 px a row: each of the two lists shows exactly three */
.it{position:relative;width:61px;height:50px;outline:none}
.it img{position:absolute;left:7px;top:1px;width:47px;height:47px;pointer-events:none}
.it.idle img{opacity:.42}
.it small{position:absolute;left:1px;top:0;font-size:12px;line-height:13px;padding:0 3px;color:#d8d3a6;background:#0d100dd9;border-radius:2px}
.it:hover,.it:focus-visible{background:#8f8c801f}
.it:hover::before,.it:focus-visible::before{content:"";position:absolute;inset:0;--y:linear-gradient(#cfd03a,#cfd03a);background:
 var(--y) 0 0/8px 1.5px,var(--y) 0 0/1.5px 8px,var(--y) 100% 0/8px 1.5px,var(--y) 100% 0/1.5px 8px,var(--y) 0 100%/8px 1.5px,var(--y) 0 100%/1.5px 8px,var(--y) 100% 100%/8px 1.5px,var(--y) 100% 100%/1.5px 8px;background-repeat:no-repeat}
.it:active img{transform:scale(.93)}
.none{color:#6b6961;padding:10px 6px;grid-column:1/-1}

#rows{left:60px;top:-13px;width:496px;height:356px;overflow-y:auto;scrollbar-gutter:stable}
#rows:not([hidden]){display:flex;flex-direction:column}
.row{display:flex;flex:1 0 89px;box-sizing:border-box;border-bottom:1px solid #000;box-shadow:0 1px #2b2d2a;padding:5px 0 4px}
.row:last-child{border:0;box-shadow:none}
.row .st{width:146px;flex:none;padding:5px 14px 0 6px}
.row .st>div:first-child{display:flex;align-items:center;gap:6px;font-size:14px;color:#e4dfd1;margin-bottom:11px}
.row .st .ic{width:21px;height:21px}
/* items lie on the bag panel of the game's inventory: its hatch, darker towards the edges */
.view,.grid{background:url({{bag.png}}) 0 0/45px 43px;box-shadow:inset 0 0 0 1px #050705,inset 0 0 11px 3px #0a0b0bd0}
.it img{filter:drop-shadow(1px 2px 0 #141414c8)}
.strip{display:flex;gap:1px;width:340px;height:78px}
.view{width:294px;overflow:clip;overflow-clip-margin:0}
.belt{display:grid;grid-auto-flow:column;grid-template-rows:repeat(var(--l),39px);grid-auto-columns:42px;width:max-content;transform:translateX(calc(var(--o)*-42px));transition:transform .14s ease-out}
.ar{position:relative;flex:none;width:22px;visibility:hidden;background:var(--boff) 0 0/100% 100%;color:#cfc88a}
.more .ar:not(.off){visibility:visible}.ar:hover{filter:brightness(1.5)}
.ar::before{content:"";position:absolute;left:8px;top:calc(50% - 5px);width:8px;height:8px;border:solid currentColor;border-width:0 0 2px 2px;transform:rotate(45deg)}.ar[data-ar="1"]::before{left:4px;transform:rotate(-135deg)}
.row .it{width:42px;height:39px}.row .it img{left:2px;top:0;width:38px;height:38px}.row .none{white-space:nowrap}
/* suit = bone, what the items add for a while = amber, as on the body */
.def .g:not(.loss){background:var(--amber)}
.kg{margin-top:-3px;font-size:14px;color:#a5a196;white-space:nowrap}.kg b{font-weight:400;color:#cfc88a}
.bar{position:relative;height:6px;background:#050605;box-shadow:0 0 0 1px #3f3d37;overflow:hidden}

#low{height:37px;display:flex;gap:2px;margin-top:2px}
#low .vit{width:440px;display:flex;background:#0d0f0eb8;box-shadow:inset 0 0 0 1px #000,inset 0 0 0 2px #252725}
#low .vit div.v{flex:1;display:flex;align-items:center;gap:9px;padding:0 12px}
#low .ic{width:20px;height:20px;color:#c9c5b9}#low .bar{flex:1}
#go{flex:1;font-size:16px}#go small{font-size:16px;color:#cfc88a}#go.on{filter:brightness(1.25);color:#f3eddd}#go.on:hover{filter:brightness(1.6)}

#tip{position:absolute;width:276px;background:#0b0c0be0;border:1px solid #000;box-shadow:0 0 0 1px #34363299;padding:9px 0 9px;pointer-events:none;z-index:5}
#tip h4{font-weight:400;font-size:16px;color:#ece7da;padding:0 11px 7px}
#tip p{display:flex;align-items:center;height:25px;margin:0 8px 1px;padding-right:7px;background:#1a1c1a99}
#tip .t{flex:none;width:24px;height:24px;margin-right:8px;display:grid;place-items:center;background:#1d3b4b;box-shadow:inset 0 0 0 1px #3d7590;color:#79bddb}
#tip .bad .t{background:#451818;box-shadow:inset 0 0 0 1px #87302c;color:#e0574c}
#tip .t .ic{width:17px;height:17px}#tip p b{flex:1;font-weight:400}
#tip em{font-style:normal;color:#cfcabd;white-space:nowrap}#tip .bad em{color:#e0574c}#tip .time .t{background:#38362a;box-shadow:inset 0 0 0 1px #7d785c;color:#cfc9a2}
#tip .parts em{display:block;margin-top:2px;color:#a5a196}
#tip .parts{padding:7px 11px 0;color:#a5a196;--c:var(--bone)}
#tip .parts u{text-decoration:none;display:flex;gap:7px;margin-top:4px;font-size:13px;color:#77746b}#tip .parts u span{flex:1}
#tip .parts i{display:block;height:3px;margin-top:3px;background:#2d2c28}#tip .parts i::before{content:"";display:block;height:3px;width:var(--w);background:var(--c)}
#tip .me{color:#fff}

#demo{position:fixed;right:14px;top:12px;display:flex;gap:6px;font-size:13px}
#demo button{padding:5px 9px;background:#0b0c0bb8;color:#a9a598}#demo button:hover,#demo .on{color:#fff}#demo .on{box-shadow:inset 0 0 0 1px #8b8779}#demo b{font-weight:400;color:#e4dfd1;margin-right:5px}
@media (prefers-reduced-motion:reduce){.g{transition-duration:.01s}}
'''
s=s[:css_a]+CSS+s[css_b:]
s=s.replace('--bone:#cfc9bc;--amber:#b98d2c;--hurt:#70362f','--bone:#c9c3b6;--amber:#b0862a;--hurt:#5f302a').replace('body{height:100%','body{height:100%')
a=s.index('<div id="game">');b=s.index('<div id="demo">')
s=s[:a]+'''<div id="game">
 <div id="hud"></div><div id="fx"></div><div id="run"></div>
 <div id="win" role="dialog" aria-label="Лечение"><div class="steel">
  <div id="head"></div><div id="tabs"></div>
  <div id="frame"><div id="queue"></div><div id="body"></div><svg id="man" viewBox="0 0 300 346"></svg><div id="store"></div><svg id="wire"></svg><div id="rows" hidden></div></div>
  <div id="low"></div>
 </div></div>
 <div id="tip" hidden></div>
</div>
'''+s[b:]
s=s.replace('data-d="KeyR">','data-d="KeyE"><b>E</b>экзоскелет</button><button data-d="KeyR">',1)
a=s.index('<script>');b=s.index('</script>',a)
JS=open('/tmp/work/app2.js').read()
s=s[:a]+'<script>\n'+JS+s[b:]
open('/tmp/work/tpl.html','w').write(s)
