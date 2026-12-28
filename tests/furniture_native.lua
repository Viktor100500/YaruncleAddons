-- Uses the installed HF, arm, MCM and extracted base handlers; UI widgets only
-- are fakes. Supply isolated game and extracted base source roots explicitly.
local game_root,base=assert(arg[1]),assert(arg[2])
local function read(p) local f=assert(io.open(p));local s=f:read('*a');f:close();return s end
local function load(s,e) return assert(setfenv(assert(loadstring(s)),e))() end
local E=setmetatable({}, {__index=_G})
local function v(x,y,z)
 return {x=x or 0,y=y or 0,z=z or 0,set=function(self,a,b,c)
  if type(a)=='table' then self.x,self.y,self.z=a.x,a.y,a.z else self.x,self.y,self.z=a,b,c end return self end,
  distance_to=function(a,b)return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2)end}
end
E.vector=function()return v()end;E.vector2=E.vector
E.GetARGB=function()return 1 end
-- Luabind-derived windows and game objects are userdata, not ordinary tables.
-- Any accidental == between distinct wrappers must expose the missing __eq.
local equality = {}
local function proxy(kind,fields,fallback)
 local object=newproxy(true);local mt=getmetatable(object)
 equality[kind]=equality[kind] or function() error('No such operator [__eq] defined in class ['..kind..']') end
 mt.__eq=equality[kind]
 mt.__index=function(_,k) local value=fields[k];if value~=nil then return value end;return fallback and fallback[k] end
 mt.__newindex=function(_,k,value)fields[k]=value end
 return object
end
local function class_for(env)
 return function(name)
  local c={};c.__index=c
  env[name]=setmetatable(c,{__call=function(cls,...)
   local o=proxy(name,{},cls);o:__init(...);return o end})
  return function()end
 end
end
local function widget()
 local w={text='',p=v(),w=16,h=16}
 local noop=function()end
 return setmetatable(w,{__index={SetText=function(s,t)s.text=t end,Show=function(s,t)s.shown=t end,
  GetWndPos=function(s)return s.p end,SetWndPos=function(s,p)s.p=p end,
  GetWidth=function(s)return s.w end,GetHeight=function(s)return s.h end,
  SetWndSize=function(s,p)s.w,s.h=p.x,p.y end,AdjustHeightToText=noop,
  SetStretchTexture=noop,SetHeading=noop,InitTexture=function(s,t)s.texture=t end,SetTextureColor=noop}})
end
E.CUIScriptWnd={Update=function()end}
E.GetCursorPosition=function()return v(512,100)end
E.device=function()return {width=1024,height=768}end
local arm=setmetatable({}, {__index=E});arm.class=class_for(arm)
load(read(game_root..'/gamedata/scripts/arm.script'),arm)
-- Keep actual DrawOptions, OnButtonHover, callbacks and OptionData.
function arm.UIRadialMenu:__init()
 self.options={};self.option_data={};self.callbacks={};self.hovered_option_i=1;self.center=v(512,384)
 self.title=widget();self.description=widget();self.cursor=widget();self.xml={InitStatic=widget}
end
function arm.UIRadialMenu:DetachChild()end
function arm.UIRadialMenu:IsShown()return self.shown end
function arm.UIRadialMenu:ShowDialog(b)self.shown=b end
function arm.UIRadialMenu:Close()self.shown=false end
E.arm=arm
local now,events,callbacks=0,{},{}
E.time_global=function()return now end;E.time_continual=E.time_global
E.RegisterScriptCallback=function(k,f)callbacks[k]=callbacks[k]or{};table.insert(callbacks[k],f)end
local function emit(k,...)for _,f in ipairs(callbacks[k]or{})do f(...)end end
E.CreateTimeEvent=function(_,id,delay,f,...)events[id]={at=now+delay*1000,f=f,args={...}}end
E.RemoveTimeEvent=function(_,id)events[id]=nil end
E.exec=function(f,...)return f(...)end
local mcm=setmetatable({get=function(k) if k:match('dtaptime2')then return 200 elseif k:match('presstime')then return 2 end end,
 double_tap=function()return false end,update_modifier_key_states=function()end},{__index=E})
