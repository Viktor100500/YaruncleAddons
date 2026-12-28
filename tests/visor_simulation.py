"""Offline tests for the actual Lua 5.1 production modules. No edits to the game."""
from pathlib import Path
from lupa.lua51 import LuaRuntime
import json, statistics, hashlib, re, sys, math
W=Path(__file__).resolve().parents[1]
lua=LuaRuntime(unpack_returned_tuples=True)
def module(f,name):
    content=(W/'gamedata/scripts'/f).read_text()
    lua.execute(name+'=setmetatable({}, {__index=_G})')
    lua.eval('function(src,env) local f=assert(loadstring(src)) setfenv(f,env) f() end')(content,lua.globals()[name])
module('ya_visor_film.script','ya_visor_film')
film=lua.globals().ya_visor_film
run=lua.eval("""function(s,hz,secs,r,v,open)
  local left=secs
  while left>1.e-8 do
    local dt=math.min(left,1/hz)
    ya_visor_film.advance(s,dt,r,v,.6,open)
    left=left-dt
  end
end""")
rows=[]
for r,v in [(0,110),(.05,300),(.15,370),(.5,520),(1,0),(1,700),(1,870),(1,960)]:
    series=[]
    for freq in (12,24,30,59.94,60,90,144):
        s=film.create(112)
        run(s,freq,88,r,v,True)
        series.append(s.water)
    assert max(series)-min(series)<1e-6,(freq,r,v,series)
    rows.append([r,v,s.water])
print('88 s, rain wind water',rows)
assert .95<rows[-1][2]<1 and rows[-1][2]>rows[-2][2] and rows[-1][2]>2*rows[4][2]
s=film.create(37)
for t in [0,120,300,420,600]:
    s=film.create(37);run(s,30,t,0,0,True)
    center,edge=film.marks(s)
    print('dry',t,'soil',round(center,3),'edge',round(edge,3))
    assert t>120 or center<.02
    assert t<300 or center>=.27
    assert t<600 or center>.85
assert not film.exposure(.15,1,False,False) and not film.exposure(1,1,True,False)
assert not film.exposure(1,0,False,False) and not film.exposure(1,1,False,True)
assert film.exposure(.8,1,False,False)
run(s,30,91,1,955,True)
assert s.water>.99
old=s.impact
run(s,60,15,1,955,False)
assert s.impact==old and 0<s.water<.34 and s.soil>.90 and s.rim>s.water
run(s,60,15,1,955,True)
assert s.water>.23 and s.impact>old
old=s.water
for x in (0,.03,.12):
    film.contact(s,x)
    assert s.water==old and s.sweep==0
film.interrupted(s);assert s.partial==0
film.contact(s,.45);film.interrupted(s)
assert 0<s.sweep<1 and s.water==old and s.partial>0
assert film.contact(s,.97) and s.water==0 and s.soil==0 and s.rim==0 and s.edge==0 and s.smear>0
for hz in (12,30,59.94,144):
    s=film.create(30)
    run(s,hz,92,1,960,True)
    assert film.contact(s,.75) and s.smear==1
    run(s,hz,.52,1,960,True)
    assert s.smear==1 and s.water==0 and s.rim==0
    run(s,hz,.32,1,960,True)
    assert s.smear==0 and s.smudge==0
    run(s,hz,.41,1,960,True)
    assert (s.water,s.rim,s.smear,s.smudge,s.soil,s.edge)==(0,0,0,0,0,0)
    for a,b in [(1.25,10),(10,30),(30,45),(45,60),(60,75),(75,85),(85,90)]:
        run(s,hz,b-a,1,960,True)
        if hz==30:print('after T',b,'water',round(s.water,5),'rim',round(s.rim,5))
        if b<=30:assert s.water<.02 and s.rim<.025
        if b==90:assert s.water>.96
assert film.contact(s,1)
# Protect the approved rain pass. Neither of the new dust-only branches
# (grit>.003 / held dry transfer>.055) may run during the rated storm sequence.
s=film.create(14)
for _ in range(93*60):
    film.advance(s,1/60,1,960,.2,True)
    assert max(film.marks(s))<.003
