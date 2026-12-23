-- The real profile_timer contract: start/stop and accumulated microseconds.
-- A frozen frame clock must not prevent a 3ms UI slice from yielding.
local clock=0
function time_continual()return 0 end
function profile_timer()
 local t={acc=0}
 function t:start()self.started=clock end
 function t:stop()self.acc=self.acc+(clock-self.started) end
 function t:time()return self.acc end
 return t
end
local box={id=function()return 10 end}
local world={}
for i=1,30 do world[i]={parent=function()return box end} end
level={object_by_id=function(id)return world[id]end}
local cc={cell={},indx_id={},sort_method='kind'}
function cc:IsFreeRoom()return true end
function cc:AddItem(obj)clock=clock+1250;self.count=(self.count or 0)+1;return self.count end
function cc:Scroll_Reinit()end
local snap={owner_by_id={}};for i=1,30 do snap.owner_by_id[i]=10 end
local s={generation=1,snap=snap}
local inv={_trio_nearby=s,CC={npc_bag=cc}}
local e=setmetatable({},{__index=_G});local f=assert(loadfile('gamedata/scripts/trio_nearby_view.script'));setfenv(f,e);f()
local comparisons=0
s.build={generation=1,index=1,sort=coroutine.create(function()
 for i=1,1000 do comparisons=comparisons+1;clock=clock+1500;coroutine.yield() end
 return {}
end)}
e.step(inv);assert(comparisons==2 and s.build.sort,'3ms sort budget failed with frozen frame clock')
print('PASS sort yields at 3000us after two advancing comparisons')
s.build={generation=1,index=1,ids={1,2,3,4,5,6,7,8}}
e.step(inv);assert(cc.count==3 and s.build.index==4,'3ms icon budget failed')
print('PASS icon slice yields after 3750us/three icons (one-call overshoot), below 24 count cap')
profile_timer=nil;cc.count=0
local calls=0;s.build={generation=1,index=1,sort=coroutine.create(function()while true do calls=calls+1;coroutine.yield()end end)}
e.step(inv);assert(calls==192,'fallback sort ceiling changed')
local ids={};for i=1,30 do ids[i]=i end
s.build={generation=1,index=1,ids=ids};e.step(inv);assert(cc.count==24,'fallback icon ceiling changed')
print('PASS missing timer retains 192 comparisons/24 icons ceilings')