local ms=read(game_root..'/gamedata/scripts/ui_mcm.script')
local start=assert(ms:find('local hold = {}',1,true));local stop=assert(ms:find('MOD_NONE = true',start,true))
load(ms:sub(start,stop-1)..'\nfunction release(key) hold[key]=nil end',mcm)
E.ui_mcm=mcm
local objects,target={},nil
local function obj(id,section)
 local o={id=function()return id end,section=function()return section end,parent=function()end,
  name=function()return section..id end,position=function()return v()end,angle=function()return v()end}
 o=proxy("game_object",o);objects[id]=o;return o
end
local bag=obj(11,'ph_sleepbag');local bench=obj(12,'child_bench');local compression=obj(13,'compression_bag')
local other=obj(14,'other_prop'); other.binded_object=function()end;bench.binded_object=function()end
local actor_binder={}
E.db={actor=proxy('game_object',{id=function()return 1 end,alive=function()return true end,
 position=function()return v()end,name=function()return 'actor1'end,binded_object=function()return actor_binder end})}
local inventory={compression}
local index_calls=0
local function inventory_iterator(_,fn,context)
 for _,item in ipairs(inventory)do if fn(context,item)==true then break end end
end
E.db.actor.iterate_inventory=inventory_iterator
compression.parent=function()return E.db.actor end
E.db.actor.object=function(_,index)index_calls=index_calls+1;return inventory[index+1]end
E.level={object_by_id=function(id)return objects[id]end,get_target_dist=function()return 1 end,get_target_obj=function()return target end}
E.game={translate_string=function(s)return s end}
E.key_bindings={kUSE=1,kFWD=10,kBACK=11,kL_STRAFE=12,kR_STRAFE=13,kCROUCH=14,kACCEL=15,kWPN_FIRE=16,kWPN_ZOOM=17,kL_LOOKOUT=18,kR_LOOKOUT=19,kJUMP=20,kQUIT=21,kCONSOLE=22};E.bind_to_dik=function(k)return k end;E.dik_to_bind=E.bind_to_dik
E.ui_events={WINDOW_KEY_PRESSED=1}; E.CUIScriptWnd.OnKeyboard=function()return false end
E.DIK_keys={MOUSE_1=99,DIK_TAB=2,DIK_CAPITAL=3,DIK_HOME=4}
E.xr_sound={get_safe_sound_object=function()return{}end};E.hf_bshape={bshape_renderer=function()return{}end}
E.Check_UI=function()return E.placeable_furniture and E.placeable_furniture.RadialGUI and E.placeable_furniture.RadialGUI:IsShown()end
E.hide_hud_inventory=function()end;E.Register_UI=function()end;E._GUIs_keyfree={}
E.printf=function()end
local connected=true;E.XrrIsHosted=function()return connected end
E.xrr_use_intent={}
local use_count,pack_count,pack_error,pack_attempts=0,0,false,0
E.SendScriptCallback=function(k,o,who)emit(k,o,who)end
E.bind_physic_object={generic_physics_binder={}}
local bs=read(base..'/scripts/bind_physic_object.script')
local a=assert(bs:find('function generic_physics_binder:use_callback',1,true));local b=assert(bs:find('function generic_physics_binder:hit_callback',a,true))
local be=setmetatable({generic_physics_binder=E.bind_physic_object.generic_physics_binder},{__index=E});load(bs:sub(a,b-1),be)
local binder={object=bag,st={}}
bag.binded_object=function()return binder end
local bags={[11]=true}
local item=setmetatable({spawned_sleepbags=bags,SleepBagEnable=true,SleepBagPlaceableSections={ph_sleepbag=true},
 ui_sleep_dialog={sleep_bag=function()use_count=use_count+1 end},
 alife_object=function(id)return objects[id]end,
 alife_create_item=function()pack_attempts=pack_attempts+1;if pack_error then error("fixture pack error")end;pack_count=pack_count+1 end,
 alife_release=function(o)objects[o:id()]=nil end},{__index=E})