film.contact(s,1)
assert s.smudge<.055
print('approved storm path unchanged; wet-only wipe passes both dry gates')
# Actual hooks, original callbacks, camera, HUD, equipment & restoration.
lua.execute("""
local function obj(id,sec,available)
    return {id=function() return id end, section=function() return sec end, name=function() return sec..id end,
        cast_CustomOutfit=function() return {bIsHelmetAvaliable=available} end}
end
A=obj(2,'helm_m50');B=obj(3,'helm_battle');O=obj(4,'helm_hardhat');C=obj(5,'ecolog',false);D=obj(6,'ecolog',true)
helmet=A;armor=C;cam=0;paused=false;enabled=true;mask=true;roof=false
ini_file=function() return {line_count=function() return 4 end,r_line_ex=function(_,_,i) return true,({ 'helm_m50','helm_battle','helm_hardhat','ecolog' })[i+1],'ok' end} end
parse_list=function(_,_,sec) if sec=='helm_hardhat' then return {'m','true','0','false'} end return {'m','true','2.5','true'} end
callbacks={};RegisterScriptCallback=function(k,f) assert(not callbacks[k]);callbacks[k]=f end
calls={enter=0,execute=0,leave=0,stock=0}
db={actor={alive=function()return true end,item_in_slot=function(_,i) if i==12 then return helmet end end, get_current_outfit=function()return armor end}}
device=function()return {width=1728,height=1080,cam_pos={x=0,y=0,z=0},cam_dir={x=0,z=1},is_paused=function()return paused end} end
vector=function()return {set=function(a)return a end,distance_to_sqr=function()return 0 end} end
ray_pick=function()return {set_flags=function()end,set_ignore_object=function()end,set_position=function()end,set_direction=function()end,set_range=function()end,query=function()return roof end}end
ui_options={get=function()return enabled end}
orig=function()calls.stock=calls.stock+1 end
actor_effects={is_mask_on=function()return mask end}
level_environment={update_rain_droplets=orig}
level={get_active_cam=function()return cam end,rain_hemi=function()return 1 end}
weather={get_value_numric=function(k)if k=='wind_velocity' then return 960 end return 1 end}
alife_storage_manager={get_state=function()return calls end,get_game_object_state=function(o)return o end}
function exec_console_cmd(x) assert(x=='r2_drops_control 0,0,0') end
printf=function(...)end
lanes={};live={}
shader_bus={version=function()return 8 end, targets=function()return true end,
 try_register=function(id) return id end, register_target=function(id)return id end, register_pass=function(id)return id end,
 enable_pass=function(k,v)live[k]=v end,set=function(k,...)lanes[k]={...} end}
z_liz_fdda_redone_mask_clean={get_template_action_clean_mask=function()
 return {duration=1,on_enter=function()calls.enter=calls.enter+1 end,
 on_execute=function()calls.execute=calls.execute+1;return 123 end,
 on_exit=function()calls.leave=calls.leave+1 end}end}
""")
module('zzzz_ya_visor.script','visor')
lua.execute("""
visor.on_game_start()
callbacks.actor_on_first_update()
assert(not callbacks.on_key_press and not callbacks.on_key_release)
function tick(t) level_environment.update_rain_droplets(nil,nil,1,1,false,14,t) end
for i=0,900 do tick(100*i-48000) end
assert(A.ya_visor11.water>.96 and live.yav11_lens)
local stored=A.ya_visor11.water
paused=true tick(42500) tick(80000) paused=false tick(81000)
assert(A.ya_visor11.water==stored)
local act=z_liz_fdda_redone_mask_clean.get_template_action_clean_mask()
act:on_enter();assert(act:on_execute(.08)==123);act:on_exit()
assert(A.ya_visor11.water==stored and A.ya_visor11.sweep==0)
helmet=nil;armor=D;tick(82000);assert(not live.yav11_lens and not D.ya_visor11)
helmet=O;tick(83000);assert(not live.yav11_lens and not O.ya_visor11)
helmet=nil;armor=C;tick(84000);tick(84200);assert(live.yav11_lens and C.ya_visor11.water>0)
helmet=B;tick(85000);tick(85100);assert(B.ya_visor11.water<.01 and live.yav11_lens)
helmet=A;tick(86000);assert(A.ya_visor11.water==stored)
cam=2;tick(87000);assert(not live.yav11_lens);cam=0
tick(88000); assert(live.yav11_lens)
mask=false;tick(88500);assert(not live.yav11_lens);mask=true;tick(89000)
local act=z_liz_fdda_redone_mask_clean.get_template_action_clean_mask()
act:on_enter();act:on_execute(.49);assert(A.ya_visor11.sweep>0 and A.ya_visor11.water==stored)
act:on_execute(.95);act:on_exit();assert(A.ya_visor11.water==0 and A.ya_visor11.rim==0)
assert(calls.enter==2 and calls.execute==3 and calls.leave==2)
local b=z_liz_fdda_redone_mask_clean.get_template_action_clean_mask()
b:on_enter();local x=A.ya_visor11.water;b:on_execute(.11);b:on_skip()
assert(A.ya_visor11.water==x and not A.ya_visor11.inStroke)
local c=z_liz_fdda_redone_mask_clean.get_template_action_clean_mask()
c:on_enter();c:on_execute(.35);c:on_skip()
assert(A.ya_visor11.water==x and A.ya_visor11.partial==1 and not A.ya_visor11.inStroke)
ya_visor_film.advance(A.ya_visor11,26,1,960,1,true)
assert(A.ya_visor11.partial==0 and A.ya_visor11.sweep==0)
enabled=false;callbacks.on_option_change();tick(90000);assert(not live.yav11_lens)
enabled=true;callbacks.on_option_change();tick(91000)
callbacks.actor_on_net_destroy();assert(not live.yav11_lens)
callbacks.actor_on_first_update();tick(92000);assert(live.yav11_lens and A.ya_visor11.rim>0)
""")
print('OK film, 7 framerates, gates, original FDDA callbacks, interruption, two helmets, built-in mock, pause, transition')
