local f=assert(loadfile(arg[1] or 'gamedata/scripts/trio_furniture.script')); f()
bit=require('bit')
XrrPlayers=function()return {IsLocalWounded=function()return false end}end
function vector() return {set=function(self,x,y,z) if type(x)=='table' then self.x,self.y,self.z=x.x,x.y,x.z else self.x,self.y,self.z=x,y,z end return self end} end
local p=transform({x=10,y=2,z=20},math.pi/2,{x=1,y=3,z=2})
assert(math.abs(p.x-8)<1e-9 and p.y==5 and math.abs(p.z-21)<1e-9)
local obj={section=function()return 'placeable_chair'end,position=function()return {x=0,y=0,z=0}end,angle=function()return {x=0,y=0,z=0}end,id=function()return 42 end}
db={actor={alive=function()return true end,get_attached_vehicle=function()end,
 direction=function()return {x=0,y=0,z=1}end,position=function()return {x=0,y=0,z=1}end}}
device=function()return {cam_dir={getH=function()return .4 end,getP=function()return .2 end}}end
local target,reason=prepare(obj,'chair',function()return false end)
assert(not target and reason=='obstacle')
local count=0
local placement=assert(prepare(obj,'chair',function()count=count+1 return true end))
assert(count==3 and placement.id==42)
assert(not clear({x=0,y=0,z=0},{x=0,y=0,z=1}))
print('PASS: rotated transform, obstacle refusal, approach/exit checks, absent ray API refusal')
level={object_by_id=function()return obj end,actor_moving_state=function()return 0 end}
local moved,headed
local spawn=db.actor.position()
function db.actor:position() return moved or spawn end
function db.actor:set_actor_position(p) moved=p end
function db.actor:set_actor_direction(p) headed=p end
assert(place(placement) and moved==placement.target and headed==placement.yaw)
assert(leave(placement) and moved==placement.origin and headed==placement.heading)
local callbacks={}
local menu={option_data={{callback_id='original'}},hovered_option_i=6}
function menu:AddOption(option) table.insert(self.option_data,option) end
function menu:GetOption(id)
 for _,option in ipairs(self.option_data) do if option.callback_id==id then return option end end
end
function menu:DrawOptions() end
function menu:RegisterCallback(id,callback) callbacks[id]=callback end
arm={States={ENABLED=1,DISABLED=0},OptionData=function(id)
 return {callback_id=id,SetText=function(self,text)self.text=text.title end,SetState=function()end,
  SetTexture=function(self,texture)self.texture=texture end}
end}
game={translate_string=function(s)return s end}
placeable_furniture={create_interact_gui=function()return menu end,get_wrapper_at_crosshair=function()return {object=obj}end,update_radial_gui=function()end,RadialGUI=menu}
local called=false
trio_furniture_pose={request=function(o,kind)called=(o==obj and kind=='chair');return true end}
local dispatched=0
xrr_use_intent={dispatch=function()dispatched=dispatched+1 end}
_G.OnWorldUseIntent=function()dispatched=dispatched+10 end
local held=true
trio_furniture_motion={occupied=function()return held end}
on_game_start()
xrr_use_intent.dispatch('hf:pickup',42)
_G.OnWorldUseIntent('hf:pickup',42)
assert(dispatched==0)
_G.OnWorldUseIntent('hf:place',42)
assert(dispatched==10)
held=false
_G.OnWorldUseIntent('hf:pickup',42)
assert(dispatched==20)
placeable_furniture.update_radial_gui({object=obj});assert(callbacks.trio_furniture_pose);callbacks.trio_furniture_pose();assert(called)
print('PASS: place/leave and native radial menu -> pose request')