local its=read(base..'/scripts/item_tent.script')
a=assert(its:find('function use_compression_bag',1,true));b=assert(its:find('function get_spawned_tents',a,true))
load(its:sub(a,b-1),item)
a=assert(its:find('local function physic_object_on_use_callback',1,true));b=assert(its:find('local function save_state',a,true))
load(its:sub(a,b-1):gsub('local function','function',1),item)
E.RegisterScriptCallback('physic_object_on_use_callback',item.physic_object_on_use_callback)
item.get_spawned_sleepbags=function()return bags end;E.item_tent=item
local hf=setmetatable({}, {__index=E});hf.class=class_for(hf)
load(read(game_root..'/gamedata/scripts/placeable_furniture.script'),hf)
E.hf_furniture_types={get_type=function()return 'prop'end}
E.placeable_furniture=hf;hf.on_game_start()
local acquired,released,grant=0,0,nil
E.trio_furniture_motion={occupied=function()return false end,
 acquire=function(o)acquired=acquired+1;return {id=o:id()}end,
 is_held=function()return grant end,release=function()released=released+1 end}
local posed=0;E.trio_furniture_pose={request=function()posed=posed+1;return true end}
local furniture=setmetatable({}, {__index=E});E.trio_furniture=furniture
load(read('gamedata/scripts/trio_furniture.script'),furniture);furniture.on_game_start()
local n=0;for _ in pairs(furniture.models)do n=n+1 end;assert(n==10)
for _,section in ipairs({'placeable_chair','placeable_couch1','placeable_fchair','placeable_toilet','placeable_stool','placeable_bed_1','placeable_bed_2','placeable_bed_3','child_bench','ph_sleepbag'})do assert(furniture.models[section])end
local function tick(ms)
 now=now+ms
 for id,e in pairs(events)do if e.at<=now then events[id]=nil;e.f(unpack(e.args))end end
 emit('actor_on_update')
end
if arg[3]=='--ui-eq' then
 local chair=obj(18,'placeable_chair');local wrapper={object=chair,is_frozen=true,is_pickupable=function()return true end}
 chair.binded_object=function()return {wrapper=wrapper}end
 target=chair;hf.open_interact_gui(wrapper)
 target=bench;hf.open_interact_gui(hf.get_wrapper_at_crosshair())
 assert(hf.RadialGUI:GetOption('trio_furniture_pose'))
 print('PASS actual HF -> native bench with luabind userdata lacking __eq');return
end
if arg[3]=='--actor-fallback' then
 local actor=E.db.actor;actor.binded_object=nil
 local attempts,leases=pack_attempts,released
 grant=true;pack_error=true
 assert(item.use_compression_bag(compression,1.5));tick(1)
 assert(pack_attempts==attempts+1 and released==leases+1,'same actor without binder retains strict fallback')
 attempts,leases=pack_attempts,released
 assert(item.use_compression_bag(compression,1.5))
 E.db.actor=proxy('game_object',{},actor);tick(1)
 assert(pack_attempts==attempts and released==leases+1,'different actor wrapper without lifetime binder fails closed')
 print('PASS absent-binder fallback accepts exact actor only, different wrapper refused');return
end
if arg[3]=='--inventory-collision' then
 local tiny=obj(2,'compression_bag');tiny.parent=function()return E.db.actor end
 inventory={compression,other,other} -- object(2) names another item, not tiny's engine ID.
 grant=true;assert(item.use_compression_bag(tiny,1.5));tick(1)
 assert(pack_count==0 and objects[11] and objects[2] and index_calls==0,'inventory slot collision must not grant membership')
 inventory={tiny};assert(item.use_compression_bag(tiny,1.5));tick(1)
 assert(pack_count==1 and not objects[2] and index_calls==0,'small ID in inventory is valid regardless of slot')
 print('PASS small ID/slot collision refused, actual small-ID inventory member packs');return
