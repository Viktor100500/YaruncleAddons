-- PT3-05: model anchors and real shared controller lifecycle, including occluded chairs.
local function module(name)
 local e=setmetatable({}, {__index=_G})
 setfenv(assert(loadfile('gamedata/scripts/'..name..'.script')),e)()
 return e
end
bit=require('bit')
local count=0
local function check(v,msg) assert(v,msg);count=count+1 end
local function V(x,y,z) return vector():set(x,y,z) end
function vector()
 return {set=function(s,x,y,z) if type(x)=='table' then s.x,s.y,s.z=x.x,x.y,x.z else s.x,s.y,s.z=x,y,z end return s end,
 getH=function(s)return math.atan2(-s.x,s.z)end,getP=function(s)return 0 end,
 setHP=function(s,h,p)s.x,s.y,s.z=-math.sin(h)*math.cos(p),math.sin(p),math.cos(h)*math.cos(p);return s end,
 mul=function(s,n)s.x,s.y,s.z=s.x*n,s.y*n,s.z*n;return s end,
 add=function(s,v)s.x,s.y,s.z=s.x+v.x,s.y+v.y,s.z+v.z;return s end,
 distance_to=function(a,b)return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)end}
end
local now,cam,heading=0,0,0
local camera_h,camera_p={[0]=0,[2]=0},{[0]=0,[2]=0}
local custom=false
local orbit_h,orbit_p
local rotation=0
local moving=0
local talking=false
local session=true
local trace={}
local rays=0
local transform_calls,fail_move=0,nil
local function record(k)trace[#trace+1]={k=k,h=heading,cam=cam,ch=camera_h[cam]}end
local pos=V(.9,0,0)
local wounded,vehicle,dead,blocked,missing,support_lost,reject,throw_send=false,false,false,false,false,false,false,false
local cb={}
function RegisterScriptCallback(n,f) cb[n]=cb[n] or {};table.insert(cb[n],f) end
local function event(n,...) for _,f in ipairs(cb[n] or {}) do f(...) end end
function time_global()return now end
function printf()end
function device() return {cam_dir={getH=function()return -camera_h[cam] end,getP=function()return -camera_p[cam] end}} end
function XrrIsHosted()return session end
function XrrIsConnected()return false end
local sends,local_clip={},nil
local peers={GetPeerCount=function()return 0 end,IsLocalWounded=function()return wounded end,SendPeerAnim=function(_,clip)if throw_send then error('network')end sends[#sends+1]=clip end}
function XrrPlayers()return peers end
local actor={id=function()return 1 end,alive=function()return not dead end,position=function()return V(pos)end,
 get_attached_vehicle=function()return vehicle and {} end,is_talking=function()return talking end,
 direction=function()return vector():setHP(-heading,0)end,
 set_actor_position=function(_,p)transform_calls=transform_calls+1;record('move');pos=V(p);if fail_move==transform_calls then error('partial transform')end end,
 set_actor_direction=function(_,h,p)camera_h[cam],camera_p[cam]=h,p or 0;record('turn')end}
db={actor=actor}
level={actor_moving_state=function()return moving end,get_active_cam=function()return cam end,set_active_cam=function(c)cam=c end}
local section='placeable_chair'
local obj={id=function()return 42 end,section=function()return section end,position=function()return V(0,0,0)end,angle=function()return V(rotation,0,0)end,name=function()return "seat_fixture"end}
function level.object_by_id(id)if id==42 and not missing then return obj end end
local boxes={
 placeable_chair={{-.470474,.056102,.001098,.533648,-.242626,.242626},{-.451053,-.374045,.498736,1.031286,-.242625,.242626}},
 placeable_stool={{-.224566,.223907,.000099,.533728,-.244929,.203289}},
 child_bench={{-1.222516,1.222516,.498390,.52,-.220120,.225531},
  {-.881224,-.845491,.341498,.498590,-.173644,.176703},
  {.883530,.917129,.001557,.497958,-.219287,-.137287},
  {.883530,.917129,.001557,.497958,.141076,.224276},
  {-.880025,-.846425,.001557,.497958,-.219287,-.137287},
  {-.880025,-.846425,.001557,.497958,.141676,.223676},
  {.885833,.920366,.342499,.497590,-.173643,.176702}},
 placeable_fchair={{-.292399,.297789,-.005034,.518087,-.343403,.311420},{-.268241,.268241,.449108,1.019005,.206109,.443920}},
}
local function intersection(a,d,b,max)
 local low,high=0,max
 for i,k in ipairs({'x','y','z'}) do
  local l,h=b[(i-1)*2+1],b[(i-1)*2+2]
  if math.abs(d[k])<1e-9 then if a[k]<l or a[k]>h then return end
  else
   local t,u=(l-a[k])/d[k],(h-a[k])/d[k];if t>u then t,u=u,t end
   low,high=math.max(low,t),math.min(high,u);if low>high then return end
  end
 end
 return low
end
function ray_pick()
 local ray={ignore={}}
 function ray:set_flags()end
 function ray:set_ignore_object(o)self.ignore[o]=true end
 function ray:set_position(p)self.a=V(p)end
 function ray:set_direction(d)self.d=V(d)end
 function ray:set_range(n)self.n=n end
 function ray:query()
  local hit,dist=nil,self.n+1
  rays=rays+1
  local function add(b,o)
   local a,d=self.a,self.d
   if o==obj then
    local c,s=math.cos(rotation),math.sin(rotation)
    a=V(a.x*c+a.z*s,a.y,-a.x*s+a.z*c)
    d=V(d.x*c+d.z*s,d.y,-d.x*s+d.z*c)
   end
   local t=intersection(a,d,b,self.n);if t and t<dist then hit,dist=o,t end end
  if not self.ignore[obj] and not support_lost then for _,b in ipairs(boxes[section] or {})do add(b,obj)end end
  if self.d.y<0 then local t=-self.a.y/self.d.y;if t>=0 and t<=self.n and t<dist then hit,dist=false,t end end
  if blocked then add({-.5,.8,1.0,2.7,-.5,.8},{id=function()return 99 end})end
  self.hit,self.dist=hit,dist
  return dist<=self.n
 end
 function ray:get_object()return self.hit end
 function ray:get_distance()return self.dist end
 return ray
end
trio_furniture=module('trio_furniture')
axr_main={callback_add=function()end}
sound_object=setmetatable({s2d=2},{__call=function()
 return {length=function()return 6000 end,play=function()end,stop=function()end}
end})
local prop
function system_ini()
 return {line_exist=function(_,_,k)return k=='visual' end,r_string=function(_,id)return id end}
end
function actor:add_attachment(_,id)
 assert(not prop);prop=id;record('prop')
 return {set_parent_bone=function()end}
end
function actor:remove_attachment()prop=nil;record('prop_stop')end
trio_actions_motion=module('trio_actions_motion')
local choices='vodka,sausage,bread,energy,guitar,beer,mineral'
local items={vodka='vodka',sausage='kolbasa',bread='bread',energy='energy_drink',guitar='guitar_b',beer='beer',mineral='mineral_water'}
local families={vodka='drink',sausage='eat',bread='eat',energy='drink',guitar='guitar',beer='drink',mineral='drink'}
for _,id in ipairs(trio_actions_motion.list())do
 check(not trio_actions_motion.choose(id,nil,'seat_top'),'reject ground clip on a seat '..id)
 check((trio_actions_motion.choose(id,nil,'chair')~=nil)==(items[id]~=nil),'strict chair whitelist '..id)
end
check(not trio_actions_motion.choose('beer') and not trio_actions_motion.choose('mineral'),'chair-only drinks')
check(not trio_actions_motion.choose('bread',nil,'arbitrary'),'unknown variant rejected')
local held,releases=false,0
trio_furniture_motion=module('trio_furniture_motion')
function trio_furniture_motion.acquire()held=true;return {}end
function trio_furniture_motion.is_held()return held end
function trio_furniture_motion.release()held=false;releases=releases+1 end
trio_actions_sync={begin=function(s)record('send');if throw_send then error('send')end sends[#sends+1]=s.clip end,finish=function()record('finish')end}
trio_pose_motion={clips=function()return {}end,available=function()return true end,
 play_local=function(c,phase)if reject then record('clip_refused');return false end;record('clip:'..tostring(phase));local_clip=c[phase or 'enter'];return true end,
 stop_local=function()end,reset_local=function()end,tick_local=function()end}
trio_pose=module('trio_pose');trio_furniture_pose=module('trio_furniture_pose')
trio_pose.on_game_start();trio_furniture_pose.on_game_start()
local function tick(ms)now=now+(ms or 1);heading=camera_h[0];event('actor_on_update')end
local function settle()tick(20);tick(20);tick(20)end
local function camera_mode(on)
 custom=on
 level.set_cam_custom_position_direction=on and function(_,d)orbit_h,orbit_p=d.x,d.y;record('orbit')end or nil
 level.remove_cam_custom_position_direction=on and function()end or nil
end
function get_console()return {get_float=function()return 1 end,get_integer=function()return 1 end,get_bool=function()return false end,execute=function()end}end
function level.is_input_captured()return false end
local function setup(kind)
 cam=0;talking=false;session=true;moving=0;section=kind;pos=V(.9*math.cos(rotation)-.7*math.sin(rotation),0,.9*math.sin(rotation)+.7*math.cos(rotation));db.actor=actor;fail_move=nil;camera_h[0],camera_h[2]=-.2,1.12;camera_p[0],camera_p[2]=.1,-.5;wounded,vehicle,dead,blocked,missing,support_lost,reject,throw_send=false,false,false,false,false,false,false,false
 if kind=='placeable_fchair' then pos=V(.1,0,-.9) end -- local -Z faces its yaw-pi seat; +Z is the backrest
 check(trio_furniture_pose.request(obj,'chair'),'request '..kind);tick();tick(2800)
 check(trio_pose.phase()=='idle','normal sit idle '..kind)
end
local function near(a,b)return a:distance_to(b)<.001 end
local function complete(id)
 local prefix=(section=='placeable_couch1' and 'ya_sofa_' or section=='placeable_toilet' and 'ya_wc_' or 'ya_seat_')..families[id]..'_'
 local main=id=='guitar' and 'idle_1' or 'idle_rnd_2'
 for i,suffix in ipairs({'in_1','in_2',main,'out_1','out_2'})do
  check(local_clip==prefix..suffix and sends[#sends]==local_clip,'NPC clip on both sides '..id..' '..suffix)
  check(prop==(i>=2 and i<=4 and items[id] or nil),'NPC item timing '..id..' '..suffix)
  check(trio_pose.current_action_id()==id and held and not trio_pose.actions_ready(),'one active action '..id)
  tick(12000)
 end
 settle()
end
local function no_announcement(label)
 for _,e in ipairs(trace)do check(e.k~='send' and e.k~='finish',label..': never began network action')end
end
for _,use_custom in ipairs({false,true})do
camera_mode(use_custom)
for _,angle in ipairs({0,.7,-1.3})do
rotation=angle
for _,kind in ipairs({'placeable_chair','placeable_stool','child_bench','placeable_fchair','placeable_couch1','placeable_toilet'})do
 setup(kind)
 -- Simulate a view change after seating. Free-look must leave body independent.
 tick();camera_h[cam]=custom and .62 or -.2;tick()
 local normal=V(pos);local normal_heading=heading
 local ids=trio_pose.action_ids();check(table.concat(ids,',')==choices,'seven chair actions '..kind)
 check(not trio_pose.play_action('smoke') and not trio_pose.play_action('pda'),'no ground fallback')
 for _,id in ipairs(ids)do
  trace={};local moves=transform_calls
  local view_h,view_p=custom and orbit_h or camera_h[cam],custom and orbit_p or camera_p[cam]
  check(trio_pose.play_action(id),'action accepted '..kind..' '..id)
  check(trio_pose.phase()=='action_prepare' and transform_calls==moves,'no move/clip before body turn')
  settle()
  check(math.abs((custom and orbit_h or camera_h[cam])-view_h)<.001,'user yaw preserved during action')
  check(math.abs((custom and orbit_p or camera_p[cam])-view_p)<.001,'user pitch preserved during action')
  local expected=trio_furniture.models[kind].yaw-rotation
  local first_move,first_clip
  for i,e in ipairs(trace)do
   if e.k=='move' and not first_move then first_move=i;check(math.abs(e.h-expected)<.001,'body aligned before first move')end
   if e.k=='clip:action' then first_clip=i;check(math.abs(e.h-expected)<.001,'body aligned before clip')end
  end
  check(not first_move and first_clip and moves==transform_calls,'no teleport for skeletal action')
  check(near(pos,normal),'unchanged physical position during action')
  check(trio_pose.phase()=='action','action phase')
  check(sends[#sends]==local_clip,'same local/peer clip')
  check(held,'reservation during action')
  if custom then event('on_before_mouse_move',23,-7,false,{ret_value=false});tick();view_h,view_p=orbit_h,orbit_p
  else camera_h[cam],camera_p[cam]=.81,-.44;view_h,view_p=.81,-.44 end
  trace={}
  complete(id)
  check(trio_pose.phase()=='idle' and near(pos,normal),'normal root restored '..id)
  check(math.abs(math.atan2(math.sin(heading-normal_heading),math.cos(heading-normal_heading)))<.001,'normal yaw restored')
  check(math.abs((custom and orbit_h or camera_h[cam])-view_h)<.001,'latest user yaw preserved after return')
  check(math.abs((custom and orbit_p or camera_p[cam])-view_p)<.001,'latest user pitch preserved after return')
  for _,e in ipairs(trace)do if e.k=='move' then check(math.abs(e.h-normal_heading)<.001,'reverse body alignment before movement')end end
 end
 -- A frozen HF prop may be visible but absent from all floor/seat ray results.
 local nr=rays
 blocked=true;support_lost=true;trace={}
 check(#trio_pose.action_ids()==7 and rays==nr,'no seat rays in HUD availability')
 check(trio_pose.play_action('bread'),'visible chair accepts action through clutter')
 settle()
 check(trio_pose.phase()=='action','clutter does not reject an action after the turn')
 complete('bread')
 check(near(pos,normal) and trio_pose.phase()=='idle' and #trio_pose.action_ids()==7,'return to same anchor and choices')
 blocked=false;support_lost=false
 trace={};reject=true;check(trio_pose.play_action('bread'),'clip rejection preparation');settle();settle();check(near(pos,normal),'clip failure rollback');no_announcement('local clip refusal');reject=false
 throw_send=true;check(trio_pose.play_action('bread'),'send rejection preparation');settle();settle();check(near(pos,normal),'send failure rollback');throw_send=false
 trace={};check(trio_pose.play_action('bread'),'no movement required');fail_move=transform_calls+1;settle();complete('bread');check(near(pos,normal),'action does not call set_actor_position');fail_move=nil
 check(trio_pose.play_action('bread'),'action before command exit');settle();trio_pose.stop('command');settle();tick(3000)
 check(not trio_pose.is_posed() and not held,'command releases after normal exit')
end
end
end
rotation=0;camera_mode(false)
setup('placeable_fchair')
local moves=transform_calls
for n=1,15 do pos.y=.01+.03*(-1)^n;tick() end
check(transform_calls==moves and #trio_pose.action_ids()==7,'no feedback loop during small physical corrections')
trio_pose.stop('cancel')
for _,why in ipairs({'wounded','vehicle','external','missing','reservation','death','other_actor','camera'})do
 setup('placeable_chair');check(trio_pose.play_action('guitar'),'start interrupt '..why);settle()
 local action_root=V(pos)
 if why=='wounded' then wounded=true elseif why=='vehicle' then vehicle=true elseif why=='external' then pos=V(5,2,5)
 elseif why=='missing' then missing=true elseif why=='reservation' then held=false elseif why=='death' then dead=true elseif why=='other_actor' then db.actor=setmetatable({}, {__index=actor}) elseif why=='camera' then cam=1 end
 tick();settle();tick(3000)
 check(not trio_pose.is_posed() and not held,'interrupt cleanup '..why)
 if why=='camera' then check(cam==1,'foreign camera retained') end
 if why=='external' then check(pos.x==5 and pos.y==2,'external relocation preserved')
 elseif why=='wounded' or why=='vehicle' or why=='death' or why=='missing' or why=='other_actor' then check(near(pos,action_root),'unsafe actor never relocated '..why) end
end
check(releases==45,'one release per seat lifecycle')
-- Fall and landing flags from a shake keep the seated action and the seat.
for _,flag in ipairs({0x100,0x200,0x400})do
 setup('placeable_chair');check(trio_pose.play_action('guitar'),'start shaken action');settle()
 moving=flag;tick();settle();tick(500)
 check(trio_pose.phase()=='action' and held,'shaken action continues '..flag)
 moving=0;trio_pose.stop('command');settle();tick(3000)
 check(not trio_pose.is_posed() and not held,'shaken action still ends on command '..flag)
end
releases=45
-- Cancellation during preparation never starts a prop/clip/network action.
for _,use_custom in ipairs({false,true})do
 camera_mode(use_custom);setup('placeable_chair');local normal=V(pos);local body=heading
 local freed=releases;trace={}
 check(trio_pose.play_action('guitar'),'prepare before cancellation')
 check(trio_pose.stop('command'),'cancel preparation')
 check(held and releases==freed,'preparation keeps reservation until stand completes')
 settle()
 check(trio_pose.phase()=='exit' and near(pos,normal),'cancel preparation returns before exit')
 for _,e in ipairs(trace)do
  check(e.k~='move' and e.k~='prop' and e.k~='clip:action','preparation cancellation never starts action')
  if e.k=='turn' then check(e.h==body,'turn records pre-frame body') end
 end
 no_announcement('preparation cancellation')
 tick(3000)
 check(not trio_pose.is_posed() and releases==freed+1,'cancel preparation releases once')
end
-- Late busy state and camera takeover are also checked during preparation.
for _,why in ipairs({'busy','camera','disconnect'})do
 camera_mode(true);setup('placeable_chair');local before=V(pos);local freed=releases
 trace={};check(trio_pose.play_action('bread'),'start preparation interruption '..why)
 if why=='busy' then talking=true elseif why=='camera' then cam=1 else session=false end
 settle()
 if why=='busy' then check(pos.y<.1,'busy preparation never lifts onto seat')
 else check(near(pos,before),'unsafe preparation interruption never moves actor '..why)end
 no_announcement('preparation '..why)
 for _,e in ipairs(trace)do check(e.k~='prop' and e.k~='clip:action','preparation interruption never starts action '..why)end
 check(not trio_pose.is_posed() and not held and releases==freed+1,'preparation interruption releases once '..why)
 if why=='camera' then check(cam==1,'preparation retains foreign camera')end
end
-- An effector-backed action must relinquish its camera immediately as well.
camera_mode(true);setup('placeable_chair');local freed=releases
check(trio_pose.play_action('guitar'),'custom camera interruption action');settle();cam=1
trace={};tick()
check(not trio_pose.is_posed() and cam==1 and releases==freed+1,'custom camera takeover ends action immediately')
local stopped,finished=false,false
for _,e in ipairs(trace)do
 if e.k=='prop_stop' then stopped=true elseif e.k=='finish' then finished=true end
 check(e.k~='move','camera takeover never rolls back without a turn')
end
check(stopped and finished,'real action takeover stops local and peer resources')
print('furniture_actions PASS: '..count..' targeted assertions; strict clips, obstructed action, normal return, failures and interruptions')
