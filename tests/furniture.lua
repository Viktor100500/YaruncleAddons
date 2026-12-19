local f=assert(loadfile(arg[1] or 'gamedata/scripts/trio_furniture.script')); f()
function vector() return {set=function(self,x,y,z) if type(x)=='table' then self.x,self.y,self.z=x.x,x.y,x.z else self.x,self.y,self.z=x,y,z end return self end} end
local p=transform({x=10,y=2,z=20},math.pi/2,{x=1,y=3,z=2})
assert(math.abs(p.x-8)<1e-9 and p.y==5 and math.abs(p.z-21)<1e-9)
local obj={section=function()return 'placeable_chair'end,position=function()return {x=0,y=0,z=0}end,angle=function()return {x=0,y=0,z=0}end,id=function()return 42 end}
db={actor={direction=function()return {x=0,y=0,z=1}end,position=function()return {x=0,y=0,z=1}end}}
device=function()return {cam_dir={getH=function()return .4 end,getP=function()return .2 end}}end
local target,reason=prepare(obj,'chair',function()return false end)
assert(not target and reason=='obstacle')
local count=0
local placement=assert(prepare(obj,'chair',function()count=count+1 return true end))
assert(count==3 and placement.id==42)
assert(not clear({x=0,y=0,z=0},{x=0,y=0,z=1}))
print('PASS: rotated transform, obstacle refusal, approach/exit checks, absent ray API refusal')
level={object_by_id=function()return obj end}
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