end
if arg[3]=='--inventory-index' then
 grant=true;assert(item.use_compression_bag(compression,1.5));tick(1)
 assert(pack_count==1 and index_calls==0,'packing must find inventory ID through iteration, never object(index)')
 print('PASS actual pack uses ID membership, no numeric index lookup');return
end
-- Actual HF key callback -> actual MCM delayed single -> original physics -> item_tent sleep.
target=bag
emit('on_key_press',1)
E.bind_physic_object.generic_physics_binder.use_callback(binder,bag,E.db.actor)
assert(use_count==0)
mcm.release(1);tick(225)
assert(use_count==1,'short F must sleep exactly once')
-- Hold must only open the native radial, without starting sleep.
emit('on_key_press',1);emit('on_key_hold',1);tick(300);emit('on_key_hold',1);tick(150);emit('on_key_hold',1)
local menu=hf.RadialGUI
assert(menu and menu:IsShown() and #menu.option_data==2 and use_count==1)
-- Use the installed arm DrawOptions/OptionData path and real texture registry.
-- The unsuffixed HF state family is not a drawable texture id.
local sleep_texture=menu.options[1].icon.texture
local sleep_atlas=read(game_root..'/gamedata/configs/ui/textures_descr/ui_hud.xml')
assert(sleep_texture=='ui_hud_icon_sleep' and sleep_atlas:find('id="'..sleep_texture..'"',1,true),
 'sleep option must resolve a registered active sleep texture')
assert(menu.option_data[2]:GetTexture()~=sleep_texture and menu.option_data[2].callback_id=='trio_furniture_pose',
 'sleep and lie retain separate icons and callbacks')
for _,state in ipairs({arm.States.ENABLED,arm.States.TOUCHED,arm.States.DISABLED}) do
 menu.trio_sleep_option:SetState(state);menu:UpdateIcon(1)
 assert(menu.options[1].icon.texture==sleep_texture,'sleep icon survives option state')
end
menu.trio_sleep_option:SetState(arm.States.ENABLED)
mcm.release(1);menu:OnButtonHover(2);menu:Close()
-- The menu can expose another wrapper for the same callback option.
menu.option_data[1]=proxy('OptionData',{},menu.trio_sleep_option)
-- Reuse the exact arm instance in both directions after hovered index 2.
target=bench;hf.open_interact_gui(hf.get_wrapper_at_crosshair())
assert(#menu.option_data==1 and menu.hovered_option_i==1)
assert(menu.title.text=='st_trio_furniture_sit' and menu.options[1].icon.texture=='ui_efp_prop_chair')
local claims=0;E.trio_actions_hud={claim_pose_click=function()claims=claims+1 end}
menu:OnButtonHover(1)
assert(menu:OnKeyboard(E.DIK_keys.MOUSE_1,E.ui_events.WINDOW_KEY_PRESSED),'arm press must be consumed')
assert(posed==1 and claims==1 and not menu:IsShown())
target=bag;hf.open_interact_gui(hf.get_wrapper_at_crosshair())
assert(#menu.option_data==2 and menu.hovered_option_i==1 and menu.title.text=='st_sleep')
menu:OnButtonHover(2);assert(menu.title.text=='st_trio_furniture_lie')
target=other;tick(1)
assert(menu:IsShown() and menu.trio_furniture_target.bed)
assert(menu:OnKeyboard(E.DIK_keys.MOUSE_1,E.ui_events.WINDOW_KEY_PRESSED))
assert(posed==2 and claims==2 and not menu:IsShown())
print('PASS actual HF/MCM/physics/arm: short sleep once, hold menu only, bag <-> bench, Lie still works after losing target')
-- Actual HF five-option menu survives losing its sixth furniture option.
local chair=obj(18,'placeable_chair');local hf_other=obj(19,'placeable_lamp')
local function hf_wrapper(o)
 local w={object=o,is_frozen=true,is_pickupable=function()return true end}
 o.binded_object=function()return {wrapper=w}end
 return w
end
local cw,ow=hf_wrapper(chair),hf_wrapper(hf_other)
target=chair;hf.open_interact_gui(cw)
local stock=hf.RadialGUI
assert(#stock.options==6 and #stock.option_data==6)
stock:OnButtonHover(6)
target=hf_other;tick(1)
assert(not stock:IsShown() and #stock.options==5 and #stock.option_data==5 and stock.hovered_option_i==1)
hf.open_interact_gui(ow)
assert(hf.RadialGUI==stock and #stock.options==5 and #stock.option_data==5)
for _,id in ipairs({'opt_use','opt_pickup','opt_freeze','opt_upgrade','opt_connections'})do assert(stock:GetOption(id))end
stock:Update();stock:Close()
local bed=obj(20,'placeable_bed_2')
local bw=hf_wrapper(bed)
target=bed;hf.open_interact_gui(bw)
assert(stock:IsShown() and #stock.options==6)
target=hf_other
bed.position=function()error("Lie re-read the prop")end
tick(1)
stock:OnButtonHover(6)
assert(stock:OnKeyboard(E.DIK_keys.MOUSE_1,E.ui_events.WINDOW_KEY_PRESSED))
assert(posed==3 and claims==3 and not stock:IsShown())
bed.position=function()return v()end
target=bed;hf.open_interact_gui(bw)
target=hf_other;tick(1)
local pickup=hf.pickup_obj
hf.pickup_obj=function()error("must not pick up another prop")end
stock:OnButtonClick(2)
hf.pickup_obj=pickup
assert(not stock:IsShown() and posed==3)
print('PASS actual HF/arm: Lie with lost bed, native actions still guard against picking up an unrelated object')
-- First click cannot pack an unknown or occupied bag until authority grants it.
assert(item.use_compression_bag(compression,1.5));assert(acquired==1 and pack_count==0)
tick(1);assert(pack_count==0)
grant=false;tick(1);assert(pack_count==0 and released==1 and objects[11])
-- Deferred lifetime and ownership checks use only re-resolved engine objects.
local original_actor=E.db.actor
local function refused(change,restore,event)
 grant=nil
 local count,leases=pack_count,released
 assert(item.use_compression_bag(compression,1.5))
 change()
 if event then emit(event) else grant=true;tick(1) end
 assert(pack_count==count and released==leases+1, 'stale packing must release without consumption')
 restore()
end
refused(function()objects[13]=nil end,function()objects[13]=compression end)
refused(function()compression.parent=function()return other end end,
 function()compression.parent=function()return E.db.actor end end)
refused(function()E.db.actor.iterate_inventory=function()end end,
 function()E.db.actor.iterate_inventory=inventory_iterator end)
refused(function()bags[11]=nil end,function()bags[11]=true end)
refused(function()objects[11]=nil end,function()objects[11]=bag end)
refused(function()bag.binded_object=function()return {}end end,
 function()bag.binded_object=function()return binder end end)
refused(function()bag.position=function()return v(.1,0,0)end end,
 function()bag.position=function()return v()end end)
refused(function()E.db.actor={}end,function()E.db.actor=original_actor end)
refused(function()E.db.actor.alive=function()return false end end,
 function()E.db.actor.alive=function()return true end end)
refused(function()connected=false end,function()connected=true end)
for _,event in ipairs({'actor_on_first_update','actor_on_net_destroy','on_before_level_changing'})do
 refused(function()end,function()end,event)
end
refused(function()now=now+5001 end,function()end)
local replacement=obj(13,'compression_bag');replacement.name=function()return 'changed' end
objects[13]=compression
refused(function()objects[13]=replacement end,function()objects[13]=compression end)
refused(function()E.db.actor.binded_object=function()return {}end end,
 function()E.db.actor.binded_object=function()return actor_binder end end)
refused(function()E.db.actor.binded_object=function()end end,
 function()E.db.actor.binded_object=function()return actor_binder end end)
print('PASS deferred packing: lost item/owner/inventory/bag/binder/placement/registry, actor change/death/binder replacement/binder loss, disconnect, teardown, timeout, replaced id')
-- Rewrapping the same engine actor and inventory item must not cancel authority.
local actor_wrapper=proxy('game_object',{},original_actor)
local inventory_wrapper=proxy('game_object',{},compression)
grant=true;pack_error=true
local attempts,leases=pack_attempts,released
assert(item.use_compression_bag(compression,1.5))
E.db.actor=actor_wrapper;inventory={inventory_wrapper}
tick(1)
assert(pack_attempts==attempts+1 and released==leases+1 and objects[11] and objects[13], 'same actor binder and inventory ID survive different wrappers')
E.db.actor=original_actor;inventory={compression};pack_error=false
print('PASS same actor binder and inventory object ID accepted through distinct userdata wrappers')
-- Preserve every other registry entry even when the actual native pack raises.
local neighbouring=obj(16,'ph_sleepbag');bags[16]=true;bags[17]=false
local leases=released;grant=true;pack_error=true
assert(item.use_compression_bag(compression,1.5));tick(1)
assert(released==leases+1 and objects[11] and objects[13] and bags[11] and bags[16] and bags[17]==false)
pack_error=false;bags[16]=nil;objects[16]=nil;bags[17]=nil
print('PASS native pack error restores other true/false registry entries and releases lease')
-- Equivalent Lua wrappers are allowed. Poison the discarded one: touching it
-- after the host wait would fail, even though the engine id is still live.
local old_compression=compression
local replacement=obj(13,'compression_bag');replacement.parent=function()return E.db.actor end
objects[13]=old_compression
-- A granted free bag packs through the unmodified item_tent loop; a nearby
-- occupied one remains in the exact original table and in the level.
local busy=obj(15,'ph_sleepbag');bags[15]=true;busy.binded_object=function()return {}end
E.trio_furniture_motion.occupied=function(o)return o:id()==15 end
grant=true
leases=released
assert(item.use_compression_bag(compression,1.5))
objects[13]=replacement;inventory={replacement}
old_compression.id=function()error('stale consumable pointer touched')end
old_compression.section=old_compression.id;old_compression.parent=old_compression.id
compression=replacement
tick(1)
assert(pack_count==1 and not objects[11] and not objects[13] and objects[15] and bags[15] and released==leases+1)
print('PASS native packing: first observation waits for grant, refusal consumes nothing, free neighbour packs, occupied neighbour preserved')
-- Outside a session, preserve the original engine short-use handler.
connected=false;target=bag
E.bind_physic_object.generic_physics_binder.use_callback(binder,bag,E.db.actor)
assert(use_count==2)
print('PASS native offline: original sleep handler retained')

-- Offline menu routes: same mouse-down ownership, no change to native sleep.
local seen={}
E.trio_furniture_pose.request=function(o,kind)
 seen[#seen+1]=o:section().."/"..kind
 return true
end
local old_claims=claims
local sofa=obj(32,"placeable_couch1")
for _,o in ipairs({chair,sofa,bed,bench}) do
 target=o
 local native=rawequal(o,bench)
 hf.open_interact_gui(native and hf.get_wrapper_at_crosshair() or hf_wrapper(o))
 local dialog=hf.RadialGUI
 local index=native and 1 or 6
 dialog:OnButtonHover(index)
 local kind=rawequal(o,bed) and "bed" or "chair"
 assert(dialog.title.text==(kind=="bed" and "st_trio_furniture_lie" or "st_trio_furniture_sit"))
 assert(dialog:OnKeyboard(E.DIK_keys.MOUSE_1,E.ui_events.WINDOW_KEY_PRESSED))
 assert(not dialog:IsShown() and seen[#seen]==o:section().."/"..kind)
end
assert(#seen==4 and claims==old_claims+4)
print("PASS offline HF/arm menu labels, routes and claims: chair, couch, bed, bench")