local path_clear=false
placement.check=function()return path_clear end
moved=nil
assert(not leave(placement) and moved==nil)
placement.placed=true
assert(not valid(placement))
print('PASS: actual global dispatcher guard preserves wrappers, blocked exit never moves, actor displacement invalidates')
local other={object={section=function()return 'other_prop'end}}
placeable_furniture.update_radial_gui(other)
assert(#menu.option_data==1 and menu.hovered_option_i==1)
placeable_furniture.update_radial_gui({object=obj})
assert(#menu.option_data==2 and menu.trio_furniture_option.text=='st_trio_furniture_sit')
assert(menu.trio_furniture_option.texture=='ui_efp_prop_chair')
placeable_furniture.update_radial_gui(other)
assert(#menu.option_data==1)
placeable_furniture.update_radial_gui({object={id=function()return 43 end,section=function()return 'placeable_bed_1'end,position=obj.position,angle=obj.angle}})
assert(#menu.option_data==2 and menu.trio_furniture_option.text=='st_trio_furniture_lie')
assert(menu.trio_furniture_option.texture=='ui_efp_prop_bed1')
called=false; callbacks.trio_furniture_pose(); assert(not called)
print('PASS: reused menu other -> chair -> other -> bed, hover reset')
ray_pick=function()
 return {set_flags=function()end,set_ignore_object=function()end,set_position=function()end,set_direction=function()end,set_range=function()end,query=function()return false end}
end
assert(not supported({x=0,y=0,z=0},obj))
local original_position=db.actor.position
db.actor.position=function()return {x=0,y=2,z=1}end
local high,why=prepare(obj,'chair',function()return true end)
assert(not high and why=='height')
db.actor.position=original_position
print('PASS: unsupported footprint and another-storey approach refused')
obj.angle=function()return {x=math.pi/2,y=0,z=0}end
local rotated=assert(prepare(obj,'chair',function()return true end))
assert(math.abs(rotated.yaw)<1e-9)
obj.angle=function()return {x=0,y=0,z=0}end
db.actor.position=function()return {x=-1,y=0,z=0}end
local rear,reason=prepare(obj,'chair',function()return true end)
assert(not rear and reason=='backrest')
db.actor.position=original_position
local used_ignore='unset'
placement.check=function(a,b,ignore)used_ignore=ignore;return true end
level.object_by_id=function()return nil end
assert(leave(placement) and used_ignore==nil)
level.object_by_id=function()return obj end
obj.angle=function()return {x=.2,y=0,z=0}end
assert(leave(placement) and used_ignore==nil)
print('PASS: rotated chair yaw, backrest rejection, destroyed/moved prop never ignored on exit')

obj.angle=function() return {x=0,y=0,z=0} end
moved=nil
local calls=0
local crowded,problem=prepare(obj,'chair',function() calls=calls+1;return calls<3 end)
assert(not crowded and problem=='obstacle')
local shifted=assert(prepare(obj,'chair',function() return true end))
local original_move=db.actor.set_actor_position
function db.actor:set_actor_position(p)
 if p==shifted.target then moved={x=p.x+.4,y=p.y,z=p.z} else moved=p end
end
assert(not place(shifted) and moved==shifted.origin and not shifted.placed)
db.actor.set_actor_position=original_move
local stale=assert(prepare(obj,'chair',function() return true end))
moved={x=2,y=0,z=0}
assert(not place(stale) and moved.x==2)
moved=nil
obj.is_frozen=false
assert(not prepare(obj,'chair',function()return true end))
print('PASS: torso obstruction, engine displacement rollback, stale approach and unfrozen prop')

-- The sleeping bag's chosen head end is the light open lining. A half-turn
-- must mirror both the actor root offset and the asymmetric head/feet corridor.
local center, prop_yaw = {x=4,y=2,z=7}, .37
local bag_binder={is_frozen=true}
local bag={id=function()return 75 end,section=function()return "ph_sleepbag" end,
 position=function()return center end,angle=function()return {x=prop_yaw,y=0,z=0} end,
 binded_object=function()return bag_binder end}
local actor_position=transform(center,prop_yaw,{x=0,y=.08,z=1.3})
local original_origin=actor_position
local actor_yaw,actor_pitch
local actor={position=function()return actor_position end,
 alive=function()return true end,get_attached_vehicle=function()end,
 set_actor_position=function(_,p)actor_position=p end,
 set_actor_direction=function(_,h,p)actor_yaw,actor_pitch=h,p end}
db={actor=actor};level={object_by_id=function(id)return id==75 and bag or nil end,
 actor_moving_state=function()return 0 end}
local function close(a,b)return math.abs(a-b)<1e-8 end
local function same(a,b)return close(a.x,b.x) and close(a.y,b.y) and close(a.z,b.z) end
local corridor={}
local function free(a,b,ignore)corridor[#corridor+1]={a=a,b=b,ignore=ignore};return true end
local sleeping=assert(prepare(bag,"bed",free))
assert(same(sleeping.target,transform(center,prop_yaw,{x=.09,y=.12,z=.10})),"sleepbag mirrored root at nonzero prop yaw")
assert(close(sleeping.yaw,math.pi-prop_yaw),"sleepbag actor yaw is half-turn relative to prop")
local foot=transform(center,prop_yaw,{x=.92,y=.12,z=0})
local head=transform(center,prop_yaw,{x=-.75,y=.12,z=0})
assert(same(corridor[3].a,foot) and same(corridor[3].b,head),"rotated foot/head corridor bounds")
assert(place(sleeping) and same(actor_position,sleeping.target) and close(actor_yaw,math.pi-prop_yaw))
assert(same(corridor[6].a,foot) and same(corridor[6].b,head),"placement repeats oriented endpoint query")
assert(leave(sleeping) and same(actor_position,original_origin) and close(actor_yaw,sleeping.heading) and close(actor_pitch,sleeping.pitch))
for _,blocked in ipairs({"head","foot"}) do
 local checks=0
 local placement,why=prepare(bag,"bed",function(a,b)
  checks=checks+1
  if checks==3 then
   assert(same(a,foot) and same(b,head),"obstruction query uses rotated ends")
   local endpoint=blocked=="head" and b or a
   local expected=blocked=="head" and head or foot
   return not same(endpoint,expected)
  end
  return true
 end)
 assert(not placement and why=="obstacle",blocked.." obstruction refuses rotated sleeping bag")
end
local checks=0
sleeping=assert(prepare(bag,"bed",function(a,b)
 checks=checks+1;return checks<6
end))
assert(not place(sleeping) and same(actor_position,original_origin),"new endpoint obstacle refuses placement after prepare")
assert(models.placeable_bed_1.yaw==0 and models.placeable_bed_2.yaw==0 and models.placeable_bed_3.yaw==0
 and models.placeable_chair.yaw==math.pi/2,"other furniture rotations unchanged")
print("PASS sleeping bag half-turn: mirrored offset, nonzero prop yaw, head/feet bounds and refusals, placement recheck, exit restore")

-- Exact active bag bounds: X [-1.02,1.0237], Z [-.46,.4786].
for _,point in ipairs({sleeping.target,corridor[3].a,corridor[3].b}) do
 local dx,dz=point.x-center.x,point.z-center.z
 local x=dx*math.cos(prop_yaw)+dz*math.sin(prop_yaw)
 local z=-dx*math.sin(prop_yaw)+dz*math.cos(prop_yaw)
 assert(x>=-1.02 and x<=1.0237 and z>=-.46 and z<=.4786,
  "mirrored root and queried endpoint remain inside active sleeping bag XZ bounds")
end
-- Validate the cross-axis convention away from 0/pi; no additional model ships.
local saved_bag_yaw=models.ph_sleepbag.yaw
models.ph_sleepbag.yaw=.41
corridor={}
assert(prepare(bag,"bed",free))
local transverse={x=corridor[3].b.x-corridor[3].a.x,z=corridor[3].b.z-corridor[3].a.z}
local forward=transform({x=0,y=0,z=0},prop_yaw,{x=math.sin(.41),y=0,z=math.cos(.41)})
assert(math.abs(transverse.x*forward.x+transverse.z*forward.z)<1e-8,
 "bed corridor is orthogonal to the actor facing under a nonzero yaw")
models.ph_sleepbag.yaw=saved_bag_yaw
print("PASS sleeping bag model bounds and bed cross-axis convention")
