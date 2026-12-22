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
assert(not clear({x=0,y=0,z=0},{x=0,y=0,z=1}))
local floor_ok,obstacle,vertical,across=true,true,0,0
local used_ignore
function ray_pick()
 local direction,ignored
 return {
  set_flags=function()end,set_position=function()end,set_range=function()end,
  set_direction=function(_,d)direction=d end,
  set_ignore_object=function(_,o)if o~=db.actor then ignored=o end end,
  query=function()
   if direction.y==-1 and direction.x==0 and direction.z==0 then
    vertical=vertical+1;return floor_ok
   end
   across=across+1;used_ignore=ignored;return obstacle
  end
 }
end
local placement=assert(prepare(obj,'chair'))
assert(across==0 and vertical==8 and placement.id==42)
level={object_by_id=function()return obj end,actor_moving_state=function()return 0 end}
local moved,headed
local spawn=db.actor.position()
function db.actor:position() return moved or spawn end
function db.actor:set_actor_position(p) moved=p end
function db.actor:set_actor_direction(p) headed=p end
assert(place(placement) and moved==placement.target and headed==placement.yaw)
assert(across==0 and vertical==16,'no corridor checks while entering a chair')
assert(not leave(placement) and moved==placement.target and across==1,'exit still checks obstacles')
obstacle=false
assert(leave(placement) and moved==placement.origin and headed==placement.heading)
print('PASS: supported chair with blocked entry; safe exit and original heading')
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

obstacle=true
moved=nil
assert(not leave(placement) and moved==nil)
obstacle=false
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
floor_ok=false
assert(not supported({x=0,y=0,z=0},obj))
local unsupported,why=prepare(obj,'chair')
assert(not unsupported and why=='support')
floor_ok=true
local checked=assert(prepare(obj,'chair'))
floor_ok=false
assert(not place(checked) and not moved,'lost support after a grant refuses placement')
floor_ok=true
local original_position=db.actor.position
db.actor.position=function()return {x=0,y=2,z=1}end
local high,why=prepare(obj,'chair')
assert(not high and why=='height')
db.actor.position=original_position
print('PASS: unsupported footprint and another-storey approach refused')
obj.angle=function()return {x=math.pi/2,y=0,z=0}end
local rotated=assert(prepare(obj,'chair'))
assert(math.abs(rotated.yaw)<1e-9)
obj.angle=function()return {x=0,y=0,z=0}end
db.actor.position=function()return {x=-1,y=0,z=0}end
local rear,reason=prepare(obj,'chair')
assert(not rear and reason=='backrest')
db.actor.position=original_position
placement=assert(prepare(obj,'chair'))
assert(place(placement))
used_ignore='unset'
level.object_by_id=function()return nil end
assert(leave(placement) and used_ignore==nil)
level.object_by_id=function()return obj end
assert(place(placement))
used_ignore='unset'
obj.angle=function()return {x=.2,y=0,z=0}end
assert(leave(placement) and used_ignore==nil)
print('PASS: rotated chair yaw, backrest rejection, destroyed/moved prop never ignored on exit')

obj.angle=function() return {x=0,y=0,z=0} end
moved=nil
local shifted=assert(prepare(obj,'chair'))
local original_move=db.actor.set_actor_position
function db.actor:set_actor_position(p)
 if p==shifted.target then moved={x=p.x+.4,y=p.y,z=p.z} else moved=p end
end
assert(not place(shifted) and moved==shifted.origin and not shifted.placed)
db.actor.set_actor_position=original_move
local stale=assert(prepare(obj,'chair'))
moved={x=2,y=0,z=0}
assert(not place(stale) and moved.x==2)
moved=nil
obj.is_frozen=false
assert(not prepare(obj,'chair'))
print('PASS: engine displacement rollback, stale approach and unfrozen prop')

-- The sleeping bag's chosen head end is the light open lining. A half-turn
-- must mirror the actor root offset without probing a body-sized corridor.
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
local previous=across
local sleeping=assert(prepare(bag,"bed"))
assert(same(sleeping.target,transform(center,prop_yaw,{x=.09,y=.12,z=.10})),"sleepbag mirrored root at nonzero prop yaw")
assert(close(sleeping.yaw,math.pi-prop_yaw),"sleepbag actor yaw is half-turn relative to prop")
obstacle=true
assert(place(sleeping) and same(actor_position,sleeping.target) and close(actor_yaw,math.pi-prop_yaw))
assert(across==previous,'a new obstacle after prepare does not prevent lying down')
obstacle=false
assert(leave(sleeping) and same(actor_position,original_origin) and close(actor_yaw,sleeping.heading) and close(actor_pitch,sleeping.pitch))
assert(models.placeable_bed_1.yaw==0 and models.placeable_bed_2.yaw==0 and models.placeable_bed_3.yaw==0
 and models.placeable_chair.yaw==math.pi/2,"other furniture rotations unchanged")
print("PASS sleeping bag half-turn: mirrored offset, nonzero prop yaw, no entry corridor, exit restore")
local bed={id=bag.id,section=function()return "placeable_bed_1" end,
 position=bag.position,angle=bag.angle}
level.object_by_id=function(id)return id==75 and bed end
for _,blocked_before in ipairs({true,false}) do
 previous=across;obstacle=blocked_before
 local plan=assert(prepare(bed,"bed"))
 obstacle=true
 assert(place(plan) and same(actor_position,plan.target) and across==previous)
 obstacle=false
 assert(leave(plan) and same(actor_position,original_origin))
end
print("PASS bed entry before and after grant ignores clutter, normal exit remains")
